
require "rails_helper"
require "zip"

# T5-21: Export alumni records to XLSX
RSpec.describe "Alumni XLSX export", type: :request do
  let!(:jane) do
    Alumnus.create!(
      name: "Jane Doe",
      email: "jane@example.com",
      linkedin_url: "https://linkedin.com/in/janedoe",
      company: "Google",
      role: "Engineer",
      years_involved: "2021"
    )
  end

  let!(:john) do
    Alumnus.create!(
      name: "John Smith",
      email: "john@example.com",
      linkedin_url: "https://linkedin.com/in/johnsmith",
      company: "Microsoft",
      role: "Manager",
      years_involved: "2022"
    )
  end

  # Read the worksheet data from the downloaded XLSX.
  def spreadsheet_rows
    rows = []

    Zip::File.open_buffer(response.body) do |zip|
        xml = Nokogiri::XML(zip.read("xl/worksheets/sheet1.xml"))

        rows = xml.xpath("//*[local-name()='sheetData']/*[local-name()='row']").map do |row|
        row.xpath("./*[local-name()='c']").map do |cell|
            cell.xpath(".//*[local-name()='t' or local-name()='v']")
                .map(&:text).join
        end
      end
    end

    rows
  end

  describe "export access" do
    it "allows a signed-in executive to view the export page" do
      sign_in_as_admin(email: "tasktamu@tamu.edu")

      get export_alumni_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Export Alumni Records")
    end

    it "prevents signed-out visitors from accessing the export page" do
      get export_alumni_path

      expect(response).to redirect_to(alumni_path)
    end

    it "prevents signed-out visitors from downloading XLSX files" do
      get alumni_path(format: :xlsx), params: { columns: [ "name" ] }

      expect(response).to redirect_to(alumni_path)
    end

    it "prevents regular members from downloading XLSX files" do
      sign_in_as(email: "member@tamu.edu")

      get alumni_path(format: :xlsx),
          params: { columns: [ "name" ] }

      expect(response).to redirect_to(alumni_path)
    end
  end

  describe "downloading alumni records" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "downloads an XLSX file" do
      get alumni_path(format: :xlsx), params: { columns: [ "name" ] }

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq(
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
      )
      expect(response.headers["Content-Disposition"]).to include(".xlsx")
    end

    it "includes only the selected columns" do
      get alumni_path(format: :xlsx),
          params: { columns: %w[name email] }

      rows = spreadsheet_rows

      expect(rows.first).to eq([ "Name", "Email" ])
      expect(rows.flatten).to include("Jane Doe", "jane@example.com")
      expect(rows.flatten).not_to include("Google")
    end

    it "includes selected custom fields" do
      FieldDefinition.create!(label: "Phone Number")
      jane.update!(custom_data: { "phone_number" => "979-555-0134" })

      get alumni_path(format: :xlsx),
          params: { columns: [ "name", "custom:phone_number" ] }

      rows = spreadsheet_rows

      expect(rows.first).to eq([ "Name", "Phone Number" ])
      expect(rows.flatten).to include("979-555-0134")
    end

    it "exports only alumni matching the selected filters" do
      get alumni_path(format: :xlsx),
          params: {
            columns: [ "name" ],
            company: "Google"
          }

      rows = spreadsheet_rows.flatten

      expect(rows).to include("Jane Doe")
      expect(rows).not_to include("John Smith")
    end

    it "does not download when no columns are selected" do
      get alumni_path(format: :xlsx)

      expect(response).to redirect_to(export_alumni_path)
    end

    it "exports alumni in the selected sorting order" do
      get alumni_path(format: :xlsx),
        params: { columns: [ "name" ], sort: "name" }

      rows = spreadsheet_rows

      expect(rows.drop(1).flatten).to eq([ "Jane Doe", "John Smith" ])
    end

    it "includes selected tags in the spreadsheet" do
      tag = Tag.create!(name: "Mentor")
      jane.tags << tag

      get alumni_path(format: :xlsx),
        params: { columns: [ "name", "tags" ] }

      rows = spreadsheet_rows

      expect(rows.first).to eq([ "Name", "Tags" ])
      expect(rows.flatten).to include("Mentor")
    end

    it "ignores invalid column selections" do
      get alumni_path(format: :xlsx),
        params: { columns: [ "name", "password", "unknown_field" ] }

      rows = spreadsheet_rows

      expect(rows.first).to eq([ "Name" ])
      expect(rows.flatten).to include("Jane Doe")
    end
  end
end
