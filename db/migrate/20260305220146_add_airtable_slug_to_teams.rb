class AddAirtableSlugToTeams < ActiveRecord::Migration[8.1]
  def change
    add_column :teams, :airtag_slug, :string
  end
end
