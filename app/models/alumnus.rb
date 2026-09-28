class Alumnus < ApplicationRecord
  validates :name, presence: true
  validates :email, presence: true
  validates :linkedin_url, presence: true
  validates :years_involved, presence: true
end
