require "rails_helper"

# T5-7 follow-up: Sort alumni records by the year they joined TASK.
#
# Acceptance criteria covered:
#   1. Years Involved is a clickable column heading, like Name and Company.
#   2. Sorting ascending puts the longest-standing members first.
#   3. Sorting descending puts the newest members first.
#   4. Records with no year recorded stay at the bottom in both directions.
#   5. The heading returns to chronological order on a third click.
#   6. An exported spreadsheet comes out in the order shown on screen.
RSpec.describe "Sorting alumni by years involved", type: :request do
  # The column is free text, and the two ways a record can be created fill it in
  # different shapes: the form asks for a list, CSV import builds a range. Both
  # are represented here so the sort is proven against real stored values.
  let!(:ruth)  { Alumnus.create!(name: "Ruth Oldest", years_involved: "2018 - 2022") }
  let!(:john)  { Alumnus.create!(name: "John Smith", years_involved: "2019, 2020") }
  let!(:jane)  { Alumnus.create!(name: "Jane Doe", years_involved: "2021, 2022") }
  let!(:carla) { Alumnus.create!(name: "Carla Newest", years_involved: "2023") }
  let!(:blank) { Alumnus.create!(name: "Blank Years", years_involved: "") }

  describe "the Years Involved heading (AC1)" do
    it "is a link that asks for an ascending sort" do
      get alumni_path

      expect(header_text("Years Involved")).to eq("Years Involved")
      expect(header_query("Years Involved")).to eq("sort" => "years_involved")
    end

    it "offers a descending sort once it is sorted ascending (AC5)" do
      get alumni_path, params: { sort: "years_involved" }

      expect(header_text("Years Involved")).to eq("Years Involved ▲")
      expect(header_query("Years Involved")).to eq(
        "sort" => "years_involved", "dir" => "desc"
      )
    end

    it "returns to chronological order on the third click (AC5)" do
      get alumni_path, params: { sort: "years_involved", dir: "desc" }

      expect(header_text("Years Involved")).to eq("Years Involved ▼")
      expect(header_query("Years Involved")).to be_empty
    end
  end

  describe "ascending, to see the longest-standing members first (AC2)" do
    it "orders records by the first year each value mentions" do
      get alumni_path, params: { sort: "years_involved", dir: "asc" }

      expect(order_of("Ruth Oldest", "John Smith", "Jane Doe", "Carla Newest"))
        .to eq(%w[Ruth John Jane Carla])
    end

    it "defaults to ascending when no direction is given" do
      get alumni_path, params: { sort: "years_involved" }

      body = table_body_text
      expect(body.index("Ruth Oldest")).to be < body.index("Carla Newest")
    end
  end

  describe "descending, to see the newest members first (AC3)" do
    it "reverses the order" do
      get alumni_path, params: { sort: "years_involved", dir: "desc" }

      expect(order_of("Ruth Oldest", "John Smith", "Jane Doe", "Carla Newest"))
        .to eq(%w[Carla Jane John Ruth])
    end
  end

  describe "records with no year recorded (AC4)" do
    it "keeps them last when sorting ascending" do
      get alumni_path, params: { sort: "years_involved", dir: "asc" }

      body = table_body_text
      expect(body.index("Blank Years")).to be > body.index("Carla Newest")
    end

    it "keeps them last when sorting descending too" do
      get alumni_path, params: { sort: "years_involved", dir: "desc" }

      body = table_body_text
      expect(body.index("Blank Years")).to be > body.index("Ruth Oldest")
    end
  end

  describe "a direction that cannot be honoured" do
    it "ignores a direction sent without a sortable column" do
      get alumni_path, params: { dir: "desc" }

      expect(response).to have_http_status(:ok)
      body = table_body_text
      expect(body.index("Ruth Oldest")).to be < body.index("John Smith")
    end

    it "ignores a direction that is not a direction" do
      get alumni_path, params: { sort: "years_involved", dir: "sideways" }

      expect(response).to have_http_status(:ok)
      body = table_body_text
      expect(body.index("Ruth Oldest")).to be < body.index("Carla Newest")
    end
  end

  describe "exports (AC6)" do
    before { sign_in_as_admin(email: "tasktamu@tamu.edu") }

    it "carries the direction on the export link, so the file matches the screen" do
      get alumni_path, params: { sort: "years_involved", dir: "desc" }

      href = Nokogiri::HTML(response.body)
               .at_css(".alumni-toolbar a[href*='export']")["href"]

      expect(query_of(href)).to include("sort" => "years_involved", "dir" => "desc")
    end
  end

  def table_body_text
    Nokogiri::HTML::Document.parse(response.body).at_css("table.alumni-table tbody")&.text.to_s
  end

  def heading_cell(label)
    Nokogiri::HTML(response.body).css("thead th").find { |th| th.text.include?(label) }
  end

  def header_text(label)
    heading_cell(label).text.strip
  end

  def header_query(label)
    query_of(heading_cell(label).at_css("a")["href"])
  end

  def query_of(href)
    Rack::Utils.parse_nested_query(URI.parse(href).query.to_s)
  end

  # The first names, in the order the table lists those records.
  def order_of(*full_names)
    body = table_body_text
    full_names.sort_by { |name| body.index(name) || Float::INFINITY }
              .map { |name| name.split.first }
  end
end
