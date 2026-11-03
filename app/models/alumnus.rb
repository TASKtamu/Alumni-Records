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

  validates :name, presence: true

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

  # T5-7: Columns a user can click to sort the alumni table alphabetically,
  # like sorting by a column in a file browser.
  SORTABLE_COLUMNS = %w[name company role].freeze

  # T5-7: Alphabetical sort when a sortable column is requested; otherwise
  # fall back to chronological (insertion) order.
  scope :sorted_by, ->(column) {
    if SORTABLE_COLUMNS.include?(column)
      order(Arel.sql("LOWER(#{column}) ASC"))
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
