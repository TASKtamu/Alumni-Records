# T5-26: Extra fields executives add to the alumni record at runtime, such as
# "Phone Number" or "Graduation Year".
#
# A field is a ROW in field_definitions, not a column on alumni. Adding one is
# an INSERT, so the database structure stops changing after this migration and
# no migration or deploy is needed to add a field later. The values themselves
# live in a single jsonb column on alumni, keyed by field_definitions.key.
class CreateFieldDefinitions < ActiveRecord::Migration[8.0]
  def change
    create_table :field_definitions do |t|
      # Identifies stored values, e.g. "phone_number". Derived from the label
      # when the field is created and never changed afterwards.
      t.string  :key,        null: false
      # What the executive typed, e.g. "Phone Number". Shown in the UI.
      t.string  :label,      null: false
      # Decides which kind of input box the form shows.
      t.string  :field_type, null: false, default: "text"
      # "member" or "executive_only". T5-24 builds on this.
      t.string  :visibility, null: false, default: "member"
      # Display order on the record page and the form.
      t.integer :position,   null: false, default: 0

      t.timestamps
    end

    add_index :field_definitions, :key, unique: true
    add_index :field_definitions, :position

    # { "phone_number" => "979-555-0134", "graduation_year" => "2021" }
    add_column :alumni, :custom_data, :jsonb, null: false, default: {}
  end
end
