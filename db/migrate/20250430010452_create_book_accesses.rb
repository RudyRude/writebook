class CreateBookAccesses < ActiveRecord::Migration[7.2]
  def change
    create_table :book_accesses do |t|
      t.references :book, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.integer :role, null: false, default: 0

      t.timestamps
    end
    
    add_index :book_accesses, [:book_id, :user_id], unique: true
  end
end
