require "rails_helper"

# T5-13: Custom tags for alumni (model level)
RSpec.describe Tag, type: :model do
  describe "validations" do
    it "requires a name" do
      expect(Tag.new(name: "  ")).not_to be_valid
    end

    it "rejects a duplicate name regardless of capitalization" do
      Tag.create!(name: "Finance")
      expect(Tag.new(name: "finance")).not_to be_valid
    end

    it "strips surrounding and repeated whitespace" do
      expect(Tag.create!(name: "  Accounting   Analyst ").name).to eq("Accounting Analyst")
    end
  end

  describe "deleting a tag" do
    it "removes it from alumni without deleting the alumni" do
      tag = Tag.create!(name: "Finance")
      alumnus = Alumnus.create!(
        name: "Jane Doe", email: "jane@example.com",
        linkedin_url: "https://linkedin.com/in/janedoe", years_involved: "2021"
      )
      alumnus.tags << tag

      expect { tag.destroy! }.to change(Tagging, :count).by(-1)
      expect(alumnus.reload.tags).to be_empty
    end
  end
end
