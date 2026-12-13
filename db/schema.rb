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

ActiveRecord::Schema[8.1].define(version: 2026_12_13_133759) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "attempts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "question_id", null: false
    t.string "answer"
    t.boolean "correct"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["correct"], name: "index_attempts_on_correct"
    t.index ["question_id"], name: "index_attempts_on_question_id"
    t.index ["user_id", "created_at"], name: "index_attempts_on_user_id_and_created_at"
    t.index ["user_id", "question_id"], name: "index_attempts_on_user_id_and_question_id"
    t.index ["user_id"], name: "index_attempts_on_user_id"
  end

  create_table "exam_boards", force: :cascade do |t|
    t.string "name", null: false
    t.string "acronym"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["acronym"], name: "index_exam_boards_on_acronym"
    t.index ["name"], name: "index_exam_boards_on_name", unique: true
  end

  create_table "exam_imports", force: :cascade do |t|
    t.bigint "exam_id", null: false
    t.bigint "user_id", null: false
    t.string "status", default: "received", null: false
    t.string "classification_method", default: "ai", null: false
    t.integer "progress", default: 0, null: false
    t.integer "questions_found", default: 0, null: false
    t.integer "questions_imported", default: 0, null: false
    t.integer "questions_skipped", default: 0, null: false
    t.integer "input_tokens", default: 0, null: false
    t.integer "output_tokens", default: 0, null: false
    t.text "error_message"
    t.jsonb "processing_report", default: {}, null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exam_id"], name: "index_exam_imports_on_exam_id"
    t.index ["status"], name: "index_exam_imports_on_status"
    t.index ["user_id"], name: "index_exam_imports_on_user_id"
  end

  create_table "exams", force: :cascade do |t|
    t.string "name", null: false
    t.integer "year", null: false
    t.integer "level", default: 0, null: false
    t.bigint "exam_board_id", null: false
    t.bigint "institution_id", null: false
    t.bigint "position_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "pipeline_code"
    t.index ["exam_board_id", "institution_id", "position_id", "year"], name: "index_exams_on_main_filters"
    t.index ["exam_board_id"], name: "index_exams_on_exam_board_id"
    t.index ["institution_id"], name: "index_exams_on_institution_id"
    t.index ["pipeline_code"], name: "index_exams_on_pipeline_code", unique: true
    t.index ["position_id"], name: "index_exams_on_position_id"
    t.index ["year"], name: "index_exams_on_year"
  end

  create_table "institutions", force: :cascade do |t|
    t.string "name", null: false
    t.string "acronym"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["acronym"], name: "index_institutions_on_acronym"
    t.index ["name"], name: "index_institutions_on_name", unique: true
  end

  create_table "positions", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_positions_on_name", unique: true
  end

  create_table "question_alternatives", force: :cascade do |t|
    t.bigint "question_id", null: false
    t.string "letter", limit: 2, null: false
    t.text "text", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["question_id", "letter"], name: "index_question_alternatives_on_question_id_and_letter", unique: true
    t.index ["question_id"], name: "index_question_alternatives_on_question_id"
  end

  create_table "question_contexts", force: :cascade do |t|
    t.string "external_id", null: false
    t.text "body", null: false
    t.text "body_html"
    t.bigint "parent_id"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["external_id"], name: "index_question_contexts_on_external_id", unique: true
    t.index ["parent_id"], name: "index_question_contexts_on_parent_id"
  end

  create_table "question_topics", force: :cascade do |t|
    t.bigint "question_id", null: false
    t.bigint "topic_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["question_id", "topic_id"], name: "index_question_topics_on_question_id_and_topic_id", unique: true
    t.index ["question_id"], name: "index_question_topics_on_question_id"
    t.index ["topic_id"], name: "index_question_topics_on_topic_id"
  end

  create_table "questions", force: :cascade do |t|
    t.bigint "exam_id", null: false
    t.bigint "subject_id", null: false
    t.integer "number"
    t.text "statement", null: false
    t.integer "modality", default: 0, null: false
    t.integer "difficulty", default: 0, null: false
    t.string "correct_answer"
    t.integer "status", default: 0, null: false
    t.boolean "annulled", default: false, null: false
    t.boolean "outdated", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "source"
    t.bigint "question_context_id"
    t.string "external_id"
    t.jsonb "pipeline_metadata", default: {}, null: false
    t.bigint "exam_import_id"
    t.index ["annulled"], name: "index_questions_on_annulled"
    t.index ["difficulty"], name: "index_questions_on_difficulty"
    t.index ["exam_id", "number"], name: "index_questions_on_exam_id_and_number", unique: true
    t.index ["exam_id"], name: "index_questions_on_exam_id"
    t.index ["exam_import_id"], name: "index_questions_on_exam_import_id"
    t.index ["external_id"], name: "index_questions_on_external_id", unique: true
    t.index ["modality"], name: "index_questions_on_modality"
    t.index ["outdated"], name: "index_questions_on_outdated"
    t.index ["question_context_id"], name: "index_questions_on_question_context_id"
    t.index ["status"], name: "index_questions_on_status"
    t.index ["subject_id"], name: "index_questions_on_subject_id"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "stripe_memberships", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "customer_id"
    t.string "subscription_id"
    t.string "checkout_id"
    t.string "attempt_key"
    t.datetime "attempt_started_at"
    t.datetime "paid_until"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_stripe_memberships_on_customer_id", unique: true
    t.index ["subscription_id"], name: "index_stripe_memberships_on_subscription_id", unique: true
    t.index ["user_id"], name: "index_stripe_memberships_on_user_id", unique: true
  end

  create_table "stripe_receipts", force: :cascade do |t|
    t.bigint "stripe_membership_id", null: false
    t.string "invoice_id", null: false
    t.string "charge_id"
    t.datetime "period_end"
    t.boolean "eligible", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["charge_id"], name: "index_stripe_receipts_on_charge_id"
    t.index ["invoice_id"], name: "index_stripe_receipts_on_invoice_id", unique: true
    t.index ["stripe_membership_id"], name: "index_stripe_receipts_on_stripe_membership_id"
  end

  create_table "subjects", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_subjects_on_name", unique: true
  end

  create_table "subscription_payments", force: :cascade do |t|
    t.bigint "subscription_id", null: false
    t.string "provider_id", null: false
    t.string "status", null: false
    t.datetime "approved_at"
    t.datetime "period_end"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider_id"], name: "index_subscription_payments_on_provider_id", unique: true
    t.index ["subscription_id"], name: "index_subscription_payments_on_subscription_id"
  end

  create_table "subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "external_reference", null: false
    t.string "provider_id"
    t.string "checkout_url"
    t.string "status", default: "new", null: false
    t.datetime "paid_until"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["external_reference"], name: "index_subscriptions_on_external_reference", unique: true
    t.index ["provider_id"], name: "index_subscriptions_on_provider_id", unique: true
    t.index ["user_id"], name: "index_subscriptions_on_user_id", unique: true
  end

  create_table "topics", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "subject_id", null: false
    t.bigint "parent_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "official_codes", default: {}, null: false
    t.index ["parent_id"], name: "index_topics_on_parent_id"
    t.index ["subject_id", "name", "parent_id"], name: "index_topics_on_subject_id_and_name_and_parent_id", unique: true
    t.index ["subject_id"], name: "index_topics_on_subject_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.integer "role", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "paid_access", default: false, null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "attempts", "questions"
  add_foreign_key "attempts", "users"
  add_foreign_key "exam_imports", "exams"
  add_foreign_key "exam_imports", "users"
  add_foreign_key "exams", "exam_boards"
  add_foreign_key "exams", "institutions"
  add_foreign_key "exams", "positions"
  add_foreign_key "question_alternatives", "questions"
  add_foreign_key "question_contexts", "question_contexts", column: "parent_id"
  add_foreign_key "question_topics", "questions"
  add_foreign_key "question_topics", "topics"
  add_foreign_key "questions", "exam_imports"
  add_foreign_key "questions", "exams"
  add_foreign_key "questions", "question_contexts"
  add_foreign_key "questions", "subjects"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "stripe_memberships", "users"
  add_foreign_key "stripe_receipts", "stripe_memberships"
  add_foreign_key "subscription_payments", "subscriptions"
  add_foreign_key "subscriptions", "users"
  add_foreign_key "topics", "subjects"
  add_foreign_key "topics", "topics", column: "parent_id"
end
