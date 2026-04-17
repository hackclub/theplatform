class CreateSubmissions < ActiveRecord::Migration[8.1]
  def change
    create_table :submissions do |t|
      t.references :zone,            null: false, foreign_key: { on_delete: :cascade }
      t.references :user,            null: false, foreign_key: { on_delete: :nullify }
      t.references :team,            null: false, foreign_key: { on_delete: :nullify }
      t.integer    :status,          null: false, default: 0
      t.text       :rejection_reason
      t.datetime   :reviewed_at
      t.references :reviewed_by_user, foreign_key: { to_table: :users, on_delete: :nullify }, null: true
      t.timestamps
    end

    add_index :submissions, [ :zone_id, :team_id ], unique: true,
              where: "status = 0", name: "index_submissions_unique_pending_per_team_zone"
  end
end
