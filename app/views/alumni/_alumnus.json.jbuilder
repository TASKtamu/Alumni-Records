json.extract! alumnus, :id, :name, :created_at, :updated_at
json.company alumnus.company unless restricted_fields.include?("company")
json.role alumnus.role unless restricted_fields.include?("role")
json.tags alumnus.tags.map(&:name) unless restricted_fields.include?("tags")
json.url alumnus_url(alumnus, format: :json)
