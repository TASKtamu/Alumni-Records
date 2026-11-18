require "rails_helper"

# T5-13: Authenticate TASK executives (request level)
# Acceptance criteria covered:
#   1. Valid credentials authenticate the executive and grant access to
#      restricted administrative features.
#   2. Invalid credentials are denied with a displayed error message.
#   3. A user who has not authenticated cannot access restricted features.
#   4. Add, update, and delete alumni functionality is only available to
#      authenticated TASK executives.
#   6. After logging out, the user can no longer access restricted features
#      without authenticating again.
RSpec.describe "Authentication", type: :request do
  let!(:alumnus) do
    Alumnus.create!(
      name: "Jane Doe",
      email: "jane@example.com",
      linkedin_url: "https://linkedin.com/in/janedoe",
      company: "Google",
      role: "Software Engineer",
      years_involved: "2021, 2022"
    )
  end

  context "signing in with an authorized administer account (sunny day, AC1)" do
    it "authenticates the executive and confirms who is signed in" do
      sign_in_as(email: "tasktamu@tamu.edu")

      expect(response.body).to include("Signed in as tasktamu@tamu.edu")
      expect(User.find_by(email: "tasktamu@tamu.edu")).to be_present
    end

    it "grants access to the restricted new-alumnus page (AC1, AC4)" do
      sign_in_as_admin(email: "tasktamu@tamu.edu")

      get new_alumnus_path
      expect(response).to have_http_status(:ok)
    end
  end

  context "signing in with a regular tamu.edu account" do
    before { sign_in_as(email: "member@tamu.edu") }

    it "allows regular members to sign in and view alumni records" do
      expect(response.body).to include("Signed in as member@tamu.edu")

      get alumni_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Jane Doe")
    end

    it "prevents regular members from accessing administrative features" do
      get new_alumnus_path

      expect(response).to redirect_to(alumni_path)
      follow_redirect!

      expect(response.body).to include(
        "You do not have permission to manage alumni records"
      )
    end
  end

  context "signing in with an account outside tamu.edu (rainy day, AC2)" do
    it "denies access and displays an error message" do
      sign_in_as(email: "someone@gmail.com")

      expect(response.body).to include("Sign-in failed")
      expect(User.count).to eq(0)
    end

    it "leaves the restricted pages closed" do
      sign_in_as(email: "someone@gmail.com")

      get new_alumnus_path
      expect(response).to redirect_to(alumni_path)
    end
  end

  context "when the user has not authenticated (AC3, AC4)" do
    it "blocks the new and edit pages" do
      get new_alumnus_path
      expect(response).to redirect_to(alumni_path)

      get edit_alumnus_path(alumnus)
      expect(response).to redirect_to(alumni_path)
    end

    it "blocks creating an alumnus" do
      expect {
        post alumni_path, params: { alumnus: {
          name: "New Person", email: "new@example.com",
          linkedin_url: "https://linkedin.com/in/new", years_involved: "2024"
        } }
      }.not_to change(Alumnus, :count)

      expect(response).to redirect_to(alumni_path)
    end

    it "blocks updating an alumnus" do
      patch alumnus_path(alumnus), params: { alumnus: { company: "Microsoft" } }

      expect(alumnus.reload.company).to eq("Google")
      expect(response).to redirect_to(alumni_path)
    end

    it "blocks deleting an alumnus" do
      expect { delete alumnus_path(alumnus) }.not_to change(Alumnus, :count)
      expect(response).to redirect_to(alumni_path)
    end

    it "explains why access was refused" do
      get new_alumnus_path
      follow_redirect!

      expect(response.body).to include("You must sign in to manage alumni records")
    end

    it "still allows viewing and searching the directory" do
      get alumni_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Jane Doe")

      get alumni_path, params: { q: "Jane" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Jane Doe")
    end
  end

  context "after logging out (AC6)" do
    it "can no longer reach restricted features without signing in again" do
      sign_in_as_admin(email: "tasktamu@tamu.edu")
      get new_alumnus_path
      expect(response).to have_http_status(:ok)

      delete logout_path
      follow_redirect!
      expect(response.body).to include("Signed out")

      get new_alumnus_path
      expect(response).to redirect_to(alumni_path)
    end
  end

  describe "the sign-in control" do
    it "offers an Admin Login button when signed out" do
      get alumni_path
      expect(response.body).to include("Admin Login")
    end

    it "offers a log out button once signed in" do
      sign_in_as(email: "tasktamu@tamu.edu")
      expect(response.body).to include("Log out")
    end
  end
end
