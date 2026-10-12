require "rails_helper"

# T5-13: Authenticate TASK executives (model level)
# Acceptance criteria covered:
#   1. A valid tamu.edu Google account is accepted and recorded.
#   2. An account outside tamu.edu is rejected.
RSpec.describe User, type: :model do
  def auth_hash(email:, uid: "123456789", name: "TASK Executive")
    OmniAuth::AuthHash.new(
      provider: "google_oauth2",
      uid: uid,
      info: { email: email, name: name }
    )
  end

  describe ".from_omniauth" do
    it "creates a user for a tamu.edu account (AC1)" do
      user = User.from_omniauth(auth_hash(email: "tasktamu@tamu.edu"))

      expect(user).to be_persisted
      expect(user.email).to eq("tasktamu@tamu.edu")
      expect(user.provider).to eq("google_oauth2")
    end

    it "accepts the address regardless of capitalization (AC1)" do
      user = User.from_omniauth(auth_hash(email: "TaskTAMU@TAMU.edu"))

      expect(user).to be_persisted
      expect(user.email).to eq("tasktamu@tamu.edu")
    end

    it "returns the same user on a second sign-in rather than duplicating (AC1)" do
      first = User.from_omniauth(auth_hash(email: "exec@tamu.edu"))
      second = User.from_omniauth(auth_hash(email: "exec@tamu.edu"))

      expect(second.id).to eq(first.id)
      expect(User.count).to eq(1)
    end

    it "rejects an account outside tamu.edu (rainy day, AC2)" do
      expect(User.from_omniauth(auth_hash(email: "someone@gmail.com"))).to be_nil
      expect(User.count).to eq(0)
    end

    it "rejects an address that only looks like tamu.edu (rainy day, AC2)" do
      expect(User.from_omniauth(auth_hash(email: "attacker@nottamu.edu"))).to be_nil
      expect(User.from_omniauth(auth_hash(email: "attacker@tamu.edu.evil.com"))).to be_nil
      expect(User.count).to eq(0)
    end
  end

  describe "validations" do
    it "refuses to save a non-tamu.edu address directly" do
      user = User.new(email: "someone@gmail.com", provider: "google_oauth2", uid: "1")

      expect(user).not_to be_valid
      expect(user.errors[:email]).to include("must be a tamu.edu address")
    end
  end
end
