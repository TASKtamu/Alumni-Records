# T5-13: Join between an alumnus and a tag.
class Tagging < ApplicationRecord
  belongs_to :alumnus
  belongs_to :tag

  validates :tag_id, uniqueness: { scope: :alumnus_id }
end
