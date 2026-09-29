class Alumnus < ApplicationRecord
  validates :name, presence: true
  validates :email, presence: true
  validates :linkedin_url, presence: true
  validates :years_involved, presence: true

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

  scope :filter_by_name, ->(name) {
    name.present? ? where(name: name) : all
  }

  scope :filter_by_company, ->(company) {
    company.present? ? where(company: company) : all
  }

  scope :filter_by_role, ->(role) {
    role.present? ? where(role: role) : all
  }
end
