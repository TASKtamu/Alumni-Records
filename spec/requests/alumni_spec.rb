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

    it "does not provide edit links to visitors who are signed out" do
      get alumni_path
      document = Nokogiri::HTML(response.body)

      [ jane, john ].each do |alumnus|
        row = document.at_css("#alumnus_#{alumnus.id}")
        link = row.at_css("a[href='#{edit_alumnus_path(alumnus)}']")
        expect(link).to be_nil
      end
    end

    it "provides an edit link for each alumni record to signed-in executives" do
      sign_in_as(email: "tasktamu@tamu.edu")
      get alumni_path
      document = Nokogiri::HTML(response.body)

      [ jane, john ].each do |alumnus|
        row = document.at_css("#alumnus_#{alumnus.id}")
        link = row.at_css("a[href='#{edit_alumnus_path(alumnus)}']")
        expect(link).to be_present
      end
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
  # T5-13: creating an alumnus now requires a signed-in TASK executive.
  before { sign_in_as(email: "tasktamu@tamu.edu") }

  it "creates a name-only record and displays missing optional fields as N/A" do
    expect { post alumni_path, params: { alumnus: { name: "Name Only" } } }.to change(Alumnus, :count).by(1)
    expect(response).to redirect_to(alumni_path)
    follow_redirect!
    row = Nokogiri::HTML(response.body).at_css("#alumnus_#{Alumnus.last.id}")
    expect(row.css(".not-available").map(&:text).count("N/A")).to eq(5)
  end

  it "marks only name as required on Add and Edit" do
    record = Alumnus.create!(name: "Name Only")
    [ new_alumnus_path, edit_alumnus_path(record) ].each do |path|
      get path
      labels = Nokogiri::HTML(response.body).css("label:has(.required)")
      expect(labels.map { |label| label["for"] }).to eq([ "alumnus_name" ])
    end
  end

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

# T5-7: Sort/Filter Alumni Records
# Acceptance criteria covered:
#   1. When a filter is selected, only alumni records matching the selected
#      filter criteria are displayed.
#   2. When a filter that matches no alumni records is selected, the
#      application displays a message stating that no alumni records
#      matching the criteria were found.
#   3. Clearing any filters displays all alumni records again.
#   4. Selecting a sorting option reorders the displayed alumni records
#      according to the selected option.
#   5. Sorting records does not remove any records from the set of
#      displayed records.
#   6. Sort/filter results accurately match the alumni information stored
#      in the database.
#   7. Sort/filter controls are clearly labeled and recognizable from the
#      displayed alumni records.
#   8. Sort/filter functionality depends on the corresponding fields being
#      available in the alumni records.
RSpec.describe "GET /alumni sort and filter", type: :request do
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
  let!(:alex) do
    Alumnus.create!(
      name: "Alex Chen",
      email: "alex@example.com",
      linkedin_url: "https://linkedin.com/in/alexchen",
      company: "Google",
      role: "Data Scientist",
      years_involved: "2022, 2023"
    )
  end

  context "filtering by name (AC1, AC6)" do
    it "only displays the alumni record matching the selected name" do
      get alumni_path, params: { name: "Jane Doe" }

      expect(table_body_text).to include("Jane Doe")
      expect(table_body_text).not_to include("John Smith")
      expect(table_body_text).not_to include("Alex Chen")
    end
  end

  context "filtering by company (AC1, AC6)" do
    it "only displays alumni records matching the selected company" do
      get alumni_path, params: { company: "Google" }

      expect(table_body_text).to include("Jane Doe")
      expect(table_body_text).to include("Alex Chen")
      expect(table_body_text).not_to include("John Smith")
    end
  end

  context "filtering by role (AC1, AC6)" do
    it "only displays alumni records matching the selected role" do
      get alumni_path, params: { role: "Product Manager" }

      expect(table_body_text).to include("John Smith")
      expect(table_body_text).not_to include("Jane Doe")
      expect(table_body_text).not_to include("Alex Chen")
    end
  end

  context "a filter matches no alumni records (AC2)" do
    it "displays a message stating no matching records were found" do
      get alumni_path, params: { company: "NoSuchCompany" }

      expect(response.body).to include("No alumni records matching the selected filters were found.")
    end
  end

  context "clearing filters (AC3)" do
    it "displays all alumni records again once no filter params are sent" do
      get alumni_path

      expect(table_body_text).to include("Jane Doe")
      expect(table_body_text).to include("John Smith")
      expect(table_body_text).to include("Alex Chen")
    end
  end

  context "sorting alphabetically by name (AC4, AC5)" do
    it "reorders records without dropping any of them" do
      get alumni_path, params: { sort: "name" }

      body = table_body_text
      expect(body).to include("Alex Chen")
      expect(body).to include("Jane Doe")
      expect(body).to include("John Smith")
      expect(body.index("Alex Chen")).to be < body.index("Jane Doe")
      expect(body.index("Jane Doe")).to be < body.index("John Smith")
    end
  end

  context "sorting alphabetically by company (AC4, AC5)" do
    it "reorders records by company name" do
      get alumni_path, params: { sort: "company" }

      body = table_body_text
      expect(body.index("Google")).to be < body.index("Microsoft")
      expect(body).to include("Jane Doe")
      expect(body).to include("John Smith")
      expect(body).to include("Alex Chen")
    end
  end

  context "no sort option is selected (AC8 alternative: chronological order)" do
    it "displays records in the order they were added to the database" do
      get alumni_path

      body = table_body_text
      expect(body.index("Jane Doe")).to be < body.index("John Smith")
      expect(body.index("John Smith")).to be < body.index("Alex Chen")
    end
  end

  context "sort/filter controls (AC7)" do
    it "clearly labels the filter and sort controls" do
      get alumni_path

      expect(response.body).to include("Filter by name")
      expect(response.body).to include("Filter by company")
      expect(response.body).to include("Filter by role")
      expect(response.body).to match(/>Name(\s|<)/)
      expect(response.body).to match(/>Company(\s|<)/)
      expect(response.body).to match(/>Role(\s|<)/)
    end
  end

  context "an unsupported sort field is requested (AC8)" do
    it "falls back to chronological order instead of erroring" do
      get alumni_path, params: { sort: "email" }

      expect(response).to have_http_status(:ok)
      body = table_body_text
      expect(body.index("Jane Doe")).to be < body.index("John Smith")
      expect(body.index("John Smith")).to be < body.index("Alex Chen")
    end
  end

  def table_body_text
    Nokogiri::HTML::Document.parse(response.body).at_css("table.alumni-table tbody")&.text.to_s
  end
