require "csv"

class AlumniController < ApplicationController
  before_action :set_alumnus, only: %i[ show edit update destroy ]

  # GET /alumni or /alumni.json
  def index
    @sort = params[:sort] if Alumnus::SORTABLE_COLUMNS.include?(params[:sort])
    @query = params[:q]
    @name_filter = params[:name].presence
    @company_filter = params[:company].presence
    @role_filter = params[:role].presence

    searched = Alumnus.search(@query)

    @alumni = searched.filter_by_name(@name_filter)
                       .filter_by_company(@company_filter)
                       .filter_by_role(@role_filter)
                       .sorted_by(@sort)

    @names = searched.distinct.pluck(:name).compact_blank.sort
    @companies = searched.distinct.pluck(:company).compact_blank.sort
    @roles = searched.distinct.pluck(:role).compact_blank.sort

    respond_to do |format|
      format.html
      format.csv do
        send_data generate_csv(@alumni),
                  filename: "task-alumni-#{Date.current}.csv"
      end
    end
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
    @alumnus = Alumnus.new(alumnus_params)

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
    respond_to do |format|
      if @alumnus.update(alumnus_params)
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
      format.html { redirect_to alumni_path, notice: "Alumnus was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_alumnus
      @alumnus = Alumnus.find(params.expect(:id))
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
          :years_involved
        ]
      )
    end

    def generate_csv(alumni)
      CSV.generate(headers: true) do |csv|
        csv << [
          "Name",
          "Email",
          "LinkedIn",
          "Company",
          "Role",
          "Years Involved"
        ]

        alumni.each do |alumnus|
          csv << [
            alumnus.name,
            alumnus.email,
            alumnus.linkedin_url,
            alumnus.company,
            alumnus.role,
            alumnus.years_involved
          ]
        end
      end
    end
end
