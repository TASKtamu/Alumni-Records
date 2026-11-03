# T5-25: A private note a TASK executive keeps on an alumnus.
class Note < ApplicationRecord
  belongs_to :alumnus

  validates :body, presence: true

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
end
