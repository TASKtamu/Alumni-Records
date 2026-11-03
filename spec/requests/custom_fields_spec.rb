require "rails_helper"

# T5-26: Add new columns / field functionality
# Acceptance criteria covered:
#   1. An executive can add a field to the alumni record without a deploy.
#   2. The new field appears on the alumni form and record page.
#   3. A value entered for the field is saved and shown.
#   4. Editing an alumnus does not erase values for fields not on the form.
#   5. A field can be hidden from members.
#   6. Only signed-in executives can manage fields.
RSpec.describe "Custom alumni fields", type: :request do
  let!(:alumnus) do
    Alumnus.create!(
      name: "Jane Doe",
      email: "jane@example.com",
      linkedin_url: "https://linkedin.com/in/janedoe",
      years_involved: "2021"
    )
  end

  describe "adding a field (AC1)" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "creates the field without changing the database structure" do
      expect {
        post field_definitions_path,
             params: { field_definition: { label: "Phone Number", field_type: "text" } }
      }.to change(FieldDefinition, :count).by(1)

      expect(FieldDefinition.last.key).to eq("phone_number")
      expect(Alumnus.column_names).not_to include("phone_number")
    end

    it "rejects a field whose name matches a built-in one" do
      expect {
        post field_definitions_path, params: { field_definition: { label: "Email" } }
      }.not_to change(FieldDefinition, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "the field on the alumni form (AC2)" do
    before do
      FieldDefinition.create!(label: "Phone Number")
      sign_in_as_admin(email: "tasktamu@tamu.edu")
    end

    it "shows an input for it when editing an alumnus" do
      get edit_alumnus_path(alumnus)

      expect(response.body).to include("alumnus[custom_data][phone_number]")
      expect(response.body).to include("Phone Number")
    end
  end

  describe "saving and showing a value (AC3)" do
    before do
      FieldDefinition.create!(label: "Phone Number")
      sign_in_as_admin(email: "tasktamu@tamu.edu")
    end

    it "stores the value submitted with the record" do
      patch alumnus_path(alumnus),
            params: { alumnus: { custom_data: { phone_number: "979-555-0134" } } }

      expect(alumnus.reload.custom_value("phone_number")).to eq("979-555-0134")
    end

    it "shows the value on the record page" do
      alumnus.update!(custom_data: { "phone_number" => "979-555-0134" })

      get alumnus_path(alumnus)

      expect(response.body).to include("979-555-0134")
    end

    it "shows the field as a column in the alumni table" do
      alumnus.update!(custom_data: { "phone_number" => "979-555-0134" })

      get alumni_path

      expect(response.body).to include("Phone Number")
      expect(response.body).to include("979-555-0134")
    end

    it "ignores a key that does not match any field" do
      patch alumnus_path(alumnus),
            params: { alumnus: { custom_data: { salary: "90000" } } }

      expect(alumnus.reload.custom_data).to eq({})
    end
  end

  # The case that makes this safe to build alongside the spreadsheet import:
  # a write that knows about one field must not disturb the others.
  describe "a partial write (AC4)" do
    before do
      FieldDefinition.create!(label: "Phone Number")
      FieldDefinition.create!(label: "Major")
      alumnus.update!(custom_data: { "phone_number" => "979-555-0134" })
      sign_in_as_admin(email: "tasktamu@tamu.edu")
    end

    it "keeps values for fields that were not submitted" do
      patch alumnus_path(alumnus),
            params: { alumnus: { custom_data: { major: "Accounting" } } }

      expect(alumnus.reload.custom_data).to eq(
        { "phone_number" => "979-555-0134", "major" => "Accounting" }
      )
    end

    it "keeps them when an ordinary edit submits no custom fields at all" do
      patch alumnus_path(alumnus), params: { alumnus: { company: "Deloitte" } }

      expect(alumnus.reload.company).to eq("Deloitte")
      expect(alumnus.reload.custom_value("phone_number")).to eq("979-555-0134")
    end
  end

  describe "hiding a field from members (AC5)" do
    before do
      FieldDefinition.create!(label: "Private Notes", visibility: "executive_only")
      alumnus.update!(custom_data: { "private_notes" => "Donor prospect" })
    end

    it "does not show it to a signed-out member" do
      get alumnus_path(alumnus)

      expect(response.body).not_to include("Donor prospect")
      expect(response.body).not_to include("Private Notes")
    end

    it "shows it to a signed-in executive" do
      sign_in_as_admin(email: "tasktamu@tamu.edu")

      get alumnus_path(alumnus)

      expect(response.body).to include("Donor prospect")
    end

    it "keeps it out of the alumni table for a signed-out member" do
      get alumni_path

      expect(response.body).not_to include("Donor prospect")
      expect(response.body).not_to include("Private Notes")
    end
  end

  describe "who may manage fields (AC6)" do
    it "redirects a signed-out visitor away from the management page" do
      get field_definitions_path

      expect(response).to redirect_to(alumni_path)
    end

    it "does not let a signed-out visitor create a field" do
      expect {
        post field_definitions_path, params: { field_definition: { label: "Phone Number" } }
      }.not_to change(FieldDefinition, :count)
    end
  end
end
