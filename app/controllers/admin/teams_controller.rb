class Admin::TeamsController < Admin::BaseController
  def index
    airtable_users = AirtableUser.all.select { |u| u.team.present? && u.number.present? }
    members_by_team = airtable_users.group_by { |u| "#{u.team} #{u.number}" }
    team_names = members_by_team.keys.sort_by { |t| color, num = t.split(" "); [ color, num.to_i ] }

    local_users_by_email = User.all.index_by(&:email)
    active_challenges = Challenge.where.not(status: :unclaimed).group_by(&:team)

    @team_data = team_names.map do |team_name|
      team_challenges = active_challenges[team_name] || []
      {
        name: team_name,
        members: members_by_team[team_name].map { |u|
          {
            name: local_users_by_email[u.email]&.name || u.name.presence || u.email,
            role: u.role
          }
        },
        pending: team_challenges.select(&:pending?),
        claimed: team_challenges.select(&:claimed?)
      }
    end
  rescue => e
    Rails.logger.error "Failed to load teams from Airtable: #{e.message}"
    @team_data = []
  end
end
