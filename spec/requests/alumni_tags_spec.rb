require "rails_helper"

# T5-13: Tag alumni, then filter by tag
# Acceptance criteria covered:
#   1. An executive can assign tags to an alumnus when creating or editing.
#   2. An alumnus's tags are shown in the alumni table.
#   3. The alumni table can be filtered to a single tag.
RSpec.describe "Alumni tags", type: :request do
  def create_alumnus(name, tags: [])
    Alumnus.create!(
      name: name,
      email: "#{name.parameterize}@example.com",
      linkedin_url: "https://linkedin.com/in/#{name.parameterize}",
      years_involved: "2021"
    ).tap { |alumnus| alumnus.tags << tags }
  end

  let!(:finance) { Tag.create!(name: "Finance") }
  let!(:analyst) { Tag.create!(name: "Accounting Analyst") }
  let!(:zoe) { create_alumnus("Zoe Finch", tags: [ finance ]) }
  let!(:amy) { create_alumnus("Amy Park", tags: [ analyst ]) }
  let!(:bob) { create_alumnus("Bob Lee") }

  def row_names
    Nokogiri::HTML(response.body).css("tbody tr td:first-child").map { |cell| cell.text.strip }
  end

  describe "assigning tags (AC1)" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "saves the chosen tags when updating an alumnus" do
      patch alumnus_path(bob), params: { alumnus: { tag_ids: [ "", finance.id, analyst.id ] } }

      expect(bob.reload.tags).to contain_exactly(finance, analyst)
    end

    it "removes every tag when none are checked" do
      patch alumnus_path(zoe), params: { alumnus: { tag_ids: [ "" ] } }

      expect(zoe.reload.tags).to be_empty
    end

    it "creates and attaches tags typed in the new tags field" do
      expect {
        patch alumnus_path(bob), params: { alumnus: { new_tag_names: [ "Consulting", "Product Design" ] } }
      }.to change(Tag, :count).by(2)

      expect(bob.reload.tags.map(&:name)).to contain_exactly("Consulting", "Product Design")
    end

    it "reuses an existing tag regardless of capitalization" do
      expect {
        patch alumnus_path(bob), params: { alumnus: { new_tag_names: [ "finance" ] } }
      }.not_to change(Tag, :count)

      expect(bob.reload.tags).to contain_exactly(finance)
    end

    it "can create tags while adding a new alumnus" do
      post alumni_path, params: { alumnus: {
        name: "Cy Ng", email: "cy@example.com", linkedin_url: "https://linkedin.com/in/cyng",
        years_involved: "2022", new_tag_names: [ "Operations" ]
      } }

      expect(Alumnus.find_by(name: "Cy Ng").tags.map(&:name)).to eq([ "Operations" ])
    end

    it "shows current tags as removable chips on the edit form" do
      get edit_alumnus_path(zoe)

      chip = Nokogiri::HTML(response.body).at_css(".tag-list .tag-chip")
      expect(chip.text).to include("Finance")
      expect(chip.at_css("button.tag-remove[aria-label='Remove tag Finance']")).not_to be_nil
      expect(chip.at_css("input[name='alumnus[tag_ids][]']")["value"]).to eq(finance.id.to_s)
    end

    it "offers existing tags as suggestions when adding a tag" do
      get edit_alumnus_path(bob)

      expect(response.body).to include("Accounting Analyst")
    end
  end

  it "shows each alumnus's tags in the table (AC2)" do
    get alumni_path

    row = Nokogiri::HTML(response.body).at_css("#alumnus_#{zoe.id}")
    expect(row.at_css(".tag-chip").text).to eq("Finance")
  end

  describe "managing tags from the alumni page" do
    it "links signed-in executives to Manage Tags once, without a create form" do
      sign_in_as_admin(email: "tasktamu@tamu.edu")
      get alumni_path

      document = Nokogiri::HTML(response.body)
      expect(document.css("a[href='#{tags_path}']").size).to eq(1)
      expect(document.at_css("input[name='tag[name]']")).to be_nil
    end

    it "hides the Manage Tags link from visitors who are not signed in" do
      get alumni_path

      expect(Nokogiri::HTML(response.body).at_css("a[href='#{tags_path}']")).to be_nil
    end
  end

  describe "filtering (AC3)" do
    it "shows only alumni carrying the selected tag" do
      get alumni_path, params: { tag_id: finance.id }

      expect(row_names).to eq([ "Zoe Finch" ])
    end

    it "preselects the tag in the filter dropdown" do
      get alumni_path, params: { tag_id: finance.id }

      selected = Nokogiri::HTML(response.body).at_css("select[name='tag_id'] option[selected]")
      expect(selected.text).to eq("Finance")
    end

    it "shows a no-match message when the tag has no alumni" do
      empty = Tag.create!(name: "Consulting")
      get alumni_path, params: { tag_id: empty.id }

      expect(response.body).to include("No alumni records matching the selected filters")
    end

    it "combines with search" do
      get alumni_path, params: { tag_id: finance.id, q: "Amy" }

      expect(row_names).to be_empty
    end
  end
end
