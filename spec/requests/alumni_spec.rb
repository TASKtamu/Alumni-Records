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
