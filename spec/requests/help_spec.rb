require "rails_helper"

RSpec.describe "Help pages", type: :request do
  describe "GET /help/executive" do
    it "allows users to access executive help without signing in" do
      get executive_help_path

      expect(response).to have_http_status(:ok)
    end

    it "displays all required executive documentation sections" do
      get executive_help_path

      expect(response.body).to include("Managing Alumni Records")
      expect(response.body).to include("Deploying Updates")
      expect(response.body).to include("Backup and Recovery")
      expect(response.body).to include("Support and Contact Information")
    end

    it "includes navigation to both help pages" do
      get executive_help_path

      expect(response.body).to include("Member Help")
      expect(response.body).to include("Executive Help")
    end
  end

  describe "GET /help/member" do
    it "allows users to access the member help page" do
      get member_help_path

      expect(response).to have_http_status(:ok)
    end

    it "documents the member directory workflows and teach-back process" do
      get member_help_path

      expect(response.body).to include("Viewing Alumni Records")
      expect(response.body).to include("Searching and Filtering")
      expect(response.body).to include("Sorting Alumni Records")
      expect(response.body).to include("Training Walkthrough and Teach-Back")
      expect(response.body).to include("without developer assistance")
    end

    it "links members to the alumni directory and executive guidance" do
      get member_help_path
      document = Nokogiri::HTML(response.body)

      expect(document.at_css("#member-help a[href='#{alumni_path}']")).to be_present
      expect(document.at_css("#member-help a[href='#{executive_help_path}']")).to be_present
    end
  end
end

# T5-18: TASK Executive Training Documentation.
RSpec.describe "Executive training page", type: :request do
  it "allows users to access executive training without signing in" do
    get executive_training_help_path

    expect(response).to have_http_status(:ok)
  end

  it "provides safe practice, error recovery, maintenance, and teach-back guidance" do
    get executive_training_help_path

    expect(response.body).to include("fictional records only", "missing-field error")
    expect(response.body).to include("Backup and Recovery", "teach another executive")
  end

  it "includes navigation to training, Executive Help, and Alumni Records" do
    get executive_training_help_path
    document = Nokogiri::HTML(response.body)

    expect(document.at_css(".help-menu a[href='#{executive_training_help_path}']")).to be_present
    expect(document.at_css("#executive-training a[href='#{executive_help_path}']")).to be_present
    expect(document.at_css("#executive-training a[href='#{alumni_path}']")).to be_present
  end
end

# T5-17: TASK Member Training Documentation.
RSpec.describe "Member training page", type: :request do
  it "allows members to access member training without signing in" do
    get member_training_help_path

    expect(response).to have_http_status(:ok)
  end

  it "provides practice, empty-result recovery, and teach-back guidance" do
    get member_training_help_path

    expect(response.body).to include("No account or sign-in is needed", "Clear filters", "Filter by tag")
    expect(response.body).to include("Recovering from Empty Results", "teach another member")
  end

  it "keeps record management out of member training" do
    get member_training_help_path

    article = Nokogiri::HTML(response.body).at_css("#member-training").text
    expect(article).to include("Members cannot change records")
    expect(article).not_to include("Admin Login")
  end

  it "includes navigation to training, Member Help, and Alumni Records" do
    get member_training_help_path
    document = Nokogiri::HTML(response.body)

    expect(document.at_css(".help-menu a[href='#{member_training_help_path}']")).to be_present
    expect(document.at_css("#member-training a[href='#{member_help_path}']")).to be_present
    expect(document.at_css("#member-training a[href='#{alumni_path}']")).to be_present
  end
end
