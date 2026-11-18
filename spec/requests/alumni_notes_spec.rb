require "rails_helper"

# T5-25: Collapsible note sidebar
# Acceptance criteria covered:
#   1. Selecting an alumni record opens an expandable panel.
#   2. A user can add, edit, and save notes for the selected alumnus.
#   3. Saved notes are displayed when the alumni record is opened again.
#   4. The panel can be collapsed to return to the main directory view.
#   5. Notes are stored with the correct alumni record.
RSpec.describe "Alumni notes", type: :request do
  def create_alumnus(name)
    Alumnus.create!(
      name: name,
      email: "#{name.parameterize}@example.com",
      linkedin_url: "https://linkedin.com/in/#{name.parameterize}",
      years_involved: "2021"
    )
  end

  def page
    Nokogiri::HTML(response.body)
  end

  let!(:zoe) { create_alumnus("Zoe Finch") }
  let!(:amy) { create_alumnus("Amy Park") }

  describe "opening the panel (AC1)" do
    it "links each name to its record in the sidebar frame" do
      get alumni_path

      link = page.at_css("#alumnus_#{zoe.id} a[href='#{alumnus_path(zoe)}']")
      expect(link["data-turbo-frame"]).to eq("alumnus_sidebar")
      expect(page.at_css("turbo-frame#alumnus_sidebar")).not_to be_nil
    end

    it "gives signed-in executives a Details link in the Actions column" do
      sign_in_as_admin(email: "tasktamu@tamu.edu")
      get alumni_path

      link = page.at_css("#alumnus_#{zoe.id} .alumni-actions a[data-turbo-frame='alumnus_sidebar']")
      expect(link.text).to eq("Details")
      expect(link["href"]).to eq(alumnus_path(zoe))
    end

    it "hides the Details link from visitors who are not signed in" do
      get alumni_path

      expect(page.at_css("#alumnus_#{zoe.id} .alumni-actions a[data-turbo-frame]")).to be_nil
    end

    it "returns the record's details inside the matching frame" do
      get alumnus_path(zoe)

      panel = page.at_css("turbo-frame#alumnus_sidebar aside")
      expect(panel.at_css("h2").text).to eq("Zoe Finch")
      expect(panel.at_css(".alumnus-details").text).to include("zoe-finch@example.com")
    end

    it "shows executive-only fields to executives alone" do
      field = FieldDefinition.create!(label: "Phone Number", visibility: "executive_only")
      zoe.assign_custom_data(field.key => "979-555-0100")
      zoe.save!

      get alumnus_path(zoe)
      expect(page.at_css(".alumnus-details").text).not_to include("979-555-0100")

      sign_in_as_admin(email: "tasktamu@tamu.edu")
      get alumnus_path(zoe)
      expect(page.at_css(".alumnus-details").text).to include("979-555-0100")
    end
  end

  describe "adding and editing notes (AC2, AC5)" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "saves a new note on the selected alumnus only" do
      post alumnus_notes_path(zoe), params: { note: { body: "Open to mentoring" } }

      expect(response).to redirect_to(alumnus_path(zoe))
      expect(zoe.notes.pluck(:body)).to eq([ "Open to mentoring" ])
      expect(amy.notes).to be_empty
    end

    it "keeps a blank note out and shows why inside the frame" do
      expect {
        post alumnus_notes_path(zoe), params: { note: { body: "  " } }
      }.not_to change(Note, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("turbo-frame#alumnus_sidebar .validation-errors").text).to include("Body can't be blank")
    end

    it "opens an existing note for editing inside the frame" do
      note = zoe.notes.create!(body: "Open to mentoring")

      get edit_alumnus_note_path(zoe, note)

      expect(page.at_css("turbo-frame#alumnus_sidebar textarea").text.strip).to eq("Open to mentoring")
    end

    it "saves an edited note" do
      note = zoe.notes.create!(body: "Open to mentoring")

      patch alumnus_note_path(zoe, note), params: { note: { body: "Mentoring two members" } }

      expect(response).to redirect_to(alumnus_path(zoe))
      expect(note.reload.body).to eq("Mentoring two members")
    end

    it "keeps the saved text when an edit is blank" do
      note = zoe.notes.create!(body: "Open to mentoring")

      patch alumnus_note_path(zoe, note), params: { note: { body: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(note.reload.body).to eq("Open to mentoring")
    end

    it "does not reach a note through a different alumnus" do
      note = zoe.notes.create!(body: "Open to mentoring")

      patch alumnus_note_path(amy, note), params: { note: { body: "Changed" } }

      expect(response).to have_http_status(:not_found)
      expect(note.reload.body).to eq("Open to mentoring")
    end
  end

  describe "deleting notes" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    let!(:note) { zoe.notes.create!(body: "Open to mentoring") }

    it "offers a confirmed Delete button on each note" do
      get alumnus_path(zoe)

      button = page.at_css(".note form[action='#{alumnus_note_path(zoe, note)}'] button.note-delete")
      expect(button["data-turbo-confirm"]).to be_present
    end

    it "deletes the note and returns to the record inside the frame" do
      expect {
        delete alumnus_note_path(zoe, note)
      }.to change(Note, :count).by(-1)

      expect(response).to redirect_to(alumnus_path(zoe))
    end

    it "does not delete a note through a different alumnus" do
      expect {
        delete alumnus_note_path(amy, note)
      }.not_to change(Note, :count)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "reopening a record (AC3, AC5)" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "shows the saved notes for that record and no other" do
      zoe.notes.create!(body: "Zoe's note")
      amy.notes.create!(body: "Amy's note")

      get alumnus_path(zoe)

      expect(page.css(".note-body").map(&:text)).to eq([ "Zoe's note" ])
    end

    it "escapes note text" do
      zoe.notes.create!(body: "<script>alert(1)</script>")

      get alumnus_path(zoe)

      expect(page.at_css(".note-body script")).to be_nil
    end
  end

  it "gives the panel a collapse control (AC4)" do
    get alumnus_path(zoe)

    expect(page.at_css("aside[data-controller='sidebar'] button[data-action='sidebar#close']")).not_to be_nil
  end

  describe "visitors who are not signed in" do
    let!(:note) { zoe.notes.create!(body: "Private to executives") }

    it "cannot see notes in the panel or the JSON record" do
      get alumnus_path(zoe)
      expect(response.body).not_to include("Private to executives")
      expect(page.at_css(".note-form")).to be_nil

      get alumnus_path(zoe, format: :json)
      expect(response.body).not_to include("Private to executives")
    end

    it "cannot add a note" do
      expect {
        post alumnus_notes_path(zoe), params: { note: { body: "Nope" } }
      }.not_to change(Note, :count)

      expect(response).to redirect_to(alumni_path)
    end

    it "cannot open a note for editing" do
      get edit_alumnus_note_path(zoe, note)

      expect(response).to redirect_to(alumni_path)
    end

    it "cannot edit a note" do
      patch alumnus_note_path(zoe, note), params: { note: { body: "Changed" } }

      expect(response).to redirect_to(alumni_path)
      expect(note.reload.body).to eq("Private to executives")
    end

    it "cannot delete a note" do
      expect {
        delete alumnus_note_path(zoe, note)
      }.not_to change(Note, :count)

      expect(response).to redirect_to(alumni_path)
    end
  end
end
