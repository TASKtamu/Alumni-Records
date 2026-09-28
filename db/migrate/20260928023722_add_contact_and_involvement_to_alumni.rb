class AddContactAndInvolvementToAlumni < ActiveRecord::Migration[8.0]
  def change
    add_column :alumni, :email, :string
    add_column :alumni, :linkedin_url, :string
    add_column :alumni, :years_involved, :string
  end
end
