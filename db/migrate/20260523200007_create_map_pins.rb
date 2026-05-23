class CreateMapPins < ActiveRecord::Migration[8.1]
  def change
    create_table :map_pins do |t|
      t.string :title, null: false
      t.text :description
      t.decimal :latitude, precision: 10, scale: 7, null: false
      t.decimal :longitude, precision: 10, scale: 7, null: false
      t.references :created_by_user, null: false, foreign_key: { to_table: :users }
      t.timestamps
    end
  end
end
