# T5-24: Built-in alumni fields taken out of the directory. A row means hidden,
# so hiding a field never touches the values stored on alumni.
class CreateHiddenFields < ActiveRecord::Migration[8.0]
  def change
    create_table :hidden_fields do |t|
      t.string :key, null: false

      t.timestamps
    end

    add_index :hidden_fields, :key, unique: true
  end
end
