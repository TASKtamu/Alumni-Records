require "caxlsx"

class AlumniController < ApplicationController
  before_action :set_alumnus, only: %i[ show edit update destroy ]
  # T5-13: Only signed-in TASK executives may create, change, or remove records.
  before_action :require_sign_in, only: %i[ new create edit update destroy export ]
  # T5-21: Authorization for XLSX downloads.
  before_action :require_xlsx_sign_in, only: :index
  before_action :load_tags, only: %i[ index new create edit update ]
  # T5-26: User-defined fields shown on the form and the record page.
  before_action :load_field_definitions, only: %i[ index show new create edit update ]

  # GET /alumni or /alumni.json
  def index
    @sort = params[:sort] if Alumnus::SORTABLE_COLUMNS.include?(params[:sort])
    @query = params[:q]
    @name_filter = params[:name].presence
    @company_filter = params[:company].presence
    @role_filter = params[:role].presence
    @tag_filter = params[:tag_id].presence

    searched = Alumnus.search(@query)

    @alumni = searched.filter_by_name(@name_filter)
                       .filter_by_company(@company_filter)
                       .filter_by_role(@role_filter)
                       .filter_by_tag(@tag_filter)
                       .sorted_by(@sort)
                       .includes(:tags)

    @names = searched.distinct.pluck(:name).compact_blank.sort
    @companies = searched.distinct.pluck(:company).compact_blank.sort
    @roles = searched.distinct.pluck(:role).compact_blank.sort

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

  private
    # T5-21: Only signed-in executives may download XLSX files.
    def require_xlsx_sign_in
      require_sign_in if request.format.xlsx?
    end
    # Use callbacks to share common setup or constraints between actions.
    def set_alumnus
      @alumnus = Alumnus.find(params.expect(:id))
    end

    # T5-13: Tags available to filter by or assign, alphabetically.
    def load_tags
      @tags = Tag.alphabetical
    end

    # T5-26: Executives see every user-defined field; members see only the ones
    # marked visible to them.
    def load_field_definitions
      @field_definitions = FieldDefinition.visible_to(signed_in?)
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

      package.workbook.add_worksheet(name: "Alumni Records") do |sheet|
        sheet.add_row columns.map { |column| headers[column] || fields[column].label }

        alumni.each do |alumnus|
          sheet.add_row columns.map { |column|
            if column == "tags"
              alumnus.tags.map(&:name).join(", ")
            elsif fields.key?(column)
              alumnus.custom_value(fields[column].key)
            else
              alumnus.public_send(column)
            end
          }, types: :string
        end
      end

      package.to_stream.read
    end
end
