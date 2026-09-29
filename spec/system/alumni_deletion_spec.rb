require "rails_helper"

# T5-11: Delete TASK alumni records
# Acceptance criteria covered:
#   1. A user can select an existing alumni record for deletion.
#   2. The user is asked to confirm before the record is removed.
#   3. A confirmed deletion removes the record from the alumni list.
#   4. Canceling confirmation leaves the record unchanged.
RSpec.describe "Deleting alumni records", type: :system do
  let!(:alumnus) do
    Alumnus.create!(
      name: "Jane Doe",
      email: "jane@example.com",
      linkedin_url: "https://linkedin.com/in/janedoe",
      years_involved: "2021, 2022"
    )
  end

  before do
    driven_by(:selenium, using: :headless_chrome)
  end

  it "deletes a selected record after the user confirms" do
    visit alumni_path

    expect(page).to have_css("tr#alumnus_#{alumnus.id}")

    accept_confirm("Delete Jane Doe? This action cannot be undone.") do
      within("tr#alumnus_#{alumnus.id}") do
        find("button[type='submit']").click
      end
    end

    expect(page).to have_text("Alumnus was successfully destroyed.")
    expect(page).to have_no_css("tr#alumnus_#{alumnus.id}")
    expect(Alumnus.exists?(alumnus.id)).to be(false)
  end

  it "keeps the record when the user cancels confirmation" do
    visit alumni_path

    dismiss_confirm("Delete Jane Doe? This action cannot be undone.") do
      within("tr#alumnus_#{alumnus.id}") do
        find("button[type='submit']").click
      end
    end

    expect(page).to have_css("tr#alumnus_#{alumnus.id}")
    expect(Alumnus.exists?(alumnus.id)).to be(true)
    expect(page).to have_no_text("Alumnus was successfully destroyed.")
  end
end
