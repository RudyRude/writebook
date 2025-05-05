class CreateChapters < ActiveRecord::Migration[7.2]
  def change
    create_table :chapters do |t|
      t.references :book, null: false, foreign_key: true
      t.string :title, null: false
      t.integer :position, null: false
      t.string :filename, null: false

      t.timestamps
    end
    
    add_index :chapters, [:book_id, :position], unique: true
    add_index :chapters, [:book_id, :filename], unique: true
  end
end
