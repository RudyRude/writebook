class CreateBooks < ActiveRecord::Migration[7.2]
  def change
    create_table :books do |t|
      t.string :uuid, null: false
      t.string :slug, null: false
      t.string :title, null: false
      t.text :description
      t.references :owner, null: false, foreign_key: { to_table: :users }
      t.boolean :is_public, default: false
      t.datetime :last_edited_at

      t.timestamps
    end
    add_index :books, :uuid, unique: true
    add_index :books, :slug
  end
end
