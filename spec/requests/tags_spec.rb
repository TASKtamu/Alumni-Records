require "rails_helper"

# T5-13: Managing custom tags
# Acceptance criteria covered:
#   1. An authenticated executive can create, rename, and delete tags.
#   2. Invalid or duplicate tags are rejected with an error.
#   3. Visitors who are not signed in can view tags but cannot change them.
RSpec.describe "Tags", type: :request do
  let!(:finance) { Tag.create!(name: "Finance") }

  context "when signed in" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "creates a tag (AC1)" do
      expect {
        post tags_path, params: { tag: { name: "Accounting Analyst" } }
      }.to change(Tag, :count).by(1)

      expect(response).to redirect_to(tags_path(tag_id: Tag.find_by!(name: "Accounting Analyst").id))
    end

    it "rejects a duplicate tag name (AC2)" do
      expect {
        post tags_path, params: { tag: { name: "finance" } }
      }.not_to change(Tag, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("has already been taken")
    end

    it "renames a tag (AC1)" do
      patch tag_path(finance), params: { tag: { name: "Banking" } }

      expect(finance.reload.name).to eq("Banking")
    end

    it "deletes a tag (AC1)" do
      expect { delete tag_path(finance) }.to change(Tag, :count).by(-1)
    end
  end

  context "when not signed in" do
    it "lists tags (AC3)" do
      get tags_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Finance")
    end

    it "does not allow creating or deleting tags (AC3)" do
      expect {
        post tags_path, params: { tag: { name: "Consulting" } }
        delete tag_path(finance)
      }.not_to change(Tag, :count)

      expect(response).to redirect_to(alumni_path)
    end
  end
end

# T5-13: Manage Tags workspace — select a tag, then click alumni to add/remove it
RSpec.describe "Manage Tags page", type: :request do
  let!(:finance) { Tag.create!(name: "Finance") }
  let!(:jane) do
    Alumnus.create!(name: "Jane Doe", email: "jane@example.com",
                    linkedin_url: "https://linkedin.com/in/janedoe", years_involved: "2021")
  end

  context "when signed in" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "lists alumni as add buttons once a tag is selected" do
      get tags_path(tag_id: finance.id)

      button = Nokogiri::HTML(response.body).at_css("tr#alumnus_#{jane.id} form[action='#{tag_taggings_path(finance)}'] button")
      expect(button.text.strip).to eq("Jane Doe")
      expect(button["aria-label"]).to eq("Add Finance to Jane Doe")
    end

    it "adds the selected tag to an alumnus" do
      expect {
        post tag_taggings_path(finance), params: { alumnus_id: jane.id }
      }.to change { jane.reload.tags.to_a }.from([]).to([ finance ])
    end

    it "does not add the same tag twice" do
      jane.tags << finance

      expect {
        post tag_taggings_path(finance), params: { alumnus_id: jane.id }
      }.not_to change(Tagging, :count)
    end

    it "shows a remove button for tagged alumni and removes the tag" do
      jane.tags << finance
      tagging = Tagging.find_by!(alumnus: jane, tag: finance)

      get tags_path(tag_id: finance.id)
      expect(Nokogiri::HTML(response.body).at_css("tr#alumnus_#{jane.id}.tagged")).not_to be_nil

      expect { delete tag_tagging_path(finance, tagging) }.to change(Tagging, :count).by(-1)
      expect(jane.reload.tags).to be_empty
    end
  end

  context "when not signed in" do
    it "shows the directory without add or remove buttons" do
      get tags_path(tag_id: finance.id)

      expect(response.body).to include("Jane Doe")
      expect(Nokogiri::HTML(response.body).at_css("button.member-toggle")).to be_nil
    end

    it "does not allow changing tags on alumni" do
      expect {
        post tag_taggings_path(finance), params: { alumnus_id: jane.id }
      }.not_to change(Tagging, :count)

      expect(response).to redirect_to(alumni_path)
    end
  end
end
