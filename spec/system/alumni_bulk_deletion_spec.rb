require "rails_helper"

# Exercise actual browser submissions with Turbo loaded, including checkboxes
# associated with a form outside the table.
RSpec.describe "Reviewing alumni deletion in a browser", type: :system do
  include OmniAuthHelpers

  before do
    driven_by :selenium, using: :headless_chrome do |options|
      options.add_argument("--no-sandbox")
      options.add_argument("--disable-dev-shm-usage")
    end
    OmniAuth.config.mock_auth[:google_oauth2] = google_auth_hash(email: "tasktamu@tamu.edu")
    visit "/auth/google_oauth2/callback"
    expect(page).to have_content("Signed in as tasktamu@tamu.edu")
  end

  let!(:jane) { Alumnus.create!(name: "Browser Jane", email: "browser-jane@example.com") }
  let!(:alex) { Alumnus.create!(name: "Browser Alex", email: "browser-alex@example.com") }
  let!(:unselected) { Alumnus.create!(name: "Browser Unselected") }

  [ "/", "/alumni", "/alumni?q=Browser" ].each do |directory|
    it "reviews, cancels, and deletes only selected records from #{directory}" do
      visit directory
      expect(page).to have_selector("input[value='Review deletion']")
      expect(page.evaluate_script("typeof window.Turbo")).to eq("object")
      check "select_alumnus_#{jane.id}"
      check "select_alumnus_#{alex.id}"
      click_button "Review deletion"

      expect(page).to have_selector("h1", text: "Confirm deletion")
      expect(page).to have_content("2 alumni records")
      expect(page).not_to have_content("Browser Unselected")
      expect(Alumnus.exists?(jane.id)).to be(true)
      expect(Alumnus.exists?(alex.id)).to be(true)

      click_link "Cancel"
      expect(page).to have_selector("h1", text: "Alumni Records")
      expect(Alumnus.exists?(jane.id)).to be(true)
      expect(Alumnus.exists?(alex.id)).to be(true)

      check "select_alumnus_#{jane.id}"
      check "select_alumnus_#{alex.id}"
      click_button "Review deletion"
      expect(page).to have_selector("h1", text: "Confirm deletion")
      click_button "Delete selected records"

      expect(page).to have_content("2 alumni records were successfully deleted")
      expect(page).to have_content("Browser Unselected")
      expect(Alumnus.exists?(jane.id)).to be(false)
      expect(Alumnus.exists?(alex.id)).to be(false)
      expect(Alumnus.exists?(unselected.id)).to be(true)
    end
  end

  it "shows a useful message when nothing is selected" do
    visit alumni_path
    click_button "Review deletion"

    expect(page).to have_content("Select at least one alumni record to delete.")
    expect(Alumnus.count).to eq(3)
  end
end
