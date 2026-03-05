class AddImportFieldsToZones < ActiveRecord::Migration[8.1]
  def up
    add_column :zones, :name, :string
    add_column :zones, :external_id, :string
    add_index :zones, :external_id, unique: true

    change_column_null :zones, :challenge_id, true
    remove_foreign_key :zones, :challenges
    add_foreign_key :zones, :challenges, on_delete: :nullify
  end

  def down
    remove_index :zones, :external_id
    remove_column :zones, :name
    remove_column :zones, :external_id

    change_column_null :zones, :challenge_id, false
    remove_foreign_key :zones, :challenges
    add_foreign_key :zones, :challenges
  end
end
