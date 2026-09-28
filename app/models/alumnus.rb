class Alumnus < ApplicationRecord
  # T5-5: Case-insensitive search across the fields a TASK member would use to
  # recognize an alumnus. A blank query returns every record so the directory
  # is shown unfiltered.
  scope :search, ->(query) {
    next all if query.blank?

    pattern = "%#{query.strip}%"
    where(
      "name ILIKE :q OR email ILIKE :q OR company ILIKE :q OR role ILIKE :q",
      q: pattern
    )
  }
end
