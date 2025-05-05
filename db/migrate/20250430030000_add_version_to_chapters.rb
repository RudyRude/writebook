class AddVersionToChapters < ActiveRecord::Migration[7.2]
  def change
    add_column :chapters, :version, :integer, default: 1, null: false
  end
end