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
