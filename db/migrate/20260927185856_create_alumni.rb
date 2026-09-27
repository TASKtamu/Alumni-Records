class CreateAlumni < ActiveRecord::Migration[8.0]
  def change
    create_table :alumni do |t|
      t.string :name
      t.string :company
      t.string :role

      t.timestamps
    end
  end
end
