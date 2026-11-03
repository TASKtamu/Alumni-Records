class AlumniController < ApplicationController
  before_action :set_alumnus, only: %i[ show edit update destroy ]
  # T5-13: Only signed-in TASK executives may create, change, or remove records.
  before_action :require_sign_in, only: %i[ new create edit update destroy ]
  before_action :load_tags, only: %i[ index new create edit update ]
  # T5-26: User-defined fields shown on the form and the record page.
  before_action :load_field_definitions, only: %i[ index show new create edit update ]
  before_action :load_hidden_columns, only: %i[ index show ]

  # GET /alumni or /alumni.json
  def index
    sortable = Alumnus::SORTABLE_COLUMNS - restricted_fields
    @sort = params[:sort] if sortable.include?(params[:sort])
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
                       .sorted_by(@sort)
                       .includes(:tags)

    @names = searched.distinct.pluck(:name).compact_blank.sort
    @companies = filter_options(searched, "company")
    @roles = filter_options(searched, "role")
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
    # T5-24: The directory shows each audience its own columns. Executives
    # reveal the rest of a record under Details.
    def load_field_definitions
      @field_definitions = if action_name == "index"
        FieldDefinition.directory_for(signed_in?)
      else
        FieldDefinition.visible_to(signed_in?)
      end
    end

    # T5-24: Built-in columns left out of the table on this page.
    def load_hidden_columns
      @hidden_columns = action_name == "index" && signed_in? ? HiddenField.keys_for("executive") : restricted_fields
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
end
