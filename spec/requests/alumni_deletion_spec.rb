require "rails_helper"

# T5-11: Delete TASK alumni records
# Acceptance criteria covered:
#   1. An authenticated executive can select an existing record for deletion.
#   2. The delete control warns the executive before submitting the request.
#   3. A submitted deletion removes the record from the alumni directory.
#   4. Canceling the browser confirmation submits no request and leaves the
#      record unchanged; the confirmation hook is verified here without a
#      browser dependency.
RSpec.describe "Deleting alumni records", type: :request do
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

  before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

  it "renders a named delete control with a confirmation warning" do
    get alumni_path

    document = Nokogiri::HTML(response.body)
    row = document.at_css("tr#alumnus_#{alumnus.id}")
    form = row.at_css("form[action='#{alumnus_path(alumnus)}']")
    button = form&.at_css("button[data-turbo-confirm]")

    expect(form).not_to be_nil
    expect(form.at_css("input[name='_method'][value='delete']")).not_to be_nil
    expect(button&.text&.strip).to eq("Delete")
    expect(button&.[]("aria-label")).to eq("Delete Jane Doe")
    expect(button&.[]("data-turbo-confirm")).to eq(
      "Delete Jane Doe? This action cannot be undone."
    )
  end

  it "deletes the selected record and returns to the alumni directory" do
    expect {
      delete alumnus_path(alumnus)
    }.to change(Alumnus, :count).by(-1)

    expect(response).to redirect_to(alumni_path)

    follow_redirect!
    expect(response.body).to include("Alumnus was successfully deleted.")
    expect(response.body).not_to include("Jane Doe")
  end
end
