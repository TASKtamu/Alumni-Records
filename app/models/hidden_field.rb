# T5-24: A built-in alumni field an executive has hidden from the directory.
# User-defined fields keep this setting in FieldDefinition#visibility instead.
class HiddenField < ApplicationRecord
  # Name is not listed because a record cannot be identified without it.
  BUILT_IN_FIELDS = {
    "email" => "Email",
    "linkedin_url" => "LinkedIn",
    "company" => "Company",
    "role" => "Role",
    "tags" => "Tags",
    "years_involved" => "Years Involved"
  }.freeze

  validates :key, inclusion: { in: BUILT_IN_FIELDS.keys }, uniqueness: true

  def self.keys
    pluck(:key)
  end

  # Applies the column selection from Manage Fields: everything not listed is hidden.
  # Unknown keys are ignored, and a partly applied selection is never saved.
  def self.show_only(built_in_keys:, custom_keys:)
    transaction do
      delete_all
      (BUILT_IN_FIELDS.keys - built_in_keys).each { |key| create!(key: key) }
      FieldDefinition.where(key: custom_keys).update_all(visibility: "member")
      FieldDefinition.where.not(key: custom_keys).update_all(visibility: "executive_only")
    end
  end
end
