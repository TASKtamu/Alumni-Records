# T5-24: Directory columns each audience does not get. A row means hidden, so
# hiding a field never touches the values stored on alumni.
class CreateHiddenFields < ActiveRecord::Migration[8.0]
  def change
    create_table :hidden_fields do |t|
      t.string :key, null: false
      # "member": private, members cannot read it anywhere.
      # "executive": left out of the executives' directory table only.
      t.string :audience, null: false, default: "member"

      t.timestamps
    end

    add_index :hidden_fields, %i[key audience], unique: true

    # The executives' column choice for user-defined fields. Members' access
    # stays in field_definitions.visibility.
    add_column :field_definitions, :shown_to_executives, :boolean, null: false, default: true
  end
end
