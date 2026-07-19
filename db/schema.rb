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

ActiveRecord::Schema[8.1].define(version: 2026_07_19_004000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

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

  create_table "measurement_series", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.datetime "started_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_measurement_series_on_user_id"
    t.index ["user_id"], name: "index_one_active_series_per_user", unique: true, where: "(finished_at IS NULL)"
    t.check_constraint "finished_at IS NULL OR finished_at >= started_at", name: "measurement_series_valid_period"
  end

  create_table "reading_tags", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "reading_id", null: false
    t.bigint "tag_id", null: false
    t.datetime "updated_at", null: false
    t.index ["reading_id", "tag_id"], name: "index_reading_tags_on_reading_id_and_tag_id", unique: true
    t.index ["reading_id"], name: "index_reading_tags_on_reading_id"
    t.index ["tag_id"], name: "index_reading_tags_on_tag_id"
  end

  create_table "readings", force: :cascade do |t|
    t.text "comment"
    t.datetime "confirmed_at", null: false
    t.datetime "created_at", null: false
    t.string "date_source", default: "manual", null: false
    t.integer "diastolic", null: false
    t.boolean "excluded_from_series_average", default: false, null: false
    t.string "input_source", default: "manual", null: false
    t.datetime "measured_at", null: false
    t.bigint "measurement_series_id"
    t.integer "pulse"
    t.integer "systolic", null: false
    t.string "timezone", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["measurement_series_id", "measured_at"], name: "index_readings_on_measurement_series_id_and_measured_at"
    t.index ["measurement_series_id"], name: "index_readings_on_measurement_series_id"
    t.index ["user_id", "measured_at"], name: "index_readings_on_user_id_and_measured_at"
    t.index ["user_id"], name: "index_readings_on_user_id"
    t.check_constraint "date_source::text = ANY (ARRAY['filename'::character varying::text, 'current_time'::character varying::text, 'manual'::character varying::text])", name: "readings_date_source"
    t.check_constraint "diastolic >= 30 AND diastolic <= 200", name: "readings_diastolic_range"
    t.check_constraint "input_source::text = ANY (ARRAY['manual'::character varying::text, 'photo'::character varying::text])", name: "readings_input_source"
    t.check_constraint "pulse IS NULL OR pulse >= 25 AND pulse <= 250", name: "readings_pulse_range"
    t.check_constraint "systolic > diastolic", name: "readings_systolic_above_diastolic"
    t.check_constraint "systolic >= 40 AND systolic <= 300", name: "readings_systolic_range"
  end

  create_table "recognition_attempts", force: :cascade do |t|
    t.jsonb "confidence", default: {}, null: false
    t.datetime "created_at", null: false
    t.integer "diastolic"
    t.string "error_code"
    t.datetime "expires_at", null: false
    t.bigint "measurement_series_id"
    t.string "provider"
    t.integer "pulse"
    t.string "status", default: "pending", null: false
    t.string "suggested_date_source", default: "current_time", null: false
    t.datetime "suggested_measured_at", null: false
    t.string "suggested_timezone", null: false
    t.integer "systolic"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["expires_at"], name: "index_recognition_attempts_on_expires_at"
    t.index ["measurement_series_id"], name: "index_recognition_attempts_on_measurement_series_id"
    t.index ["user_id", "created_at"], name: "index_recognition_attempts_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_recognition_attempts_on_user_id"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'normalizing'::character varying, 'processing'::character varying, 'recognizing'::character varying, 'review'::character varying, 'failed'::character varying, 'expired'::character varying]::text[])", name: "recognition_attempts_status"
    t.check_constraint "suggested_date_source::text = ANY (ARRAY['filename'::character varying::text, 'current_time'::character varying::text, 'manual'::character varying::text])", name: "recognition_attempts_date_source"
  end

  create_table "sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "tags", force: :cascade do |t|
    t.string "code"
    t.datetime "created_at", null: false
    t.string "kind", null: false
    t.string "name", null: false
    t.string "normalized_name", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["code"], name: "index_system_tags_on_code", unique: true, where: "((kind)::text = 'system'::text)"
    t.index ["user_id", "normalized_name"], name: "index_custom_tags_on_owner_and_name", unique: true, where: "((kind)::text = 'custom'::text)"
    t.index ["user_id"], name: "index_tags_on_user_id"
    t.check_constraint "kind::text = 'system'::text AND user_id IS NULL AND code IS NOT NULL OR kind::text = 'custom'::text AND user_id IS NOT NULL AND code IS NULL", name: "tags_kind_and_owner"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email_address", null: false
    t.string "locale"
    t.string "password_digest", null: false
    t.string "timezone", default: "UTC", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.check_constraint "locale IS NULL OR (locale::text = ANY (ARRAY['en'::character varying::text, 'ru'::character varying::text]))", name: "users_supported_locale"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "measurement_series", "users"
  add_foreign_key "reading_tags", "readings", on_delete: :cascade
  add_foreign_key "reading_tags", "tags", on_delete: :cascade
  add_foreign_key "readings", "measurement_series"
  add_foreign_key "readings", "users"
  add_foreign_key "recognition_attempts", "measurement_series"
  add_foreign_key "recognition_attempts", "users"
  add_foreign_key "sessions", "users"
  add_foreign_key "tags", "users"
end
