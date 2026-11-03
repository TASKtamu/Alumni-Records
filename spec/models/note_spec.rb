require "rails_helper"

RSpec.describe Note, type: :model do
  let(:alumnus) do
    Alumnus.create!(name: "Zoe Finch", email: "zoe@example.com",
                    linkedin_url: "https://linkedin.com/in/zoe", years_involved: "2021")
  end

  it "requires a body" do
    note = alumnus.notes.new(body: "   ")

    expect(note).not_to be_valid
    expect(note.errors[:body]).to include("can't be blank")
  end

  it "requires an alumnus" do
    expect(Note.new(body: "Met at career fair")).not_to be_valid
  end

  it "lists an alumnus's notes newest first" do
    older = alumnus.notes.create!(body: "Older", created_at: 2.days.ago)
    newer = alumnus.notes.create!(body: "Newer", created_at: 1.day.ago)

    expect(alumnus.notes.reload).to eq([ newer, older ])
  end

  it "is removed along with its alumnus" do
    alumnus.notes.create!(body: "Met at career fair")

    expect { alumnus.destroy! }.to change(Note, :count).by(-1)
  end
end
