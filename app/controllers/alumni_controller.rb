require "caxlsx"

class AlumniController < ApplicationController
  before_action :set_alumnus, only: %i[ show edit update destroy ]
  # T5-13: Only signed-in TASK executives may create, change, or remove records.
  # T5-28: Only approved administrators may create, change, or remove records.
  before_action :require_admin, only: %i[ new create edit update destroy export confirm_bulk_destroy bulk_destroy ]
  # T5-21: Authorization for XLSX downloads.
  before_action :require_xlsx_sign_in, only: :index
  before_action :load_tags, only: %i[ index new create edit update ]
  # T5-26: User-defined fields shown on the form and the record page.
  before_action :load_field_definitions, only: %i[ index show new create edit update ]
  before_action :load_hidden_columns, only: %i[ index show ]

  # GET /alumni or /alumni.json
  def index
    sortable = Alumnus::SORTABLE_COLUMNS - restricted_fields
    @sort = params[:sort] if sortable.include?(params[:sort])
    # A direction means nothing on its own, so it is only read once a sortable
    # column has been accepted.
    @dir = params[:dir] if @sort && Alumnus::SORT_DIRECTIONS.include?(params[:dir])
    @query = params[:q]
    @name_filter = params[:name].presence
    @company_filter = params[:company].presence unless restricted_fields.include?("company")
    @role_filter = params[:role].presence unless restricted_fields.include?("role")
    @tag_filter = params[:tag_id].presence unless restricted_fields.include?("tags")

    searched = Alumnus.search(@query, excluding: restricted_fields)

    @alumni = searched.filter_by_name(@name_filter)
                       .filter_by_company(@company_filter)
                       .filter_by_role(@role_filter)
                       .filter_by_tag(@tag_filter)
                       .sorted_by(@sort, @dir)
                       .includes(:tags)

    @names = searched.distinct.pluck(:name).compact_blank.sort
    @companies = filter_options(searched, "company")
    @roles = filter_options(searched, "role")

    respond_to do |format|
      format.html
      format.xlsx do
        columns = Array(params[:columns]) & exportable_columns

        if columns.empty?
          redirect_to export_alumni_path,
                      alert: "Please select at least one field."
        else
          send_data generate_xlsx(@alumni, columns),
                    filename: "task-alumni-#{Date.current}.xlsx",
                    type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                    disposition: "attachment"
        end
      end
    end
  end

  # GET /alumni/export
  def export
    @custom_fields = FieldDefinition.ordered
  end

  # GET /alumni/1 or /alumni/1.json
  def show
  end

  # GET /alumni/new
  def new
    @alumnus = Alumnus.new
  end

  # GET /alumni/1/edit
  def edit
  end

  # POST /alumni or /alumni.json
  def create
    @alumnus = Alumnus.new(record_params)
    @alumnus.assign_custom_data(custom_data_params)

    respond_to do |format|
      if @alumnus.save
        format.html { redirect_to alumni_path, notice: "Alumnus was successfully created." }
        format.json { render :show, status: :created, location: @alumnus }
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: @alumnus.errors, status: :unprocessable_content }
      end
    end
  end

  # PATCH/PUT /alumni/1 or /alumni/1.json
  def update
    # T5-26: Assigned before the save so the merged values go out with it.
    @alumnus.assign_custom_data(custom_data_params)

    respond_to do |format|
      if @alumnus.update(record_params)
        format.html do
          redirect_to alumni_path,
                      notice: "Alumnus was successfully updated.",
                      status: :see_other
        end
        format.json { render :show, status: :ok, location: @alumnus }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: @alumnus.errors, status: :unprocessable_content }
      end
    end
  end

  # DELETE /alumni/1 or /alumni/1.json
  def destroy
    @alumnus.destroy!

    respond_to do |format|
      format.html { redirect_to alumni_path, notice: "Alumnus was successfully deleted.", status: :see_other }
      format.json { head :no_content }
    end
  end

  # Shows the exact records that will be removed. This action never mutates data.
  def confirm_bulk_destroy
    @selected_alumni = selected_alumni_for_bulk_action
    redirect_to(alumni_path, alert: "Select at least one alumni record to delete.") if @selected_alumni.empty?
  rescue ArgumentError
    redirect_to alumni_path, alert: "The selected alumni records could not be found. Refresh and try again."
  end

  def bulk_destroy
    ids = normalized_alumni_ids
    return redirect_to(alumni_path, alert: "Select at least one alumni record to delete.") if ids.empty?

    deleted_count = 0
    Alumnus.transaction do
      records = Alumnus.where(id: ids).order(:id).lock.to_a
      raise ActiveRecord::RecordNotFound unless records.length == ids.length

      records.each do |alumnus|
        alumnus.destroy!
        deleted_count += 1
      end
    end

    redirect_to alumni_path,
                notice: "#{deleted_count} alumni records were successfully deleted.",
                status: :see_other
  rescue ArgumentError, ActiveRecord::RecordNotFound, ActiveRecord::RecordNotDestroyed
    redirect_to alumni_path,
                alert: "The selected alumni records could not all be deleted. Refresh and try again."
  end

  private
    # T5-21: Only signed-in executives may download XLSX files.
    def require_xlsx_sign_in
      require_admin if request.format.xlsx?
    end
    # Use callbacks to share common setup or constraints between actions.
    def set_alumnus
      @alumnus = Alumnus.find(params.expect(:id))
    end

    def normalized_alumni_ids
      raw_ids = params[:alumnus_ids]
      return [] if raw_ids.blank?
      raise ArgumentError unless raw_ids.is_a?(Array)

      ids = raw_ids.map do |id|
        value = id.to_s
        raise ArgumentError unless value.match?(/\A[1-9]\d*\z/)

        value.to_i
      end.uniq
      raise ArgumentError if ids.empty?

      ids
    end

    def selected_alumni_for_bulk_action
      ids = normalized_alumni_ids
      return [] if ids.empty?

      records = Alumnus.where(id: ids).order(:name).to_a
      raise ArgumentError unless records.length == ids.length

      records
    end

    # T5-13: Tags available to filter by or assign, alphabetically.
    def load_tags
      @tags = Tag.alphabetical
    end

    # T5-26: Executives see every user-defined field; members see only the ones
    # marked visible to them.
    # T5-24: The directory shows each audience its own columns. Executives
    # reveal the rest of a record under Details.
    def load_field_definitions
      @field_definitions = if action_name == "index"
        FieldDefinition.directory_for(admin?)
      else
        FieldDefinition.visible_to(admin?)
      end
    end

    # T5-24: Built-in columns left out of the table on this page.
    def load_hidden_columns
      @hidden_columns = action_name == "index" && admin? ? HiddenField.keys_for("executive") : restricted_fields
    end

    # T5-24: Autocomplete values, which would expose a restricted field's data.
    def filter_options(alumni, field)
      return [] if restricted_fields.include?(field)

      alumni.distinct.pluck(field).compact_blank.sort
    end

    # Only allow a list of trusted parameters through.
    def alumnus_params
      params.expect(
        alumnus: [
          :name,
          :email,
          :linkedin_url,
          :company,
          :role,
          :years_involved,
          { tag_ids: [], new_tag_names: [], custom_data: {} }
        ]
      )
    end

    # T5-26: The built-in attributes, assigned the usual way.
    def record_params
      alumnus_params.except(:custom_data)
    end

    # T5-26: Values for user-defined fields arrive as alumnus[custom_data][key].
    # They are kept out of normal attribute assignment so the model can merge
    # them into whatever is already stored rather than replacing the whole hash,
    # and so unknown keys are dropped there in one place.
    def custom_data_params
      alumnus_params[:custom_data] || {}
    end

    def exportable_columns
      %w[name email linkedin_url company role years_involved tags] +
        FieldDefinition.ordered.pluck(:key).map { |key| "custom:#{key}" }
    end

    def generate_xlsx(alumni, columns)
      fields = FieldDefinition.ordered.index_by { |field| "custom:#{field.key}" }

      headers = {
        "name" => "Name",
        "email" => "Email",
        "linkedin_url" => "LinkedIn",
        "company" => "Company",
        "role" => "Role",
        "years_involved" => "Years Involved",
        "tags" => "Tags"
      }

      package = Axlsx::Package.new
      styles = package.workbook.styles

      # TASK branding for exported spreadsheets.
      header_style = styles.add_style(
        bg_color: "05347E",
        fg_color: "FFFFFF",
        font_name: "League Spartan",
        b: true,
        sz: 12,
        alignment: { vertical: :center }
      )

      regular_style = styles.add_style(
        bg_color: "FFFFFF",
        fg_color: "363D46",
        font_name: "Montserrat",
        sz: 11,
        border: {
          style: :thin,
          color: "D0D0D0"
        }
      )

      alternate_style = styles.add_style(
        bg_color: "EAF7EF",
        fg_color: "363D46",
        font_name: "Montserrat",
        sz: 11,
        border: {
          style: :thin,
          color: "D0D0D0"
        }
      )

      package.workbook.add_worksheet(name: "Alumni Records") do |sheet|
        sheet.add_row columns.map { |column| headers[column] || fields[column].label },
              style: header_style,
              height: 30

        alumni.each_with_index do |alumnus, index|
          values = columns.map do |column|
            if column == "tags"
              alumnus.tags.map(&:name).join(", ")
            elsif fields.key?(column)
              alumnus.custom_value(fields[column].key)
            else
              alumnus.public_send(column)
            end
          end

          row_style = index.even? ? regular_style : alternate_style

          sheet.add_row values,
                        types: :string,
                        style: row_style,
                        height: 24,
                        escape_formulas: true
        end

        # Size each column based on its longest value.
        widths = columns.each_index.map do |index|
          longest = sheet.rows.map do |row|
            row.cells[index]&.value.to_s.length
          end.max || 0

          header_length = sheet.rows.first.cells[index].value.to_s.length

          [ longest * 0.9 + 1, header_length + 2 ].max
        end

        sheet.column_widths(*widths)

        # Keep the header visible when scrolling.
        sheet.sheet_view.pane do |pane|
          pane.state = :frozen
          pane.y_split = 1
          pane.top_left_cell = "A2"
          pane.active_pane = :bottom_left
        end
      end

      package.to_stream.read
    end
end
