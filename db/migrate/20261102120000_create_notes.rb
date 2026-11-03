class CreateNotes < ActiveRecord::Migration[8.0]
  def change
    create_table :notes do |t|
      t.references :alumnus, null: false, foreign_key: { to_table: :alumni }
      t.text :body, null: false

      t.timestamps
    end
  end
end
