# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_11_03_000433) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "admin_emails", force: :cascade do |t|
    t.string "email", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_admin_emails_on_email", unique: true
  end

  create_table "alumni", force: :cascade do |t|
    t.string "name"
    t.string "company"
    t.string "role"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email"
    t.string "linkedin_url"
    t.string "years_involved"
    t.jsonb "custom_data", default: {}, null: false
  end

  create_table "field_definitions", force: :cascade do |t|
    t.string "key", null: false
    t.string "label", null: false
    t.string "field_type", default: "text", null: false
    t.string "visibility", default: "member", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "shown_to_executives", default: true, null: false
    t.index ["key"], name: "index_field_definitions_on_key", unique: true
    t.index ["position"], name: "index_field_definitions_on_position"
  end

  create_table "hidden_fields", force: :cascade do |t|
    t.string "key", null: false
    t.string "audience", default: "member", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key", "audience"], name: "index_hidden_fields_on_key_and_audience", unique: true
  end

  create_table "notes", force: :cascade do |t|
    t.bigint "alumnus_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["alumnus_id"], name: "index_notes_on_alumnus_id"
  end

  create_table "taggings", force: :cascade do |t|
    t.bigint "alumnus_id", null: false
    t.bigint "tag_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["alumnus_id", "tag_id"], name: "index_taggings_on_alumnus_id_and_tag_id", unique: true
    t.index ["tag_id"], name: "index_taggings_on_tag_id"
  end

  create_table "tags", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "name"
    t.string "provider", null: false
    t.string "uid", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["provider", "uid"], name: "index_users_on_provider_and_uid", unique: true
  end

  add_foreign_key "notes", "alumni"
  add_foreign_key "taggings", "alumni"
  add_foreign_key "taggings", "tags"
end
