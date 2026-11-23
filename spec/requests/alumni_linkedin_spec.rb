require "rails_helper"

# T5-23 / U10: Alumni LinkedIn links.
RSpec.describe "Alumni LinkedIn links", type: :request do
  let!(:alumnus) do
    Alumnus.create!(
      name: "Jane Doe", email: "jane@example.com",
      linkedin_url: "https://www.linkedin.com/in/janedoe",
      company: "Google", role: "Software Engineer", years_involved: "2021, 2022"
    )
  end

  let!(:other_alumnus) do
    Alumnus.create!(
      name: "John Smith", email: "john@example.com",
      linkedin_url: "https://linkedin.com/in/johnsmith",
      company: "Microsoft", role: "Product Manager", years_involved: "2020"
    )
  end

  # Only check the LinkedIn cell, not the row's Edit/Delete links. Selected by
  # class rather than position, because the columns before it differ between
  # the directory and the record page and with the viewer's permissions.
  def linkedin_cell(record)
    Nokogiri::HTML(response.body).at_css("tr#alumnus_#{record.id} > td.alumnus-linkedin")
  end

  def expect_linkedin_link(record, destination: record.linkedin_url)
    expect(response).to have_http_status(:ok)
    links = linkedin_cell(record).css("a")
    expect(links.length).to eq(1)
    link = links.first
    expect(link["href"]).to eq(destination)
    expect(link.text).to eq(record.linkedin_url)
    expect(link["target"]).to eq("_blank")
    expect(link["rel"].split).to contain_exactly("noopener", "noreferrer")
    expect(link["aria-label"]).to eq("#{record.name}'s LinkedIn profile (opens in a new tab)")
  end

  it "links each alumnus to their own profile in the directory" do
    get alumni_path

    expect_linkedin_link(alumnus)
    expect_linkedin_link(other_alumnus)
  end

  it "shows the profile link on the details page without signing in" do
    get alumnus_path(alumnus)

    expect_linkedin_link(alumnus)
  end

  it "shows links on both pages for a signed-in executive" do
    sign_in_as_admin(email: "tasktamu@tamu.edu")
    expect(response.body).to include("Signed in as tasktamu@tamu.edu")

    [ alumni_path, alumnus_path(alumnus) ].each do |path|
      get path
      expect_linkedin_link(alumnus)
    end
  end

  # These addresses should work without changing what was saved.
  {
    "http://uk.linkedin.com/in/janedoe" => "http://uk.linkedin.com/in/janedoe",
    "linkedin.com/in/janedoe" => "https://linkedin.com/in/janedoe",
    "  www.LinkedIn.com/in/janedoe  " => "https://www.LinkedIn.com/in/janedoe",
    " \thttps://linkedin.com/in/jane?ref=task&source=directory \n" =>
      "https://linkedin.com/in/jane?ref=task&source=directory"
  }.each do |stored_address, destination|
    it "links #{stored_address.inspect} without rewriting it" do
      alumnus.update!(linkedin_url: stored_address)
      get alumni_path

      expect_linkedin_link(alumnus, destination: destination)
      expect(alumnus.reload.linkedin_url).to eq(stored_address)
    end
  end

  [ nil, "", " \t\n " ].each do |missing_address|
    it "shows N/A on both pages for #{missing_address.inspect}" do
      alumnus.update!(linkedin_url: missing_address)

      [ alumni_path, alumnus_path(alumnus) ].each do |path|
        get path
        expect(response).to have_http_status(:ok)
        expect(linkedin_cell(alumnus).text.strip).to eq("N/A")
        expect(linkedin_cell(alumnus).css("a")).to be_empty
      end
    end
  end

  # Bad URLs stay plain text, including anything that looks like HTML.
  [
    "javascript:alert(1)",
    "ftp://www.linkedin.com/in/janedoe",
    "https://[linkedin.com/in/janedoe",
    "https:///in/janedoe",
    "https://www.linkedin.com\\@example.com/in/janedoe",
    "https://example.com/linkedin.com",
    "https://notlinkedin.com/in/janedoe",
    "https://linkedin.com.evil.example/in/janedoe",
    "https://linkedin.com@example.com/in/janedoe",
    "https://user:password@www.linkedin.com/in/janedoe",
    "https://@linkedin.com/in/janedoe",
    'https://www.linkedin.com/in/jane"><img src=x onerror="alert(1)">'
  ].each do |invalid_address|
    it "leaves #{invalid_address.inspect} as escaped text" do
      alumnus.update!(linkedin_url: invalid_address)
      get alumni_path

      expect(response).to have_http_status(:ok)
      cell = linkedin_cell(alumnus)

      expect(cell.text.strip).to eq(invalid_address)
      expect(cell.css("a, img, script")).to be_empty
      expect(cell.at_css(".truncated-value").text.strip).to eq(invalid_address)
    end
  end

  it "keeps the right link after searching, filtering, and sorting" do
    alumnus.update!(new_tag_names: [ "Technology" ])
    tag = alumnus.tags.find_by!(name: "Technology")

    get alumni_path, params: { q: "Jane", company: "Google", tag_id: tag.id, sort: "name" }

    expect_linkedin_link(alumnus)
    expect(linkedin_cell(other_alumnus)).to be_nil
  end

  describe "updating a LinkedIn address" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "shows the new link on both pages after an edit" do
      new_address = "https://www.linkedin.com/in/jane-doe-updated"
      patch alumnus_path(alumnus), params: { alumnus: { linkedin_url: new_address } }

      expect(response).to redirect_to(alumni_path)
      expect(alumnus.reload.linkedin_url).to eq(new_address)
      follow_redirect!
      expect_linkedin_link(alumnus)
      expect_linkedin_link(other_alumnus)

      get alumnus_path(alumnus)
      expect_linkedin_link(alumnus)
    end

    it "saves a blank edit and renders N/A on both pages" do
      patch alumnus_path(alumnus), params: { alumnus: { linkedin_url: "" } }

      expect(response).to redirect_to(alumni_path)
      expect(alumnus.reload.linkedin_url).to eq("")
      [ alumni_path, alumnus_path(alumnus) ].each do |path|
        get path
        expect(linkedin_cell(alumnus).text.strip).to eq("N/A")
        expect(linkedin_cell(alumnus).css("a")).to be_empty
      end
    end
  end
end
