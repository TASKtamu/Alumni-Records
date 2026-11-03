require "rails_helper"

# Tests the CSV import the same way a person uses it in the browser.

# These tests cover signing in, uploading a file, checking columns, reviewing choices, using Back or Cancel, and finishing the import. They also check that private information stays hidden and an old import cannot be submitted twice.

RSpec.describe "Alumni CSV import", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  def token
    Nokogiri::HTML(response.body).at_css("input[name='import_token']")["value"]
  end

  def upload(csv = "Name\nCasey Practice\n")
    file = Rack::Test::UploadedFile.new(
      StringIO.new(csv), "application/octet-stream", original_filename: "practice.csv"
    )
    post alumni_import_path, params: { file: file }
  end

  def preview_csv(csv = "Name\nCasey Practice\n")
    upload(csv)
    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    mapping = document.css("select[name^='mapping']").to_h do |select|
      index = select["name"][/\[(\d+)\]/, 1]
      [
        index,
        {
          destination: select.at_css("option[selected]")["value"],
          label: document.at_css("input[name='mapping[#{index}][label]']")["value"]
        }
      ]
    end
    post preview_alumni_import_path, params: { import_token: token, mapping: mapping }
  end

  def refresh(choices = {})
    post preview_alumni_import_path, params: { import_token: token, decisions: choices }
  end

  def review_summary
    Nokogiri::HTML(response.body).at_css(".import-summary").text.squish
  end

  # Serialize the rendered form the way a browser would, including the CSRF and encrypted import tokens. This catches bugs caused by testing hand-built params.
  def review_form_params(document = Nokogiri::HTML(response.body), selector: "#review-choices")
    pairs = document.at_css(selector).css("input[name], select[name]").filter_map do |input|
      next if %w[ checkbox radio ].include?(input["type"]) && !input["checked"]

      value = if input.name == "select"
        (input.at_css("option[selected]") || input.at_css("option"))["value"]
      else
        input["value"]
      end
      [ input["name"], value ]
    end
    Rack::Utils.parse_nested_query(URI.encode_www_form(pairs))
  end

  it "protects every stage and shows the entry point only after sign-in" do
    endpoints = [
      [ :get, :new_alumni_import_path ],
      [ :post, :alumni_import_path ],
      [ :post, :mapping_alumni_import_path ],
      [ :post, :preview_alumni_import_path ],
      [ :post, :confirm_alumni_import_path ],
      [ :post, :cancel_alumni_import_path ]
    ]
    endpoints.each do |method, path|
      expect { public_send(method, public_send(path)) }.not_to change { [ Alumnus.count, FieldDefinition.count ] }
      expect(response).to redirect_to(alumni_path)
    end

    get alumni_path
    expect(response.body).not_to include(new_alumni_import_path)
    sign_in_as_admin(email: "tasktamu@tamu.edu")
    get alumni_path
    expect(response.body).to include(new_alumni_import_path)
  end

  context "when signed in" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "uses valid rendered CSRF tokens and rejects missing tokens" do
      protection = AlumniImportsController.allow_forgery_protection
      per_form = AlumniImportsController.per_form_csrf_tokens
      AlumniImportsController.allow_forgery_protection = true
      AlumniImportsController.per_form_csrf_tokens = true

      get new_alumni_import_path
      upload_params = review_form_params(selector: "form[action='#{alumni_import_path}']")
      upload_params["file"] = Rack::Test::UploadedFile.new(
        StringIO.new("Name,Email\nCasey,casey@example.com\n"),
        "text/csv",
        original_filename: "practice.csv"
      )
      post alumni_import_path, params: upload_params
      post preview_alumni_import_path,
           params: review_form_params(selector: "form[action='#{preview_alumni_import_path}']")
      expect { post confirm_alumni_import_path, params: review_form_params }.to change(Alumnus, :count).by(1)
      expect(response).to redirect_to(alumni_path)

      get new_alumni_import_path
      upload_params = review_form_params(selector: "form[action='#{alumni_import_path}']")
      upload_params["file"] = Rack::Test::UploadedFile.new(
        StringIO.new("Name,Email\nOther,other@example.com\n"),
        "text/csv",
        original_filename: "practice.csv"
      )
      post alumni_import_path, params: upload_params
      post preview_alumni_import_path,
           params: review_form_params(selector: "form[action='#{preview_alumni_import_path}']")
      expect do
        post confirm_alumni_import_path, params: review_form_params.except("authenticity_token")
      end.not_to change(Alumnus, :count)
      expect(response).to have_http_status(:unprocessable_content)
    ensure
      AlumniImportsController.allow_forgery_protection = protection
      AlumniImportsController.per_form_csrf_tokens = per_form
    end

    it "validates uploads and shows editable column suggestions without writing" do
      get new_alumni_import_path
      expect(response).to have_http_status(:ok)

      post alumni_import_path
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Choose a UTF-8 CSV", "Nothing was imported")

      upload("Name,Email\nCasey\n")
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Row 2: expected 2 columns")

      expect { upload("Name,Phone Number\nCasey,001-555-0100\n") }
        .not_to change { [ Alumnus.count, FieldDefinition.count ] }
      expect(response.body).to include(
        "Check your columns", "Phone Number", "001-555-0100",
        "Add as a new private field", "Do not import this column"
      )
      expect(response.headers["Cache-Control"]).to eq("no-store")
    end

    it "reviews email-less rows safely and creates selected people and private fields" do
      csv = "First Name,Last Name,Year Joined,Year End,Phone Number\n" \
            "Casey,Practice,2022,,001-555-0100\n"
      expect { preview_csv(csv) }.not_to change { [ Alumnus.count, FieldDefinition.count ] }
      expect(review_summary).to eq("0 to add 0 to update 1 left alone")
      expect(response.body).to include("People without email", "Finish without changes")

      refresh(without_email: "1")
      expect(review_summary).to eq("1 to add 0 to update 0 left alone")
      post confirm_alumni_import_path, params: { import_token: token }
      follow_redirect!

      expect(response.body).to include(
        "Added: 1; updated: 0; left alone: 0; already up to date: 0",
        "Rows without email: 1 (added: 1)"
      )
      record = Alumnus.last
      expect(record.attributes).to include("name" => "Casey Practice", "email" => nil, "years_involved" => "2022")
      expect(record.custom_value("phone_number")).to eq("001-555-0100")
      expect(FieldDefinition.find_by!(key: "phone_number").visibility).to eq("executive_only")
    end

    it "does not expose imported private values to signed-out HTML or JSON" do
      preview_csv("Name,Private Phone\nCasey,001-555-0199\n")
      refresh(without_email: "1")
      post confirm_alumni_import_path, params: { import_token: token }
      record = Alumnus.last
      delete logout_path

      [
        alumni_path,
        alumnus_path(record),
        alumnus_path(record, format: :json)
      ].each do |path|
        get path

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("001-555-0199", "Private Phone", "private_phone")
      end

      get alumni_path(format: :json)

      expect(response).to have_http_status(:not_acceptable)

      expect(response.body).not_to include("001-555-0199")
      expect(response.body).not_to include("Private Phone")
      expect(response.body).not_to include("private_phone")
    end

    it "supports Back, Cancel, and an all-skipped finish without writing" do
      preview_csv("Name,Phone\nCasey,001\n")
      expect { post mapping_alumni_import_path, params: { import_token: token } }
        .not_to change { [ Alumnus.count, FieldDefinition.count ] }
      expect(response.body).to include("Check your columns")

      saved_token = token
      expect { post cancel_alumni_import_path, params: { import_token: saved_token } }
        .not_to change { [ Alumnus.count, FieldDefinition.count ] }
      expect(response).to redirect_to(alumni_path)
      post preview_alumni_import_path, params: { import_token: saved_token }
      expect(response).to have_http_status(:unprocessable_content)

      preview_csv("Name,Phone\nOther,002\n")
      expect { post confirm_alumni_import_path, params: { import_token: token } }
        .not_to change { [ Alumnus.count, FieldDefinition.count ] }
      follow_redirect!
      expect(response.body).to include("No records changed.", "left alone: 1")
    end

    it "applies group and per-person choices to matched alumni" do
      first = Alumnus.create!(name: "Saved First", email: "first@example.com", company: "Saved Co")
      second = Alumnus.create!(name: "Saved Second", email: "second@example.com", company: "Keep Co")
      preview_csv("Email,Company\nfirst@example.com,Incoming Co\nsecond@example.com,Other Co\n")

      expect(response.body).to include("Saved Co", "Incoming Co", "Fill empty fields", "Use CSV values")
      refresh(duplicates: "overwrite", rows: { "3" => "skip" })
      post confirm_alumni_import_path, params: { import_token: token }

      expect(first.reload.company).to eq("Incoming Co")
      expect(second.reload.company).to eq("Keep Co")
      follow_redirect!
      expect(response.body).to include("updated: 1; left alone: 1")
    end

    it "shows accurate before-and-after results for every existing-record choice" do
      %w[ Phone Mentor Notes ].each do |label|
        FieldDefinition.create!(label: label, visibility: "executive_only")
      end

      %w[ skip append overwrite ].each_with_index do |action, index|
        email = "casey#{index}@example.com"
        record = Alumnus.create!(
          name: "Casey", email: email, company: "Saved Co", years_involved: "2024",
          custom_data: { "phone" => "001", "notes" => "Keep these notes" }
        )
        preview_csv(
          "Name,Email,Company,Role,Years Involved,Phone,Mentor,Notes\n" \
          "Incoming Casey,#{email},New Co,Analyst,,999,Morgan,\n"
        )
        refresh(duplicates: action)

        table = Nokogiri::HTML(response.body).at_css(".import-comparison")
        rows = table.css("tbody tr").to_h do |row|
          [ row.at_css("th").text, row.css("td").map { |cell| cell.text.squish } ]
        end
        expected = {
          "Name" => action == "overwrite" ? "Incoming Casey" : "Casey",
          "Email" => email,
          "Company" => action == "overwrite" ? "New Co" : "Saved Co",
          "Role" => action == "skip" ? "Empty" : "Analyst",
          "Years involved" => "2024",
          "Phone" => action == "overwrite" ? "999" : "001",
          "Mentor" => action == "skip" ? "Empty" : "Morgan",
          "Notes" => "Keep these notes"
        }
        expect(rows.transform_values(&:last)).to eq(expected)
        expect(rows.fetch("Years involved")[1]).to include("Blank", "keeps existing value")

        post confirm_alumni_import_path, params: review_form_params
        record.reload
        actual = {
          "Name" => record.name,
          "Email" => record.email,
          "Company" => record.company,
          "Role" => record.role.presence || "Empty",
          "Years involved" => record.years_involved,
          "Phone" => record.custom_value("phone"),
          "Mentor" => record.custom_value("mentor").presence || "Empty",
          "Notes" => record.custom_value("notes")
        }
        expect(actual).to eq(expected)
      end
    end

    it "shows simple choices for unmatched rows and accepts unchanged browser defaults" do
      saved = Alumnus.create!(name: "Saved Casey", email: "casey@example.com")
      preview_csv(
        "Name,Email,Company\nIncoming Casey,casey@example.com,\n" \
        "Morgan,morgan@example.com,New Co\nNo Email,,\n"
      )
      document = Nokogiri::HTML(response.body)
      expect(document.css(".import-review-section h2").map(&:text)).to eq(
        [ "Already in your directory (1)", "New people (1)", "People without email (1)" ]
      )
      expect(document.at_css("select[name='decisions[rows][3]']").css("option").map(&:text))
        .to eq([ "Add as new", "Don't add" ])
      expect(document.at_css("[data-import-review-target='missingAction']").text).to eq("Don't add")

      expect { post confirm_alumni_import_path, params: review_form_params }.to change(Alumnus, :count).by(1)
      expect(saved.reload.name).to eq("Saved Casey")
      expect(Alumnus.find_by!(email: "morgan@example.com").name).to eq("Morgan")
    end

    it "forces a fresh preview for changed group and individual choices without JavaScript" do
      record = Alumnus.create!(name: "Casey", email: "casey@example.com", company: "Saved Co")
      preview_csv(
        "Name,Email,Company\nCasey,casey@example.com,New Co\n" \
        "Morgan,morgan@example.com,Other Co\n"
      )
      changed = review_form_params
      changed["decisions"]["duplicates"] = "overwrite"
      changed["decisions"]["rows"]["3"] = "skip"

      expect { post confirm_alumni_import_path, params: changed }
        .not_to change { [ Alumnus.count, record.reload.company ] }
      expect(response.body).to include("Your choices have been updated")
      expect(review_summary).to eq("0 to add 1 to update 1 left alone")

      post confirm_alumni_import_path, params: review_form_params
      expect(record.reload.company).to eq("New Co")
      expect(Alumnus.find_by(email: "morgan@example.com")).to be_nil
    end

    it "requires a fresh preview when the missing-email checkbox changes without JavaScript" do
      preview_csv
      document = Nokogiri::HTML(response.body)
      document.at_css("input[name='decisions[without_email]']")["checked"] = "checked"

      expect { post confirm_alumni_import_path, params: review_form_params(document) }
        .not_to change(Alumnus, :count)
      expect(review_summary).to eq("1 to add 0 to update 0 left alone")

      document = Nokogiri::HTML(response.body)
      document.at_css("input[name='decisions[without_email]']").remove_attribute("checked")
      expect { post confirm_alumni_import_path, params: review_form_params(document) }
        .not_to change(Alumnus, :count)
      expect(review_summary).to eq("0 to add 0 to update 1 left alone")
      expect(response.body).to include("Finish without changes")
    end

    it "shows mapping and row errors without importing anything" do
      upload("Name,Extra\nCasey,secret\n")
      post preview_alumni_import_path, params: {
        import_token: token,
        mapping: {
          "0" => { destination: "name" },
          "1" => { destination: "name" }
        }
      }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("same destination")

      preview_csv("Name,Email\nCasey,invalid\n")
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Row(s) 2: invalid email", "upload again")
      expect(Nokogiri::HTML(response.body).at_css("button[formaction='#{confirm_alumni_import_path}']"))
        .to be_nil
      expect { post confirm_alumni_import_path, params: { import_token: token } }.not_to change(Alumnus, :count)
      expect(response.body).to include("Nothing was imported")
    end

    it "requires a fresh review or remapping when reviewed database state changes" do
      record = Alumnus.create!(name: "Casey", email: "casey@example.com", company: "Original")
      preview_csv("Email,Company\ncasey@example.com,Incoming\n")
      refresh(duplicates: "overwrite")
      record.update!(company: "Changed elsewhere")

      post confirm_alumni_import_path, params: { import_token: token }
      expect(response).to have_http_status(:conflict)
      expect(response.body).to include("Nothing was imported", "Changed elsewhere")
      expect(record.reload.company).to eq("Changed elsewhere")

      preview_csv("Name,Phone\nOther,001\n")
      refresh(without_email: "1")
      FieldDefinition.create!(label: "Phone", visibility: "member")
      expect { post confirm_alumni_import_path, params: { import_token: token } }
        .not_to change(Alumnus, :count)
      expect(response).to have_http_status(:conflict)
      expect(response.body).to include("Check your columns", "Nothing was imported")
    end

    it "rejects replay, wrong-user, tampered, and expired import state" do
      preview_csv
      refresh(without_email: "1")
      reviewed_token = token
      session_key = Rails.application.config.session_options[:key]
      previous_cookie = cookies[session_key]
      post confirm_alumni_import_path, params: { import_token: reviewed_token }

      cookies[session_key] = previous_cookie
      expect { post confirm_alumni_import_path, params: { import_token: reviewed_token } }
        .not_to change(Alumnus, :count)
      expect(response).to have_http_status(:conflict)

      preview_csv("Name\nWrong User\n")
      user_token = token
      sign_in_as_admin(email: "another@tamu.edu", uid: "different-user")
      post preview_alumni_import_path, params: { import_token: user_token }
      expect(response).to have_http_status(:unprocessable_content)

      sign_in_as_admin(email: "tasktamu@tamu.edu")

      post confirm_alumni_import_path, params: { import_token: "tampered" }
      expect(response).to have_http_status(:unprocessable_content)

      preview_csv("Name\nExpiring\n")
      expiring_token = token
      travel 21.minutes do
        post preview_alumni_import_path, params: { import_token: expiring_token }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("invalid or expired")
      end
    end

    it "keeps CSV contents out of URLs, cookies, filtered parameters, and SQL logs" do
      output = StringIO.new
      original_logger = ActiveRecord::Base.logger
      ActiveRecord::Base.logger = ActiveSupport::Logger.new(output)

      preview_csv("Name,Email\nPrivate SQL Marker,private-sql-marker@example.com\n")
      document = Nokogiri::HTML(response.body)
      expect(document.css("form").all? { |form| form["method"] == "post" }).to be(true)
      expect(document.css("a, form").map { |node| node["href"] || node["action"] }.join)
        .not_to include("import_token", "Private SQL Marker")

      session_key = Rails.application.config.session_options[:key]
      expect(cookies[session_key].bytesize).to be < 2_000
      filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
      expect(filter.filter("import_token" => token)["import_token"]).to eq("[FILTERED]")

      post confirm_alumni_import_path, params: { import_token: token }
      expect(response).to redirect_to(alumni_path)
      expect(output.string).not_to include("Private SQL Marker", "private-sql-marker@example.com")
    ensure
      ActiveRecord::Base.logger = original_logger
    end
  end
end
