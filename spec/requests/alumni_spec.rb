require "rails_helper"

# T5-4: View TASK alumni records
# Acceptance criteria covered:
#   1. All existing TASK alumni records are displayed on the main page.
#   2. Each displayed alumni record shows the available name, email, LinkedIn,
#      current company/industry or title, and year(s) involved in TASK.
#   3. If no alumni records are available, the page displays a message stating
#      that there are currently no alumni records to view.
#   4. The alumni information displayed on the page matches the information
#      stored in the database.
#   5. Alumni information and fields are clearly labeled.
RSpec.describe "GET /alumni", type: :request do
  context "when alumni records exist (sunny day)" do
    let!(:jane) do
      Alumnus.create!(
        name: "Jane Doe",
        email: "jane@example.com",
        linkedin_url: "https://linkedin.com/in/janedoe",
        company: "Google",
        role: "Software Engineer",
        years_involved: "2021, 2022"
      )
    end
    let!(:john) do
      Alumnus.create!(
        name: "John Smith",
        email: "john@example.com",
        linkedin_url: "https://linkedin.com/in/johnsmith",
        company: "Microsoft",
        role: "Product Manager",
        years_involved: "2020"
      )
    end

    it "displays all existing alumni records (AC1)" do
      get alumni_path
      expect(response.body).to include("Jane Doe")
      expect(response.body).to include("John Smith")
    end

    it "shows each alumnus's name, email, LinkedIn, company/role, and years involved (AC2, AC4)" do
      get alumni_path
      expect(response.body).to include(jane.name)
      expect(response.body).to include(jane.email)
      expect(response.body).to include(jane.linkedin_url)
      expect(response.body).to include(jane.company)
      expect(response.body).to include(jane.role)
      expect(response.body).to include(jane.years_involved)
    end

    it "clearly labels each field (AC5)" do
      get alumni_path
      expect(response.body).to include("Name")
      expect(response.body).to include("Email")
      expect(response.body).to include("LinkedIn")
      expect(response.body).to include("Company")
      expect(response.body).to include("Role")
      expect(response.body).to include("Years Involved")
    end
  end

  context "when there are no alumni records (rainy day, AC3)" do
    it "displays a message stating there are currently no alumni records to view" do
      get alumni_path
      expect(response.body).to include("no alumni records to view")
    end
  end
end

# T5-6: Add new TASK alumni records
# Acceptance criteria covered:
#   1. A user can create a new alumni record by entering the required alumni information.
#   2. Newly added alumni records are stored in the database and displayed in the alumni records.
#   3. If required information is missing/invalid, the record is not added and the user is informed.
#   4. New records and their information are correctly stored in the database.
RSpec.describe "POST /alumni", type: :request do
  context "with valid required information" do
    it "creates a new alumni record" do
      expect {
        post alumni_path, params: {
          alumnus: {
            name: "Maria Lopez",
            email: "maria@example.com",
            linkedin_url: "https://linkedin.com/in/marialopez",
            company: "Tesla",
            role: "Engineer",
            years_involved: "2023, 2024"
          }
        }
      }.to change(Alumnus, :count).by(1)

      alumnus = Alumnus.last

      expect(alumnus.name).to eq("Maria Lopez")
      expect(alumnus.email).to eq("maria@example.com")
      expect(alumnus.linkedin_url).to eq("https://linkedin.com/in/marialopez")
      expect(alumnus.company).to eq("Tesla")
      expect(alumnus.role).to eq("Engineer")
      expect(alumnus.years_involved).to eq("2023, 2024")

      expect(response).to redirect_to(alumni_path)

      follow_redirect!

      expect(response.body).to include("Alumnus was successfully created.")
      expect(response.body).to include("Maria Lopez")
    end
  end

  context "when company and role are blank" do
    it "still creates the alumni record" do
      expect {
        post alumni_path, params: {
          alumnus: {
            name: "Alex Rivera",
            email: "alex@example.com",
            linkedin_url: "https://linkedin.com/in/alexrivera",
            company: "",
            role: "",
            years_involved: "2024"
          }
        }
      }.to change(Alumnus, :count).by(1)
    end
  end

  context "when required information is missing" do
    it "does not create the alumni record (AC3)" do
      expect {
        post alumni_path, params: {
          alumnus: {
            name: "",
            email: "missingname@example.com",
            linkedin_url: "https://linkedin.com/in/missingname",
            company: "Google",
            role: "Engineer",
            years_involved: "2024"
          }
        }
      }.not_to change(Alumnus, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name can&#39;t be blank")
    end
  end
end
