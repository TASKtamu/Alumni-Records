require "rails_helper"

# T5-5: Search a Specific Alumni (request level)
# Acceptance criteria covered:
#   1. When searching for an alumni who exists in the records, the matching
#      alumni record is displayed.
#   2. When searching for an alumni who does not exist in the records, the
#      application informs the user that no matching alumni records were found.
#   3. Search results accurately match the information stored in the database.
#   4. The search function is clearly labeled and easy to distinguish from the
#      displayed alumni records.
RSpec.describe "GET /alumni with a search query", type: :request do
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

  context "when the alumni exists (sunny day, AC1)" do
    it "displays the matching record and hides the others" do
      get alumni_path, params: { q: "Jane" }

      expect(response.body).to include("Jane Doe")
      expect(response.body).not_to include("John Smith")
    end

    it "shows the matched alumnus's stored information (AC3)" do
      get alumni_path, params: { q: "Jane" }

      expect(response.body).to include(jane.email)
      expect(response.body).to include(jane.linkedin_url)
      expect(response.body).to include(jane.company)
      expect(response.body).to include(jane.role)
      expect(response.body).to include(jane.years_involved)
    end

    it "finds alumni by company as well as by name (AC1)" do
      get alumni_path, params: { q: "Microsoft" }

      expect(response.body).to include("John Smith")
      expect(response.body).not_to include("Jane Doe")
    end
  end

  context "when no alumni matches the query (rainy day, AC2)" do
    it "informs the user that no matching alumni records were found" do
      get alumni_path, params: { q: "Nobody Here" }

      expect(response.body).to include("No alumni records matching")
      expect(response.body).to include("Nobody Here")
      expect(response.body).not_to include("Jane Doe")
      expect(response.body).not_to include("John Smith")
    end
  end

  context "when the search is cleared" do
    it "displays all alumni records again" do
      get alumni_path, params: { q: "" }

      expect(response.body).to include("Jane Doe")
      expect(response.body).to include("John Smith")
    end
  end

  describe "the search control (AC4)" do
    it "is clearly labeled on the alumni page" do
      get alumni_path

      expect(response.body).to include("Search alumni records")
      expect(response.body).to include('type="search"')
      expect(response.body).to include('value="Search"')
    end

    it "offers a way to clear an active search" do
      get alumni_path, params: { q: "Jane" }

      expect(response.body).to include("Clear search")
    end
  end
end
