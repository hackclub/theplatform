class CreateZones < ActiveRecord::Migration[8.1]
  def change
    create_table :zones do |t|
      t.references :challenge, null: false, foreign_key: true, index: { unique: true }
      t.string :coordinates

      t.timestamps
    end
  end
end
