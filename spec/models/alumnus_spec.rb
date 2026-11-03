require "rails_helper"

# T5-5: Search a Specific Alumni (model level)
# Acceptance criteria covered:
#   1. A search for an alumnus who exists returns the matching record.
#   2. A search for an alumnus who does not exist returns no records.
#   3. Search results accurately match the information stored in the database.
RSpec.describe Alumnus, type: :model do
  describe "name-only policy" do
    it "creates and updates an alumnus with only a display name" do
      record = Alumnus.create!(name: "Casey Practice")
      record.update!(name: "Casey Updated")
      expect(record.reload.name).to eq("Casey Updated")
      expect(record.email).to be_nil
    end

    [ nil, "", " \t\n " ].each do |name|
      it "rejects #{name.inspect} as a name" do
        record = Alumnus.new(name: name)
        expect(record).not_to be_valid
        expect(record.errors[:name]).to include("can't be blank")
      end
    end
  end

  let!(:jane) do
    Alumnus.create!(
      name: "Jane Doe",
      email: "jane@example.com",
      linkedin_url: "https://linkedin.com/in/janedoe",
      company: "Google",
      role: "Software Engineer",
      years_involved: "2021, 2022"
    )
  end

  let!(:john) do
    Alumnus.create!(
      name: "John Smith",
      email: "john@example.com",
      linkedin_url: "https://linkedin.com/in/johnsmith",
      company: "Microsoft",
      role: "Product Manager",
      years_involved: "2020"
    )
  end

  describe ".search" do
    it "returns only the alumni whose name matches the query (AC1)" do
      expect(Alumnus.search("Jane")).to contain_exactly(jane)
    end

    it "ignores capitalization so members do not have to match exactly (AC1)" do
      expect(Alumnus.search("jane doe")).to contain_exactly(jane)
    end

    it "also matches on email, company, and role (AC1, AC3)" do
      expect(Alumnus.search("john@example.com")).to contain_exactly(john)
      expect(Alumnus.search("Google")).to contain_exactly(jane)
      expect(Alumnus.search("Product Manager")).to contain_exactly(john)
    end

    it "returns records whose stored values match the search results (AC3)" do
      result = Alumnus.search("Jane").first
      expect(result.attributes).to eq(jane.reload.attributes)
    end

    it "returns every alumnus when the query is blank (clearing the search)" do
      expect(Alumnus.search("")).to contain_exactly(jane, john)
      expect(Alumnus.search(nil)).to contain_exactly(jane, john)
    end

    it "returns no records when nobody matches (rainy day, AC2)" do
      expect(Alumnus.search("Nobody Here")).to be_empty
    end
  end
end
