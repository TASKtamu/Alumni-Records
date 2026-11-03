# T5-26: One user-defined field on the alumni record, such as "Phone Number".
#
# A row here describes a field; the values live in Alumnus#custom_data keyed by
# #key. Because a field is data rather than a database column, an executive can
# add one without a developer, a migration, or a deploy.
class FieldDefinition < ApplicationRecord
  FIELD_TYPES = %w[ text number date url email ].freeze
  VISIBILITIES = %w[ member executive_only ].freeze

  # The key identifies every value already stored for this field, so it is
  # derived once and never changes. Renaming it would orphan that data.
  attr_readonly :key

  normalizes :label, with: ->(label) { label.squish }

  before_validation :derive_key, on: :create
  before_validation :assign_position, on: :create

  validates :label, presence: true,
                    length: { maximum: 50 },
                    uniqueness: { case_sensitive: false }
  validates :key, presence: true,
                  uniqueness: true,
                  format: {
                    with: /\A[a-z][a-z0-9_]*\z/,
                    message: "must start with a letter and contain only letters, numbers, and underscores"
                  }
  validates :field_type, inclusion: { in: FIELD_TYPES }
  validates :visibility, inclusion: { in: VISIBILITIES }
  validate  :key_must_not_shadow_a_built_in_column

  # Values stored under a deleted field would otherwise sit in custom_data
  # invisibly, which matters when an executive deleted the field precisely
  # because it held something sensitive.
  after_destroy :purge_values

  scope :ordered, -> { order(:position, :id) }
  scope :member_visible, -> { where(visibility: "member") }

  # The fields a given viewer may see. Executives see every field; members see
  # only the ones marked visible to them.
  def self.visible_to(signed_in)
    signed_in ? ordered : ordered.member_visible
  end

  # T5-24: The fields shown as directory columns to a viewer.
  def self.directory_for(signed_in)
    signed_in ? ordered.where(shown_to_executives: true) : ordered.member_visible
  end

  # Every defined key. The allow-list used when writing custom_data, so a
  # stray column heading in an imported spreadsheet cannot invent a field.
  def self.defined_keys
    ordered.pluck(:key)
  end

  def executive_only?
    visibility == "executive_only"
  end

  private

  # "Phone Number" becomes "phone_number".
  def derive_key
    self.key ||= label.to_s.parameterize(separator: "_").presence
  end

  def assign_position
    self.position = (FieldDefinition.maximum(:position) || 0) + 1
  end

  # A custom field named "email" would be ambiguous with the real email column
  # on alumni, both on the form and when mapping a spreadsheet.
  def key_must_not_shadow_a_built_in_column
    return if key.blank?
    return unless Alumnus.column_names.include?(key)

    errors.add(:label, "matches a built-in field; choose a different name")
  end

  # Postgres removes a key from a jsonb value with the - operator. The cast
  # keeps it unambiguous, since jsonb - integer also exists.
  def purge_values
    Alumnus.update_all([ "custom_data = custom_data - ?::text", key ])
  end
end
