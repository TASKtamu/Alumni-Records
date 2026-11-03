require "rails_helper"

RSpec.describe HiddenField, type: :model do
  it "only accepts built-in fields and known audiences" do
    expect(HiddenField.new(key: "name")).not_to be_valid
    expect(HiddenField.new(key: "email", audience: "everyone")).not_to be_valid
    expect(HiddenField.new(key: "email", audience: "executive")).to be_valid
  end

  describe ".show_only" do
    let!(:phone) { FieldDefinition.create!(label: "Phone Number") }
    let!(:major) { FieldDefinition.create!(label: "Major", visibility: "executive_only") }

    it "hides every built-in field that is not listed, for that audience only" do
      HiddenField.show_only(audience: "member", built_in_keys: %w[ company role ], custom_keys: [])

      expect(HiddenField.keys_for("member")).to contain_exactly("email", "linkedin_url", "tags", "years_involved")
      expect(HiddenField.keys_for("executive")).to be_empty
    end

    it "replaces the audience's previous selection" do
      HiddenField.show_only(audience: "member", built_in_keys: [], custom_keys: [])
      HiddenField.show_only(audience: "member", built_in_keys: HiddenField::BUILT_IN_FIELDS.keys, custom_keys: [])

      expect(HiddenField.keys_for("member")).to be_empty
    end

    it "sets members' access to user-defined fields" do
      HiddenField.show_only(audience: "member", built_in_keys: [], custom_keys: [ major.key ])

      expect(phone.reload).to be_executive_only
      expect(major.reload).not_to be_executive_only
    end

    it "sets executives' columns for user-defined fields without changing members' access" do
      HiddenField.show_only(audience: "executive", built_in_keys: [], custom_keys: [ phone.key ])

      expect(phone.reload).to have_attributes(shown_to_executives: true, executive_only?: false)
      expect(major.reload).to have_attributes(shown_to_executives: false, executive_only?: true)
    end

    it "ignores keys that are not fields" do
      expect {
        HiddenField.show_only(audience: "member", built_in_keys: [ "password" ], custom_keys: [ "password" ])
      }.not_to raise_error
    end
  end

  describe ".apply" do
    it "leaves an audience that was not submitted alone" do
      HiddenField.create!(key: "email", audience: "executive")

      HiddenField.apply("member" => { built_in: [], custom: [] })

      expect(HiddenField.keys_for("executive")).to eq([ "email" ])
      expect(HiddenField.keys_for("member").size).to eq(6)
    end
  end
end
