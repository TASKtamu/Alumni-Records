# T5-24: A built-in alumni field left out of one audience's directory columns.
# Hidden from members means private: they cannot read it anywhere. Hidden from
# executives only takes it out of their table; Details still shows it.
# User-defined fields keep these settings on FieldDefinition instead.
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
  AUDIENCES = %w[ member executive ].freeze

  validates :key, inclusion: { in: BUILT_IN_FIELDS.keys }, uniqueness: { scope: :audience }
  validates :audience, inclusion: { in: AUDIENCES }

  def self.keys_for(audience)
    where(audience: audience).pluck(:key)
  end

  # Applies the column selection from Manage Fields, as
  # { "member" => { built_in: [...], custom: [...] }, ... }. An audience left
  # out keeps its columns, and a partly applied selection is never saved.
  def self.apply(selection)
    transaction do
      selection.each do |audience, keys|
        show_only(audience: audience, built_in_keys: keys[:built_in], custom_keys: keys[:custom])
      end
    end
  end

  # Everything not listed is hidden from the audience. Unknown keys are ignored.
  def self.show_only(audience:, built_in_keys:, custom_keys:)
    transaction do
      where(audience: audience).delete_all
      (BUILT_IN_FIELDS.keys - built_in_keys).each { |key| create!(key: key, audience: audience) }

      shown = FieldDefinition.where(key: custom_keys)
      hidden = FieldDefinition.where.not(key: custom_keys)
      if audience == "member"
        shown.update_all(visibility: "member")
        hidden.update_all(visibility: "executive_only")
      else
        shown.update_all(shown_to_executives: true)
        hidden.update_all(shown_to_executives: false)
      end
    end
  end
end
