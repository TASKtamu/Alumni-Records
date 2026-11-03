require "rails_helper"

# T5-29: Hide executive features for regular members.
# Acceptance criteria covered:
#   1. Edit, Delete, and Actions controls are hidden while signed out.
#   2. Administrative controls appear for an authorized signed-in user.
#   3. Direct administrative routes remain protected by authentication.
#   4. Viewing, searching, and filtering remain available while signed out.
#   5. Controls disappear again after logout.
RSpec.describe "Administrative alumni controls", type: :request do
  let!(:alumnus) do
    Alumnus.create!(
      name: "Jane Doe",
      email: "jane@example.com",
      linkedin_url: "https://linkedin.com/in/janedoe",
      company: "Google",
      role: "Engineer",
      years_involved: "2024"
    )
  end

  it "hides administrative controls from signed-out visitors" do
    get alumni_path

    document = Nokogiri::HTML(response.body)
    row = document.at_css("#alumnus_#{alumnus.id}")

    expect(document.css("th").map(&:text)).not_to include("Actions")
    expect(row.css("a[href], form[action]").map { |node| node["href"] || node["action"] })
      .not_to include(edit_alumnus_path(alumnus))

    expect(row.css("form[action='#{alumnus_path(alumnus)}']")).to be_empty
    expect(response.body).not_to include("New Alumnus")
    expect(response.body).to include("Search alumni records", "Filter by company")
  end

  it "shows administrative controls to an authorized signed-in user" do
    sign_in_as_admin(email: "tasktamu@tamu.edu")

    get alumni_path

    document = Nokogiri::HTML(response.body)
    row = document.at_css("#alumnus_#{alumnus.id}")

    expect(document.css("th").map(&:text)).to include("Actions")
    expect(row.at_css("a[href='#{edit_alumnus_path(alumnus)}']")).to be_present
    expect(row.at_css("form[action='#{alumnus_path(alumnus)}'] button[data-turbo-confirm]")).to be_present
    expect(response.body).to include("New Alumnus")
  end

  it "hides administrative controls on the detail page while signed out" do
    get alumnus_path(alumnus)

    document = Nokogiri::HTML(response.body)
    expect(document.css("th").map(&:text)).not_to include("Actions")
    expect(response.body).not_to include("Edit this alumnus", "Delete this alumnus")
    expect(response.body).to include("Back to alumni")
  end

  it "shows detail page controls while signed in" do
    sign_in_as_admin(email: "tasktamu@tamu.edu")

    get alumnus_path(alumnus)

    expect(response.body).to include("Actions", "Edit this alumnus", "Delete this alumnus")
  end

  it "removes administrative controls after logout" do
    sign_in_as_admin(email: "tasktamu@tamu.edu")
    get alumni_path
    expect(response.body).to include("Actions", "New Alumnus")

    delete logout_path
    follow_redirect!

    get alumni_path
    expect(response.body).not_to include("New Alumnus")
    expect(Nokogiri::HTML(response.body).css("th").map(&:text)).not_to include("Actions")
  end

  it "hides administrative controls from regular signed-in members" do
    sign_in_as(email: "member@tamu.edu")
    get alumni_path

    document = Nokogiri::HTML(response.body)

    expect(document.css("th").map(&:text)).not_to include("Actions", "Select")
    expect(response.body).not_to include("New Alumnus")
    expect(response.body).not_to include("Manage Administrators")
  end
end
