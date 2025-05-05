class CreateExportTemplates < ActiveRecord::Migration[7.2]
  def change
    create_table :export_templates do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :format, null: false, default: 0
      t.text :settings
      t.boolean :is_default, default: false
      t.text :description

      t.timestamps
    end

    add_index :export_templates, [:user_id, :name], unique: true
    add_index :export_templates, [:user_id, :format, :is_default]
  end
end