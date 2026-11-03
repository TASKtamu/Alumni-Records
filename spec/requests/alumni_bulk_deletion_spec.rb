require "rails_helper"

# T5-27: Select multiple alumni records to delete.
# Acceptance criteria covered:
#   1. Signed-in users can select one or more records with checkboxes.
#   2. The confirmation page warns before deletion.
#   3. Confirming removes every selected record.
#   4. Canceling leaves selected records unchanged.
#   5. Unselected records remain in the directory.
RSpec.describe "Bulk deletion of alumni records", type: :request do
  let!(:jane) { create_alumnus("Jane Doe") }
  let!(:john) { create_alumnus("John Smith") }
  let!(:alex) { create_alumnus("Alex Chen") }

  context "when signed in" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "previews exactly the selected records without deleting them" do
      post confirm_bulk_destroy_alumni_path, params: { alumnus_ids: [ jane.id, alex.id ] }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Jane Doe", "Alex Chen", "2 alumni records")
      expect(response.body).not_to include("John Smith")
      expect(Alumnus.where(id: [ jane.id, alex.id ]).count).to eq(2)
    end

    it "deletes all selected records and preserves unselected records" do
      expect {
        delete bulk_destroy_alumni_path, params: { alumnus_ids: [ jane.id, alex.id ] }
      }.to change(Alumnus, :count).by(-2)

      expect(response).to redirect_to(alumni_path)
      expect(Alumnus.exists?(john.id)).to be(true)
      expect(Alumnus.exists?(jane.id)).to be(false)
      expect(Alumnus.exists?(alex.id)).to be(false)
      follow_redirect!
      expect(response.body).to include("2 alumni records were successfully deleted")
    end

    it "does not delete records when the user cancels the confirmation page" do
      post confirm_bulk_destroy_alumni_path, params: { alumnus_ids: [ jane.id, alex.id ] }
      expect(response.body).to include("Cancel")
      expect(Alumnus.count).to eq(3)

      get alumni_path
      expect(Alumnus.count).to eq(3)
    end

    it "rejects an empty selection without deleting records" do
      expect {
        delete bulk_destroy_alumni_path, params: { alumnus_ids: [] }
      }.not_to change(Alumnus, :count)

      expect(response).to redirect_to(alumni_path)
    end

    it "deletes nothing if any selected record no longer exists" do
      expect {
        delete bulk_destroy_alumni_path,
               params: { alumnus_ids: [ jane.id, Alumnus.maximum(:id).to_i + 100 ] }
      }.not_to change(Alumnus, :count)

      expect(response).to redirect_to(alumni_path)
      expect(Alumnus.exists?(jane.id)).to be(true)
    end

    it "blocks a malformed selection without deleting records" do
      expect {
        delete bulk_destroy_alumni_path, params: { alumnus_ids: [ "not-an-id" ] }
      }.not_to change(Alumnus, :count)

      expect(response).to redirect_to(alumni_path)
    end
  end

  context "when signed out" do
    it "does not allow previewing selected records" do
      post confirm_bulk_destroy_alumni_path, params: { alumnus_ids: [ jane.id ] }

      expect(response).to redirect_to(alumni_path)
      expect(Alumnus.count).to eq(3)
    end

    it "does not allow bulk deletion" do
      expect {
        delete bulk_destroy_alumni_path, params: { alumnus_ids: [ jane.id ] }
      }.not_to change(Alumnus, :count)

      expect(response).to redirect_to(alumni_path)
    end
  end

  def create_alumnus(name)
    Alumnus.create!(
      name: name,
      email: "#{name.parameterize}@example.com",
      linkedin_url: "https://linkedin.com/in/#{name.parameterize}",
      company: "Example Co",
      role: "Member",
      years_involved: "2024"
    )
  end

  it "prevents regular members from bulk deleting alumni" do
    sign_in_as(email: "member@tamu.edu")

    expect {
      delete bulk_destroy_alumni_path,
            params: { alumnus_ids: [ jane.id, alex.id ] }
    }.not_to change(Alumnus, :count)

    expect(response).to redirect_to(alumni_path)
  end
end
