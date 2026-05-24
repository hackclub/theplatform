class AddRateLimitIndexToSubmissions < ActiveRecord::Migration[8.1]
  def change
    add_index :submissions,
      "user_id, ((EXTRACT(epoch FROM created_at))::integer)",
      name: "index_submissions_on_user_rate_limit",
      unique: true,
      where: "status = 0"
  end
end
