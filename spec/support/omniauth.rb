# T5-13: Run OmniAuth in test mode so specs never contact Google.
OmniAuth.config.test_mode = true
OmniAuth.config.logger = Logger.new(File::NULL)

module OmniAuthHelpers
  # Builds the hash Google would hand back for a given account.
  def google_auth_hash(email:, name: "TASK Executive", uid: "123456789")
    OmniAuth::AuthHash.new(
      provider: "google_oauth2",
      uid: uid,
      info: { email: email, name: name }
    )
  end

  def sign_in_as(email:, name: "TASK Executive", uid: "123456789")
    OmniAuth.config.mock_auth[:google_oauth2] = google_auth_hash(email: email, name: name, uid: uid)
    get "/auth/google_oauth2/callback"
    follow_redirect!
  end

  def sign_in_as_admin(email: "tasktamu@tamu.edu", uid: "admin-123")
    AdminEmail.find_or_create_by!(email: email)
    sign_in_as(email: email, uid: uid)
  end
end

RSpec.configure do |config|
  config.include OmniAuthHelpers, type: :request

  config.after do
    OmniAuth.config.mock_auth[:google_oauth2] = nil
  end
end
