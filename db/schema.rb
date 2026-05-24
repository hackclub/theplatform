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

ActiveRecord::Schema[8.1].define(version: 2026_05_24_121339) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "airtag_api_logs", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "fetched_at", null: false
    t.integer "location_count", default: 0, null: false
    t.text "response_body"
    t.boolean "success", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["fetched_at"], name: "index_airtag_api_logs_on_fetched_at"
  end

  create_table "allowed_emails", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "note"
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_allowed_emails_on_email", unique: true
  end

  create_table "challenges", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.datetime "ends_at"
    t.boolean "general", default: false, null: false
    t.boolean "graded_at_closing", default: false, null: false
    t.boolean "individual_media", default: false, null: false
    t.datetime "last_synced_at"
    t.boolean "live_event", default: false, null: false
    t.boolean "must_keep_item", default: false, null: false
    t.datetime "starts_at"
    t.integer "status", default: 0, null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.integer "value", default: 100, null: false
    t.index ["user_id"], name: "index_challenges_on_user_id"
  end

  create_table "game_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "ended_at"
    t.string "note"
    t.datetime "started_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "game_settings", force: :cascade do |t|
    t.integer "check_in_interval_hours", default: 2, null: false
    t.boolean "closed_score", default: false, null: false
    t.datetime "created_at", null: false
    t.boolean "game_started", default: false, null: false
    t.datetime "game_started_at"
    t.boolean "night_mode", default: false, null: false
    t.datetime "night_mode_started_at"
    t.boolean "points_frozen", default: false, null: false
    t.datetime "points_frozen_at"
    t.boolean "read_only", default: false, null: false
    t.datetime "tracking_start_at"
    t.datetime "updated_at", null: false
  end

  create_table "houses", force: :cascade do |t|
    t.string "color"
    t.datetime "created_at", null: false
    t.bigint "head_of_house_id"
    t.datetime "last_synced_at"
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["head_of_house_id"], name: "index_houses_on_head_of_house_id"
    t.index ["name"], name: "index_houses_on_name", unique: true
  end

  create_table "location_pings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.decimal "latitude", precision: 10, scale: 7, null: false
    t.decimal "longitude", precision: 10, scale: 7, null: false
    t.string "method", default: "airtag", null: false
    t.datetime "pinged_at", null: false
    t.integer "team_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["team_id", "pinged_at"], name: "index_location_pings_on_team_id_and_pinged_at", unique: true
    t.index ["team_id"], name: "index_location_pings_on_team_id"
    t.index ["user_id"], name: "index_location_pings_on_user_id"
  end

  create_table "map_pins", force: :cascade do |t|
    t.string "color", default: "#ef4444", null: false
    t.datetime "created_at", null: false
    t.bigint "created_by_user_id", null: false
    t.text "description"
    t.decimal "latitude", precision: 10, scale: 7, null: false
    t.decimal "longitude", precision: 10, scale: 7, null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_user_id"], name: "index_map_pins_on_created_by_user_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "link"
    t.string "message", null: false
    t.bigint "notifiable_id"
    t.string "notifiable_type"
    t.boolean "read", default: false, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["notifiable_type", "notifiable_id"], name: "index_notifications_on_notifiable"
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "point_adjustments", force: :cascade do |t|
    t.bigint "admin_user_id", null: false
    t.integer "amount"
    t.datetime "created_at", null: false
    t.text "reason"
    t.bigint "team_id", null: false
    t.datetime "updated_at", null: false
    t.index ["admin_user_id"], name: "index_point_adjustments_on_admin_user_id"
    t.index ["team_id"], name: "index_point_adjustments_on_team_id"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.integer "byte_size", null: false
    t.datetime "created_at", null: false
    t.binary "key", null: false
    t.bigint "key_hash", null: false
    t.binary "value", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "submissions", force: :cascade do |t|
    t.text "admin_notes"
    t.integer "challenge_id"
    t.datetime "created_at", null: false
    t.decimal "latitude", precision: 10, scale: 7
    t.decimal "longitude", precision: 10, scale: 7
    t.text "rejection_reason"
    t.text "review_note"
    t.datetime "reviewed_at"
    t.bigint "reviewed_by_user_id"
    t.integer "status", default: 0, null: false
    t.bigint "team_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "zone_id"
    t.index ["challenge_id"], name: "index_submissions_on_challenge_id"
    t.index ["reviewed_by_user_id"], name: "index_submissions_on_reviewed_by_user_id"
    t.index ["team_id"], name: "index_submissions_on_team_id"
    t.index ["user_id"], name: "index_submissions_on_user_id"
    t.index "user_id, ((EXTRACT(epoch FROM created_at))::integer)", name: "index_submissions_on_user_rate_limit", unique: true, where: "(status = 0)"
    t.index ["zone_id", "team_id"], name: "index_submissions_unique_pending_per_team_zone", unique: true, where: "(status = 0)"
    t.index ["zone_id"], name: "index_submissions_on_zone_id"
  end

  create_table "team_check_ins", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.boolean "mock", default: false, null: false
    t.bigint "team_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["team_id", "created_at"], name: "index_team_check_ins_on_team_id_and_created_at"
    t.index ["team_id"], name: "index_team_check_ins_on_team_id"
    t.index ["user_id"], name: "index_team_check_ins_on_user_id"
  end

  create_table "teams", force: :cascade do |t|
    t.string "airtag_slug"
    t.bigint "captain_id"
    t.datetime "created_at", null: false
    t.boolean "force_geolocation", default: false, null: false
    t.bigint "house_id", null: false
    t.datetime "last_synced_at"
    t.integer "number", null: false
    t.datetime "updated_at", null: false
    t.index ["captain_id"], name: "index_teams_on_captain_id"
    t.index ["house_id", "number"], name: "index_teams_on_house_id_and_number", unique: true
    t.index ["house_id"], name: "index_teams_on_house_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "airtable_id"
    t.string "avatar_url"
    t.boolean "bypass_location_modal", default: false, null: false
    t.datetime "created_at", null: false
    t.string "email"
    t.datetime "game_authorized_at"
    t.text "hca_access_token"
    t.string "hca_id"
    t.datetime "last_synced_at"
    t.string "name"
    t.string "phone_number"
    t.string "preferred_name"
    t.string "role", default: "member", null: false
    t.string "slack_id"
    t.datetime "slack_synced_at"
    t.bigint "team_id"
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
    t.text "object"
    t.text "object_changes"
    t.string "whodunnit"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  create_table "zone_claims", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "stealing_claim_id"
    t.bigint "submission_id", null: false
    t.bigint "team_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "zone_id", null: false
    t.index ["stealing_claim_id"], name: "index_zone_claims_on_stealing_claim_id"
    t.index ["submission_id"], name: "index_zone_claims_on_submission_id"
    t.index ["team_id"], name: "index_zone_claims_on_team_id"
    t.index ["zone_id"], name: "index_zone_claims_on_zone_id"
  end

  create_table "zones", force: :cascade do |t|
    t.bigint "challenge_id"
    t.string "coordinates"
    t.datetime "created_at", null: false
    t.string "external_id"
    t.datetime "last_synced_at"
    t.string "name"
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["challenge_id"], name: "index_zones_on_challenge_id"
    t.index ["external_id"], name: "index_zones_on_external_id", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "challenges", "users"
  add_foreign_key "location_pings", "teams"
  add_foreign_key "map_pins", "users", column: "created_by_user_id"
  add_foreign_key "point_adjustments", "teams"
  add_foreign_key "point_adjustments", "users", column: "admin_user_id"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "submissions", "challenges", on_delete: :nullify
  add_foreign_key "submissions", "teams", on_delete: :nullify
  add_foreign_key "submissions", "users", column: "reviewed_by_user_id", on_delete: :nullify
  add_foreign_key "submissions", "users", on_delete: :nullify
  add_foreign_key "submissions", "zones", on_delete: :cascade
  add_foreign_key "team_check_ins", "teams"
  add_foreign_key "team_check_ins", "users"
  add_foreign_key "teams", "houses"
  add_foreign_key "users", "teams"
  add_foreign_key "zones", "challenges", on_delete: :nullify
end
