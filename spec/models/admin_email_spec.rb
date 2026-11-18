require 'rails_helper'

RSpec.describe AdminEmail, type: :model do
  describe "validations" do
    it "requires an email address" do
      admin = AdminEmail.new(email: "")

      expect(admin).not_to be_valid
    end

    it "only accepts TAMU email addresses" do
      admin = AdminEmail.new(email: "someone@gmail.com")

      expect(admin).not_to be_valid
      expect(admin.errors[:email]).to include("must be a tamu.edu address")
    end

    it "rejects duplicate administrator emails" do
      AdminEmail.create!(email: "admin@tamu.edu")

      duplicate = AdminEmail.new(email: "admin@tamu.edu")

      expect(duplicate).not_to be_valid
    end

    it "normalizes email addresses to lowercase" do
      admin = AdminEmail.create!(email: "Admin@TAMU.edu")

      expect(admin.email).to eq("admin@tamu.edu")
    end

    it "removes extra spaces around email addresses" do
      admin = AdminEmail.create!(email: "  admin@tamu.edu  ")

      expect(admin.email).to eq("admin@tamu.edu")
    end
  end
end
