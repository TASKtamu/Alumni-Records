json.extract! alumnus, :id, :name, :company, :role, :created_at, :updated_at
json.tags alumnus.tags.map(&:name)
json.url alumnus_url(alumnus, format: :json)
