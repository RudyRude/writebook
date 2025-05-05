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

ActiveRecord::Schema[7.2].define(version: 2025_04_30_070100) do
  create_table "book_accesses", force: :cascade do |t|
    t.integer "book_id", null: false
    t.integer "user_id", null: false
    t.integer "role", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id", "user_id"], name: "index_book_accesses_on_book_id_and_user_id", unique: true
    t.index ["book_id"], name: "index_book_accesses_on_book_id"
    t.index ["user_id"], name: "index_book_accesses_on_user_id"
  end

  create_table "books", force: :cascade do |t|
    t.string "uuid", null: false
    t.string "slug", null: false
    t.string "title", null: false
    t.text "description"
    t.integer "owner_id", null: false
    t.boolean "is_public", default: false
    t.datetime "last_edited_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["owner_id"], name: "index_books_on_owner_id"
    t.index ["slug"], name: "index_books_on_slug"
    t.index ["uuid"], name: "index_books_on_uuid", unique: true
  end

# Could not dump table "books_fts" because of following StandardError
#   Unknown type '' for column 'id'


# Could not dump table "books_fts_config" because of following StandardError
#   Unknown type '' for column 'k'


  create_table "books_fts_data", force: :cascade do |t|
    t.binary "block"
  end

  create_table "books_fts_docsize", force: :cascade do |t|
    t.binary "sz"
  end

# Could not dump table "books_fts_idx" because of following StandardError
#   Unknown type '' for column 'segid'


  create_table "chapter_search_indices", force: :cascade do |t|
    t.integer "chapter_id", null: false
    t.integer "book_id", null: false
    t.text "content", null: false
    t.datetime "indexed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id"], name: "index_chapter_search_indices_on_book_id"
    t.index ["chapter_id"], name: "index_chapter_search_indices_on_chapter_id"
  end

  create_table "chapters", force: :cascade do |t|
    t.integer "book_id", null: false
    t.string "title", null: false
    t.integer "position", null: false
    t.string "filename", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "version", default: 1, null: false
    t.index ["book_id", "filename"], name: "index_chapters_on_book_id_and_filename", unique: true
    t.index ["book_id", "position"], name: "index_chapters_on_book_id_and_position", unique: true
    t.index ["book_id"], name: "index_chapters_on_book_id"
  end

# Could not dump table "chapters_fts" because of following StandardError
#   Unknown type '' for column 'id'


# Could not dump table "chapters_fts_config" because of following StandardError
#   Unknown type '' for column 'k'


  create_table "chapters_fts_data", force: :cascade do |t|
    t.binary "block"
  end

  create_table "chapters_fts_docsize", force: :cascade do |t|
    t.binary "sz"
  end

# Could not dump table "chapters_fts_idx" because of following StandardError
#   Unknown type '' for column 'segid'


  create_table "export_templates", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.integer "format", default: 0, null: false
    t.text "settings"
    t.boolean "is_default", default: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "format", "is_default"], name: "index_export_templates_on_user_id_and_format_and_is_default"
    t.index ["user_id", "name"], name: "index_export_templates_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_export_templates_on_user_id"
  end

  create_table "exports", force: :cascade do |t|
    t.integer "book_id", null: false
    t.integer "user_id", null: false
    t.integer "export_template_id"
    t.integer "format", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.integer "progress", default: 0
    t.text "settings"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.text "error_message"
    t.string "file_path"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id", "created_at"], name: "index_exports_on_book_id_and_created_at"
    t.index ["book_id"], name: "index_exports_on_book_id"
    t.index ["export_template_id"], name: "index_exports_on_export_template_id"
    t.index ["status"], name: "index_exports_on_status"
    t.index ["user_id", "created_at"], name: "index_exports_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_exports_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at"
    t.datetime "last_sign_in_at"
    t.string "current_sign_in_ip"
    t.string "last_sign_in_ip"
    t.string "username", null: false
    t.boolean "is_admin", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "book_accesses", "books"
  add_foreign_key "book_accesses", "users"
  add_foreign_key "books", "users", column: "owner_id"
  add_foreign_key "chapter_search_indices", "books"
  add_foreign_key "chapter_search_indices", "chapters"
  add_foreign_key "chapters", "books"
  add_foreign_key "export_templates", "users"
  add_foreign_key "exports", "books"
  add_foreign_key "exports", "export_templates"
  add_foreign_key "exports", "users"
end
