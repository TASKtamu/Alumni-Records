require "rails_helper"

# T5-26: User-defined fields on the alumni record (model level)
RSpec.describe FieldDefinition, type: :model do
  def create_alumnus(name: "Jane Doe", custom_data: {})
    Alumnus.create!(
      name: name,
      email: "#{name.parameterize}@example.com",
      linkedin_url: "https://linkedin.com/in/#{name.parameterize}",
      years_involved: "2021",
      custom_data: custom_data
    )
  end

  describe "deriving the key" do
    it "turns the label into a storage key" do
      expect(FieldDefinition.create!(label: "Phone Number").key).to eq("phone_number")
    end

    it "strips surrounding and repeated whitespace from the label" do
      expect(FieldDefinition.create!(label: "  Graduation   Year ").label).to eq("Graduation Year")
    end

    it "keeps the key when the label is renamed, so stored values stay reachable" do
      field = FieldDefinition.create!(label: "Phone Number")

      field.update!(label: "Mobile Number")

      expect(field.reload.key).to eq("phone_number")
    end
  end

  describe "validations" do
    it "requires a label" do
      expect(FieldDefinition.new(label: "  ")).not_to be_valid
    end

    it "rejects a duplicate label regardless of capitalization" do
      FieldDefinition.create!(label: "Phone Number")

      expect(FieldDefinition.new(label: "phone number")).not_to be_valid
    end

    it "rejects a field whose key would collide with a built-in column" do
      field = FieldDefinition.new(label: "Email")

      expect(field).not_to be_valid
      expect(field.errors[:label].join).to match(/built-in/)
    end

    it "rejects an unknown field type" do
      expect(FieldDefinition.new(label: "Headshot", field_type: "image")).not_to be_valid
    end
  end

  describe "visibility" do
    let!(:phone) { FieldDefinition.create!(label: "Phone Number") }
    let!(:notes) { FieldDefinition.create!(label: "Private Notes", visibility: "executive_only") }

    it "shows members only the fields marked visible to them" do
      expect(FieldDefinition.visible_to(false)).to contain_exactly(phone)
    end

    it "shows a signed-in executive every field" do
      expect(FieldDefinition.visible_to(true)).to contain_exactly(phone, notes)
    end
  end

  describe "deleting a field" do
    it "removes its values from every alumnus but keeps the alumni" do
      field = FieldDefinition.create!(label: "Phone Number")
      alumnus = create_alumnus(custom_data: { "phone_number" => "979-555-0134" })

      expect { field.destroy! }.not_to change(Alumnus, :count)
      expect(alumnus.reload.custom_data).to eq({})
    end

    it "leaves values belonging to other fields alone" do
      phone = FieldDefinition.create!(label: "Phone Number")
      FieldDefinition.create!(label: "Graduation Year")
      alumnus = create_alumnus(
        custom_data: { "phone_number" => "979-555-0134", "graduation_year" => "2021" }
      )

      phone.destroy!

      expect(alumnus.reload.custom_data).to eq({ "graduation_year" => "2021" })
    end
  end

  describe "Alumnus#assign_custom_data" do
    let!(:phone) { FieldDefinition.create!(label: "Phone Number") }
    let!(:major) { FieldDefinition.create!(label: "Major") }

    it "stores a value under the field's key" do
      alumnus = create_alumnus

      alumnus.assign_custom_data("phone_number" => "979-555-0134")
      alumnus.save!

      expect(alumnus.reload.custom_value("phone_number")).to eq("979-555-0134")
    end

    # The collision an import would otherwise cause: a spreadsheet that has a
    # Major column but no Phone Number column must not blank out the phone.
    it "leaves fields it was not given alone" do
      alumnus = create_alumnus(custom_data: { "phone_number" => "979-555-0134" })

      alumnus.assign_custom_data("major" => "Accounting")
      alumnus.save!

      expect(alumnus.reload.custom_data).to eq(
        { "phone_number" => "979-555-0134", "major" => "Accounting" }
      )
    end

    it "ignores keys with no matching field" do
      alumnus = create_alumnus

      alumnus.assign_custom_data("phone_number" => "979-555-0134", "salary" => "90000")
      alumnus.save!

      expect(alumnus.reload.custom_data).to eq({ "phone_number" => "979-555-0134" })
    end

    it "clears a field when the value submitted is blank" do
      alumnus = create_alumnus(custom_data: { "phone_number" => "979-555-0134" })

      alumnus.assign_custom_data("phone_number" => "  ")
      alumnus.save!

      expect(alumnus.reload.custom_data).to eq({})
    end
  end
end
