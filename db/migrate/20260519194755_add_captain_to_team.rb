class AddCaptainToTeam < ActiveRecord::Migration[8.1]
  def change
    add_reference :teams, :captain
  end
end
