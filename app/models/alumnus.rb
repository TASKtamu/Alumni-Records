class Alumnus < ApplicationRecord
  # T5-13: Custom tags (career archetypes) executives attach to alumni.
  has_many :taggings, dependent: :destroy
  has_many :tags, -> { alphabetical }, through: :taggings

  # T5-25: Notes shown in the alumnus sidebar.
  has_many :notes, -> { newest_first }, dependent: :destroy, inverse_of: :alumnus

  # T5-13: Tag names typed on the form (a list or a comma-separated string).
  # Each is attached after the record saves, creating the tag if it is new.
  attr_accessor :new_tag_names
  after_save :attach_new_tags

  # T5-26: Values for user-defined fields, held in one jsonb column keyed by
  # FieldDefinition#key, so adding a field never changes the table.
  #
  # Writes only the keys supplied, and only keys that match a field that
  # actually exists. Merging rather than replacing is what lets a spreadsheet
  # import that knows about three fields leave a fourth one alone, and dropping
  # unknown keys means an unmapped column cannot smuggle data in. A value
  # submitted blank clears the field rather than storing an empty string.
  def assign_custom_data(values)
    submitted = values.to_h.stringify_keys.slice(*FieldDefinition.defined_keys)

    self.custom_data = custom_data
                         .merge(submitted)
                         .reject { |_key, value| value.to_s.strip.empty? }
  end

  # The stored value for one field, or nil when it was never filled in.
  def custom_value(key)
    custom_data[key.to_s]
  end

  SEARCHABLE_COLUMNS = %w[name email company role].freeze

  # T5-5: Case-insensitive search across the fields a TASK member would use to
  # recognize an alumnus. A blank query returns every record so the directory
  # is shown unfiltered. T5-24: Columns in excluding are not searched, so a query
  # cannot be used to test what a restricted field contains.
  scope :search, ->(query, excluding: []) {
    next all if query.blank?

    pattern = "%#{query.strip}%"
    where(
      (SEARCHABLE_COLUMNS - excluding)
        .map { |column| arel_table[column].matches(pattern) }
        .reduce(:or)
    )
  }

  # T5-7: Columns a user can click to sort the alumni table, like sorting by a
  # column in a file browser. The text columns sort alphabetically;
  # years_involved sorts by the year the member joined.
  SORTABLE_COLUMNS = %w[name company role years_involved].freeze

  # Directions a sort may run in. Whitelisted because the value is interpolated
  # into raw SQL below, so it must never arrive straight from a query string.
  SORT_DIRECTIONS = %w[asc desc].freeze

  # The year a member joined, read out of years_involved. That column is free
  # text and two writers fill it in different shapes: the form asks for a list
  # ("2021, 2022") and CSV import builds a range ("2018 - 2022"). Both open with
  # the joining year, so sorting reads the first year the value mentions and
  # ignores the rest. Anything without a year reads as NULL and sorts last.
  JOIN_YEAR = "substring(years_involved from '[0-9]{4}')::integer".freeze

  # T5-7: Sorted when a sortable column is requested; otherwise fall back to
  # chronological (insertion) order. Blank values sort last in both directions:
  # a missing year is neither older nor newer than a recorded one, and a screen
  # that opens with a block of blank rows reads as a fault rather than a sort.
  # The column is checked inside each branch rather than in an early return, so
  # that it is plain -- to a reader and to Brakeman -- that nothing reaches the
  # SQL below without passing the whitelist first.
  scope :sorted_by, ->(column, direction = nil) {
    dir = SORT_DIRECTIONS.include?(direction) ? direction.upcase : "ASC"

    if column == "years_involved"
      order(Arel.sql("#{JOIN_YEAR} #{dir} NULLS LAST"))
    elsif SORTABLE_COLUMNS.include?(column)
      order(Arel.sql("LOWER(NULLIF(#{column}, '')) #{dir} NULLS LAST"))
    else
      order(:created_at)
    end
  }

  # T5-13: Alumni carrying the given tag. A blank id leaves the list as is.
  scope :filter_by_tag, ->(tag_id) {
    next all if tag_id.blank?

    where(id: Tagging.where(tag_id: tag_id).select(:alumnus_id))
  }

  scope :filter_by_name, ->(name) {
    name.present? ? where(name: name) : all
  }

  scope :filter_by_company, ->(company) {
    company.present? ? where(company: company) : all
  }

  scope :filter_by_role, ->(role) {
    role.present? ? where(role: role) : all
  }

  private

  def attach_new_tags
    names = Array(new_tag_names).flat_map { |value| value.to_s.split(",") }

    names.map(&:squish).compact_blank.uniq(&:downcase).each do |name|
      tag = Tag.find_or_create_named(name)
      tags << tag if tag.persisted? && !tags.include?(tag)
    end
    self.new_tag_names = nil
  end
end
