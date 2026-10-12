require "rails_helper"

# T5-22 / U6 in the Sprint 2 user acceptance form (rows 80-83):
#   AC1: TASK colors, fonts, and logo match the customer-approved reference.
#   AC2: Branding is consistent across application pages.
#   AC3: Text and controls remain readable against their backgrounds.
#   AC4: The application remains usable on desktop and mobile screens.
# Request specs check branding assets referenced by the HTML and accessible markup.
# Customer approval, rendered fonts/colors, contrast, focus visibility, and actual
# desktop/mobile layout (including Filter alignment) still require browser checks.
RSpec.describe "TASK branding (T5-22 / U6)", type: :request do
  let(:alumnus) do
    Alumnus.create!(
      name: "Jane Doe",
      email: "jane@example.com",
      linkedin_url: "https://linkedin.com/in/janedoe",
      years_involved: "2024"
    )
  end

  let(:document) { Nokogiri::HTML(response.body) }

  context "viewing the directory while signed out (sunny day, AC1, AC2)" do
    before { get root_path }

    it "includes the TASK logo, favicon, page title, and shared branding stylesheet" do
      expect(response).to have_http_status(:ok)
      expect_shared_branding
      expect(document.at_css("title").text).to include("TASK Alumni Directory")
    end

    it "keeps Admin Login available beside the TASK logo" do
      expect(document.at_css("header a[href='#{root_path}'] img[alt='TASK Consulting']")).to be_present
      login = document.at_css("header form[action='/auth/google_oauth2']")
      expect(login).to be_present
      expect(login["method"]).to eq("post")
      expect(login.at_css("button").text).to eq("Admin Login")
      expect(login.at_css("button")["data-turbo"]).to eq("false")
    end
  end

  context "visiting application pages as an executive (sunny day, AC2)" do
    before { sign_in_as(email: "tasktamu@tamu.edu") }

    {
      "home page" => -> { root_path },
      "alumni directory" => -> { alumni_path },
      "alumnus details page" => -> { alumnus_path(alumnus) },
      "new-alumnus form" => -> { new_alumnus_path },
      "edit-alumnus form" => -> { edit_alumnus_path(alumnus) },
      "Help Center" => -> { help_path },
      "Member Help page" => -> { member_help_path },
      "Executive Help page" => -> { executive_help_path }
    }.each do |page_name, path|
      it "shares the TASK logo, title, and stylesheet on the #{page_name}" do
        get instance_exec(&path)

        expect(response).to have_http_status(:ok)
        expect_shared_branding
      end
    end
  end

  context "opening static error pages (rainy day, AC2)" do
    %w[400.html 404.html 406-unsupported-browser.html 422.html 500.html].each do |filename|
      it "keeps TASK branding on the #{filename.delete_suffix('.html')} error page" do
        get "/#{filename}"

        # A direct request serves the error document as a normal static file.
        expect(response).to have_http_status(:ok)
        expect_shared_branding
      end
    end
  end

  context "submitting incomplete alumni details (rainy day, AC2; AC3 markup only)" do
    it "keeps TASK branding and exposes validation messages as an alert" do
      sign_in_as(email: "tasktamu@tamu.edu")

      post alumni_path, params: { alumnus: {
        name: "", email: "", linkedin_url: "", years_involved: ""
      } }

      expect(response).to have_http_status(:unprocessable_content)
      expect_shared_branding
      errors = document.css("main .validation-errors[role='alert'] li")
      expect(errors.map(&:text)).to include("Name can't be blank", "Email can't be blank")
    end
  end

  context "supporting desktop and mobile navigation (AC4, markup only)" do
    {
      "alumni directory" => -> { alumni_path },
      "alumnus details page" => -> { alumnus_path(alumnus) }
    }.each do |page_name, path|
      it "provides a device-width viewport and keyboard-focusable table region on the #{page_name}" do
        alumnus
        get instance_exec(&path)

        expect(response).to have_http_status(:ok)
        viewport = document.at_css("meta[name='viewport']")
        expect(viewport).to be_present
        expect(viewport["content"]).to include("width=device-width", "initial-scale=1")

        region = document.at_css(".table-scroll[role='region'][tabindex='0']")
        expect(region).to be_present
        expect(region["aria-label"]).to be_present
        expect(region.at_css("table.alumni-table thead")).to be_present
        expect(region.at_css("table.alumni-table tbody").text).to include(alumnus.name)
      end
    end
  end

  def expect_shared_branding
    aggregate_failures("shared TASK branding") do
      logos = document.css("header.site-header img.site-logo")
      expect(logos.length).to eq(1)
      expect(logos.first["src"]).to eq("/task-logo.png")
      expect(logos.first["alt"]).to eq("TASK Consulting")
      expect(logos.first.parent["href"]).to eq(root_path)
      expect(document.at_css("title").text.scan("TASK").length).to eq(1)
      expect(document.at_css("link[rel='icon'][href='/task-logo.png']")).to be_present
      expect(document.at_css("link[rel='stylesheet'][href='/task-branding.css']")).to be_present
    end
  end
end
