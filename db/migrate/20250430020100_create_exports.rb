class CreateExports < ActiveRecord::Migration[7.2]
  def change
    create_table :exports do |t|
      t.references :book, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.references :export_template, foreign_key: true
      t.integer :format, null: false, default: 0
      t.integer :status, null: false, default: 0
      t.integer :progress, default: 0
      t.text :settings
      t.datetime :started_at
      t.datetime :completed_at
      t.text :error_message
      t.string :file_path

      t.timestamps
    end

    add_index :exports, [:user_id, :created_at]
    add_index :exports, [:book_id, :created_at]
    add_index :exports, :status
  end
end