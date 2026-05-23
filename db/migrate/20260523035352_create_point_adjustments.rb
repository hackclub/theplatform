class CreatePointAdjustments < ActiveRecord::Migration[8.1]
  def change
    create_table :point_adjustments do |t|
      t.references :team, null: false, foreign_key: true
      t.integer :amount
      t.text :reason
      t.references :admin_user, null: false, foreign_key: { to_table: :users }

      t.timestamps
    end
  end
end
