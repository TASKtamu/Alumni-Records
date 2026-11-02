class CreateTaggings < ActiveRecord::Migration[8.0]
  def change
    create_table :taggings do |t|
      # The composite unique index below already serves alumnus_id lookups.
      t.references :alumnus, null: false, index: false, foreign_key: { to_table: :alumni }
      t.references :tag, null: false, foreign_key: true

      t.timestamps
    end

    add_index :taggings, %i[alumnus_id tag_id], unique: true
  end
end
