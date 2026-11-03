require "rails_helper"

RSpec.describe HiddenField, type: :model do
  it "only accepts built-in fields" do
    expect(HiddenField.new(key: "name")).not_to be_valid
    expect(HiddenField.new(key: "email")).to be_valid
  end

  describe ".show_only" do
    let!(:phone) { FieldDefinition.create!(label: "Phone Number") }
    let!(:major) { FieldDefinition.create!(label: "Major", visibility: "executive_only") }

    it "hides every built-in field that is not listed" do
      HiddenField.show_only(built_in_keys: %w[ company role ], custom_keys: [])

      expect(HiddenField.keys).to contain_exactly("email", "linkedin_url", "tags", "years_involved")
    end

    it "replaces the previous selection" do
      HiddenField.show_only(built_in_keys: [], custom_keys: [])
      HiddenField.show_only(built_in_keys: HiddenField::BUILT_IN_FIELDS.keys, custom_keys: [])

      expect(HiddenField.keys).to be_empty
    end

    it "applies the selection to user-defined fields" do
      HiddenField.show_only(built_in_keys: [], custom_keys: [ major.key ])

      expect(phone.reload).to be_executive_only
      expect(major.reload).not_to be_executive_only
    end

    it "ignores keys that are not fields" do
      expect {
        HiddenField.show_only(built_in_keys: [ "password" ], custom_keys: [ "password" ])
      }.not_to raise_error
    end
  end
end
