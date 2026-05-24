class AddRateLimitIndexToSubmissions < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      CREATE UNIQUE INDEX index_submissions_on_user_rate_limit
      ON submissions (user_id, CAST(EXTRACT(EPOCH FROM created_at) AS INTEGER));
    SQL
  end

  def down
    remove_index :submissions, name: "index_submissions_on_user_rate_limit"
  end
end
