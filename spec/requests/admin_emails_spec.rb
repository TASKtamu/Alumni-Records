
require "rails_helper"

RSpec.describe "Administrator permissions", type: :request do
  let(:admin_email) { "admin@tamu.edu" }
  let(:member_email) { "member@tamu.edu" }

  before do
    AdminEmail.create!(email: admin_email)
  end

  def sign_in_as_admin
    sign_in_as(email: admin_email, uid: "admin-123")
  end

  def sign_in_as_member
    sign_in_as(email: member_email, uid: "member-456")
  end

  # A15 - Acceptance Criterion 0.1
  it "allows an administrator to grant privileges to another TAMU email" do
    sign_in_as_admin

    expect {
      post admin_emails_path, params: {
        admin_email: { email: member_email }
      }
    }.to change(AdminEmail, :count).by(1)

    expect(AdminEmail.exists?(email: member_email)).to be true
  end

  # A15 - Acceptance Criterion 0.2
  it "allows a newly authorized user to manage alumni records" do
    AdminEmail.create!(email: member_email)
    sign_in_as_member

    get new_alumnus_path

    expect(response).to have_http_status(:ok)
  end

  # A15 - Acceptance Criterion 0.3
  it "allows an administrator to remove another administrator" do
    member = AdminEmail.create!(email: member_email)
    sign_in_as_admin

    expect {
      delete admin_email_path(member)
    }.to change(AdminEmail, :count).by(-1)

    expect(AdminEmail.exists?(email: member_email)).to be false
  end

  # A15 - Acceptance Criterion 0.4
  it "prevents a non-administrator from accessing alumni management" do
    sign_in_as_member

    get new_alumnus_path

    expect(response).to redirect_to(alumni_path)
  end

  it "prevents a non-administrator from deleting an alumni record" do
    alumnus = Alumnus.create!(name: "Test Alumni")
    sign_in_as_member

    expect {
      delete alumnus_path(alumnus)
    }.not_to change(Alumnus, :count)

    expect(response).to redirect_to(alumni_path)
  end

  # A15 - Acceptance Criterion 0.5
  it "prevents non-administrators from viewing the administrator list" do
    sign_in_as_member

    get admin_emails_path

    expect(response).to redirect_to(alumni_path)
  end

  it "prevents non-administrators from granting privileges" do
    sign_in_as_member

    expect {
      post admin_emails_path, params: {
        admin_email: { email: "another@tamu.edu" }
      }
    }.not_to change(AdminEmail, :count)
  end

  it "prevents non-administrators from removing privileges" do
    sign_in_as_member
    admin = AdminEmail.find_by!(email: admin_email)

    expect {
      delete admin_email_path(admin)
    }.not_to change(AdminEmail, :count)
  end

  # Additional validation and security tests
  it "rejects email addresses outside the TAMU domain" do
    sign_in_as_admin

    expect {
      post admin_emails_path, params: {
        admin_email: { email: "someone@gmail.com" }
      }
    }.not_to change(AdminEmail, :count)

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "rejects duplicate administrator email addresses" do
    sign_in_as_admin

    expect {
      post admin_emails_path, params: {
        admin_email: { email: admin_email }
      }
    }.not_to change(AdminEmail, :count)

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "prevents an administrator from removing their own privileges" do
    sign_in_as_admin
    admin = AdminEmail.find_by!(email: admin_email)

    expect {
      delete admin_email_path(admin)
    }.not_to change(AdminEmail, :count)
  end

  it "revokes access immediately when administrator privileges are removed" do
    AdminEmail.create!(email: member_email)
    sign_in_as_member

    get new_alumnus_path
    expect(response).to have_http_status(:ok)

    AdminEmail.find_by!(email: member_email).destroy!

    get new_alumnus_path
    expect(response).to redirect_to(alumni_path)
  end

  it "prevents removal of the last administrator" do
    sign_in_as_admin
    admin = AdminEmail.find_by!(email: admin_email)

    expect(AdminEmail.count).to eq(1)

    expect {
        delete admin_email_path(admin)
    }.not_to change(AdminEmail, :count)

    expect(AdminEmail.exists?(email: admin_email)).to be true
    expect(response).to redirect_to(admin_emails_path)
    end
end
