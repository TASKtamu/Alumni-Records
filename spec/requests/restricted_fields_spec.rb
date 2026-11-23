require "rails_helper"

# T5-24: Restrict alumni categories visibility
# Acceptance criteria covered:
#   1. A user can select which alumni fields appear as columns in the directory.
#   2. Fields that are not selected are hidden from the directory view.
#   3. An administrator can reveal the hidden fields for a record while signed in.
#   4. Hidden field values are not in the page sent to a non-administrator.
#   5. A non-administrator cannot retrieve hidden field values by other means.
#   6. Hidden fields remain stored and are not deleted from the alumni record.
#   7. The selected visibility settings remain applied when the page is reloaded.
RSpec.describe "Restricted alumni fields", type: :request do
  let!(:finance) { Tag.create!(name: "Secret Tag") }
  let!(:zoe) do
    Alumnus.create!(
      name: "Zoe Finch", email: "zoe.private@example.com",
      linkedin_url: "https://linkedin.com/in/zoe-private", company: "Hidden Corp",
      role: "Hidden Role", years_involved: "1999"
    ).tap { |alumnus| alumnus.tags << finance }
  end
  let!(:amy) do
    Alumnus.create!(name: "Amy Park", email: "amy@example.com",
                    linkedin_url: "https://linkedin.com/in/amy", company: "Apex", role: "Analyst",
                    years_involved: "2021")
  end

  HIDDEN_VALUES = [
    "zoe.private@example.com", "linkedin.com/in/zoe-private", "Hidden Corp", "Hidden Role",
    "Secret Tag", "1999"
  ].freeze

  def page
    Nokogiri::HTML(response.body)
  end

  def row_names
    page.css("tbody tr td:first-child").map { |cell| cell.text.strip }
  end

  def hide(*keys, from: "member")
    keys.each { |key| HiddenField.create!(key: key, audience: from) }
  end

  def headings
    page.css("thead th").map { |th| th.text.strip }
  end

  def hide_all
    hide(*HiddenField::BUILT_IN_FIELDS.keys)
  end

  def expect_no_hidden_values
    HIDDEN_VALUES.each { |value| expect(response.body).not_to include(value) }
  end

  describe "choosing columns (AC1, AC7)" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "shows each audience's current settings in the Manage Fields preview" do
      hide("email")
      hide("company", from: "executive")

      get field_definitions_path

      expect(page.at_css("#member_built_in_email")["checked"]).to be_nil
      expect(page.at_css("#member_built_in_company")["checked"]).not_to be_nil
      expect(page.at_css("#executive_built_in_email")["checked"]).not_to be_nil
      expect(page.at_css("#executive_built_in_company")["checked"]).to be_nil
    end

    it "saves separate columns for members and executives and keeps them on reload" do
      patch directory_columns_path, params: {
        member: { built_in: %w[ company role ] },
        executive: { built_in: %w[ email company role ] }
      }

      expect(response).to redirect_to(field_definitions_path)
      2.times do
        get alumni_path
        expect(headings).to eq([ "Name", "Email", "Company", "Role", "Actions", "Select all" ])
      end

      delete logout_path
      get alumni_path
      expect(headings).to eq(%w[ Name Company Role ])
    end

    it "hides every optional column when nothing is checked" do
      patch directory_columns_path, params: { member: { built_in: [ "" ] }, executive: { built_in: [ "" ] } }

      get alumni_path
      expect(headings).to eq([ "Name", "Actions", "Select all" ])
    end

    it "previews records with hidden columns marked" do
      hide("company")

      get field_definitions_path

      preview = page.at_css("table.column-preview")
      expect(preview.text).to include("Zoe Finch", "Hidden Corp")
      expect(preview.at_css("td[data-column='built_in_company']")["class"]).to include("is-hidden")
      expect(preview.at_css("td[data-column='built_in_role']")["class"]).not_to include("is-hidden")
    end

    it "lists user-defined fields as preview columns" do
      field = FieldDefinition.create!(label: "Age", visibility: "executive_only")

      get field_definitions_path

      expect(page.at_css("#member_custom_#{field.key}")["checked"]).to be_nil
      expect(page.at_css("#executive_custom_#{field.key}")["checked"]).not_to be_nil
    end
  end

  describe "the directory (AC2)" do
    before { hide("company") }

    it "keeps each row lined up with its headings" do
      get alumni_path

      expect(page.css("#alumnus_#{zoe.id} td").size).to eq(page.css("thead th").size)
    end

    it "still shows a column hidden from members to executives" do
      sign_in_as_admin(email: "tasktamu@tamu.edu")
      get alumni_path

      expect(page.at_css("table").text).to include("Hidden Corp")
    end

    it "takes a column out of the executives' table without hiding it from members" do
      hide("role", from: "executive")

      sign_in_as_admin(email: "tasktamu@tamu.edu")
      get alumni_path
      expect(page.at_css("table").text).not_to include("Hidden Role")
      expect(page.css("#alumnus_#{zoe.id} td").size).to eq(page.css("thead th").size)

      delete logout_path
      get alumni_path
      expect(page.at_css("table").text).to include("Hidden Role")
    end

    it "uses the executives' choice for user-defined fields" do
      FieldDefinition.create!(label: "Phone Number", visibility: "executive_only")
      FieldDefinition.create!(label: "Major", shown_to_executives: false)
      sign_in_as_admin(email: "tasktamu@tamu.edu")

      get alumni_path

      expect(page.at_css("thead").text).to include("Phone Number")
      expect(page.at_css("thead").text).not_to include("Major")
    end
  end

  describe "revealing a record (AC3)" do
    before { hide_all }

    it "shows hidden fields to an authorized executive in the record panel" do
      sign_in_as_admin(email: "tasktamu@tamu.edu")

      get alumnus_path(zoe)

      details = page.at_css(".alumnus-details").text
      HIDDEN_VALUES.each { |value| expect(details).to include(value) }
    end

    it "gives executives a Details link to reveal a record" do
      sign_in_as_admin(email: "tasktamu@tamu.edu")
      get alumni_path

      link = page.at_css("#alumnus_#{zoe.id} .alumni-actions a[data-turbo-frame='alumnus_sidebar']")
      expect(link.text).to eq("Details")
    end
  end

  describe "visitors who are not signed in (AC4, AC5)" do
    before { hide_all }

    it "leaves hidden values out of the directory page" do
      get alumni_path

      expect_no_hidden_values
      expect(page.css("thead th").map { |th| th.text.strip }).to eq(%w[ Name ])
    end

    it "leaves hidden values out of the record page and panel" do
      get alumnus_path(zoe)

      expect_no_hidden_values
    end

    it "leaves hidden values out of the JSON record and list" do
      get alumnus_path(zoe, format: :json)
      expect_no_hidden_values

      get alumni_path(format: :json)
      expect_no_hidden_values
    end

    it "offers no filters for hidden fields" do
      get alumni_path

      %w[ company role tag_id ].each do |field|
        expect(page.at_css("[name='#{field}']:not([type='hidden'])")).to be_nil
      end
    end

    it "does not match hidden fields when searching" do
      [ "zoe.private", "Hidden Corp", "Hidden Role" ].each do |query|
        get alumni_path, params: { q: query }

        expect(row_names).to be_empty
      end
    end

    it "still searches by name" do
      get alumni_path, params: { q: "Zoe" }

      expect(row_names).to eq([ "Zoe Finch" ])
    end

    it "ignores hand-written filters on hidden fields" do
      { company: "Nope", role: "Nope", tag_id: finance.id }.each do |field, value|
        get alumni_path, params: { field => value }

        expect(row_names).to contain_exactly("Zoe Finch", "Amy Park")
      end
    end

    it "does not sort by a hidden field" do
      get alumni_path, params: { sort: "company" }

      expect(row_names).to eq([ "Zoe Finch", "Amy Park" ])
    end

    it "keeps the tags page from listing hidden tags" do
      get tags_path

      expect(response).to redirect_to(alumni_path)
    end

    it "does not reveal hidden company or role on the tags page" do
      HiddenField.find_by!(key: "tags").destroy!

      get tags_path, params: { q: "Hidden Corp" }
      expect(response.body).not_to include("Zoe Finch")

      get tags_path
      expect(response.body).not_to include("Hidden Corp")
      expect(response.body).not_to include("Hidden Role")
    end

    it "keeps executive-only user-defined values out of the JSON" do
      field = FieldDefinition.create!(label: "Phone Number", visibility: "executive_only")
      zoe.update!(custom_data: { field.key => "979-555-0100" })

      get alumnus_path(zoe, format: :json)

      expect(response.body).not_to include("979-555-0100")
    end

    it "cannot change the selection" do
      patch directory_columns_path, params: { member: { built_in: HiddenField::BUILT_IN_FIELDS.keys } }

      expect(response).to redirect_to(alumni_path)
      expect(HiddenField.count).to eq(6)
    end

    it "cannot open the preview" do
      get field_definitions_path

      expect(response).to redirect_to(alumni_path)
    end
  end

  it "leaves stored values in place when a field is hidden (AC6)" do
    sign_in_as_admin(email: "tasktamu@tamu.edu")

    patch directory_columns_path, params: { member: { built_in: [ "" ] }, executive: { built_in: [ "" ] } }

    expect(zoe.reload).to have_attributes(
      email: "zoe.private@example.com", company: "Hidden Corp", role: "Hidden Role"
    )
    expect(zoe.tags).to eq([ finance ])
  end

  it "shows fields that are not hidden to everyone" do
    hide("email")

    get alumnus_path(amy, format: :json)
    expect(response.parsed_body).to include("company" => "Apex", "tags" => [])

    get alumni_path
    expect(page.at_css("table").text).to include("Apex")
  end

  describe "regular signed-in TAMU members" do
    before do
      hide_all
      sign_in_as(email: "member@tamu.edu")
    end

    it "cannot view executive-only alumni information" do
      get alumnus_path(zoe)

      expect_no_hidden_values

      get alumni_path
      expect_no_hidden_values
    end

    it "cannot change directory column settings" do
      expect {
        patch directory_columns_path,
              params: {
                member: { built_in: HiddenField::BUILT_IN_FIELDS.keys }
              }
      }.not_to change(HiddenField, :count)

      expect(response).to redirect_to(alumni_path)
    end

    it "cannot access the Manage Fields page" do
      get field_definitions_path

      expect(response).to redirect_to(alumni_path)
    end
  end
end