end

# T5-10: Update existing TASK alumni records
# Acceptance criteria covered:
#   1. A user can select an existing alumni record and update its information.
#   2. Valid changes are stored and displayed in the records page.
#   3. Missing required information prevents the update and displays an error.
#   4. Information not modified remains unchanged.
#   5. Successful updates remain stored on subsequent requests.
RSpec.describe "PATCH /alumni/:id", type: :request do
  let!(:alumnus) do
    Alumnus.create!(
      name: "Jane Doe",
      email: "jane@example.com",
      linkedin_url: "https://linkedin.com/in/janedoe",
      company: "Google",
      role: "Software Engineer",
      years_involved: "2021, 2022"
    )
  end

  # T5-13: updating an alumnus now requires a signed-in TASK executive.
  before { sign_in_as(email: "tasktamu@tamu.edu") }

  it "can clear all optional built-in and custom fields manually" do
    FieldDefinition.create!(label: "Phone")
    alumnus.update!(custom_data: { "phone" => "001" })
    patch alumnus_path(alumnus), params: { alumnus: {
      email: "", linkedin_url: "", years_involved: "", company: "", role: "", custom_data: { phone: "" }
    } }
    expect(response).to redirect_to(alumni_path)
    expect(alumnus.reload.name).to eq("Jane Doe")
    expect(alumnus.attributes.values_at("email", "linkedin_url", "years_involved", "company", "role")).to all(eq(""))
    expect(alumnus.custom_data).to eq({})
    patch alumnus_path(alumnus), params: { alumnus: { name: "Updated Name Only" } }
    expect(response).to redirect_to(alumni_path)
    expect(alumnus.reload.name).to eq("Updated Name Only")
  end

  context "with valid information" do
    it "updates the alumni record and preserves unchanged fields" do
      patch alumnus_path(alumnus), params: {
        alumnus: {
          company: "Microsoft"
        }
      }

      alumnus.reload

      expect(alumnus.company).to eq("Microsoft")
      expect(alumnus.name).to eq("Jane Doe")
      expect(alumnus.email).to eq("jane@example.com")
      expect(alumnus.linkedin_url).to eq("https://linkedin.com/in/janedoe")
      expect(alumnus.role).to eq("Software Engineer")
      expect(alumnus.years_involved).to eq("2021, 2022")

      expect(response).to redirect_to(alumni_path)

      follow_redirect!

      expect(response.body).to include("Alumnus was successfully updated.")
      expect(response.body).to include("Microsoft")
    end
  end

  context "with missing required information" do
    it "does not update the alumni record and displays the validation error" do
      patch alumnus_path(alumnus), params: {
        alumnus: {
          name: ""
        }
      }

      alumnus.reload

      expect(alumnus.name).to eq("Jane Doe")
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name can&#39;t be blank")
    end
  end
end
