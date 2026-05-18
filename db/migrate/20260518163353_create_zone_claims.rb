class CreateZoneClaims < ActiveRecord::Migration[8.1]
  def change
    create_table :zone_claims do |t|
      t.belongs_to :zone, null: false
      t.belongs_to :team, null: false
      t.belongs_to :submission, null: false
      t.belongs_to :stealing_claim

      t.timestamps
    end
  end
end
