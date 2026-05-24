class AddRateLimitIndexToSubmissions < ActiveRecord::Migration[8.1]
  def change
    # Remove duplicate pending submissions before enforcing the unique index,
    # keeping the lowest ID per (user_id, epoch_second).
    execute <<~SQL
      DELETE FROM submissions
      WHERE status = 0
        AND id NOT IN (
          SELECT MIN(id)
          FROM submissions
          WHERE status = 0
          GROUP BY user_id, (EXTRACT(epoch FROM created_at)::integer)
        )
    SQL

    add_index :submissions,
      "user_id, ((EXTRACT(epoch FROM created_at))::integer)",
      name: "index_submissions_on_user_rate_limit",
      unique: true,
      where: "status = 0"
  end
end
