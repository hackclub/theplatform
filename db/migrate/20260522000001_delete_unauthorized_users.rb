class DeleteUnauthorizedUsers < ActiveRecord::Migration[8.0]
  def up
    unauthorized_ids = User
      .where(game_authorized_at: nil)
      .where.not(email: AllowedEmail.select(:email))
      .pluck(:id)

    User.where(id: unauthorized_ids).destroy_all
  end

  def down
    # Irreversible: deleted users cannot be recovered
  end
end
