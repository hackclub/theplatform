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

ActiveRecord::Schema[8.1].define(version: 2026_03_06_000000) do
  create_table "challenges", force: :cascade do |t|
    t.string "airtable_id"
    t.datetime "created_at", null: false
    t.text "description"
    t.datetime "last_synced_at"
    t.integer "points", default: 100, null: false
    t.integer "status", default: 0, null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id"
    t.index ["airtable_id"], name: "index_challenges_on_airtable_id", unique: true
    t.index ["user_id"], name: "index_challenges_on_user_id"
  end

  create_table "houses", force: :cascade do |t|
    t.string "airtable_id"
    t.datetime "created_at", null: false
    t.datetime "last_synced_at"
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["airtable_id"], name: "index_houses_on_airtable_id", unique: true
    t.index ["name"], name: "index_houses_on_name", unique: true
  end

  create_table "location_pings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.decimal "latitude", precision: 10, scale: 7, null: false
    t.decimal "longitude", precision: 10, scale: 7, null: false
    t.datetime "pinged_at", null: false
    t.integer "team_id", null: false
    t.datetime "updated_at", null: false
    t.index ["team_id", "pinged_at"], name: "index_location_pings_on_team_id_and_pinged_at", unique: true
    t.index ["team_id"], name: "index_location_pings_on_team_id"
  end

  create_table "teams", force: :cascade do |t|
    t.string "airtable_id"
    t.string "airtag_slug"
    t.datetime "created_at", null: false
    t.integer "house_id", null: false
    t.datetime "last_synced_at"
    t.integer "number", null: false
    t.datetime "updated_at", null: false
    t.index ["airtable_id"], name: "index_teams_on_airtable_id", unique: true
    t.index ["house_id", "number"], name: "index_teams_on_house_id_and_number", unique: true
    t.index ["house_id"], name: "index_teams_on_house_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "airtable_id"
    t.datetime "created_at", null: false
    t.string "email"
    t.text "hca_access_token"
    t.string "hca_id"
    t.boolean "is_admin", default: false, null: false
    t.datetime "last_synced_at"
    t.string "name"
    t.string "role", default: "member", null: false
    t.integer "team_id"
    t.datetime "updated_at", null: false
    t.index ["airtable_id"], name: "index_users_on_airtable_id", unique: true
    t.index ["hca_id"], name: "index_users_on_hca_id", unique: true
    t.index ["team_id"], name: "index_users_on_team_id"
  end

  create_table "versions", force: :cascade do |t|
    t.datetime "created_at"
    t.string "event", null: false
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.text "object", limit: 1073741823
    t.text "object_changes", limit: 1073741823
    t.string "whodunnit"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  create_table "zones", force: :cascade do |t|
    t.string "airtable_id"
    t.integer "challenge_id"
    t.string "coordinates"
    t.datetime "created_at", null: false
    t.string "external_id"
    t.datetime "last_synced_at"
    t.string "name"
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.integer "user_id"
    t.index ["airtable_id"], name: "index_zones_on_airtable_id", unique: true
    t.index ["challenge_id"], name: "index_zones_on_challenge_id"
    t.index ["external_id"], name: "index_zones_on_external_id", unique: true
    t.index ["user_id"], name: "index_zones_on_user_id"
  end

  add_foreign_key "challenges", "users"
  add_foreign_key "location_pings", "teams"
  add_foreign_key "teams", "houses"
  add_foreign_key "users", "teams"
  add_foreign_key "zones", "challenges", on_delete: :nullify
  add_foreign_key "zones", "users", on_delete: :nullify
end
