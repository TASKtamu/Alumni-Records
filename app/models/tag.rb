# T5-13: A custom category (e.g. "Finance", "Accounting Analyst") that
# executives create and attach to alumni so the directory can be filtered and
# sorted by career archetype.
class Tag < ApplicationRecord
  has_many :taggings, dependent: :destroy
  has_many :alumni, through: :taggings

  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true,
                   length: { maximum: 50 },
                   uniqueness: { case_sensitive: false }

  scope :alphabetical, -> { order(Arel.sql("LOWER(tags.name) ASC")) }

  # Reuses an existing tag regardless of capitalization so typing "finance"
  # does not create a second "Finance". Returns an unsaved, invalid tag when
  # the name is not acceptable.
  def self.find_or_create_named(name)
    where("LOWER(name) = ?", name.squish.downcase).first || create(name: name)
  end
end
