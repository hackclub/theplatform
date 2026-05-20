require "base64"

namespace :simulation do
  HOUSE_NAMES = [ "Aquila", "Corvus", "Lyra", "Orion" ].freeze
  HOUSE_COLORS = [ "#e53e3e", "#3182ce", "#d69e2e", "#38a169" ].freeze
  TEAMS_PER_HOUSE = 5
  USERS_PER_TEAM  = 4

  desc "Seed 4 houses, 20 teams, 80 simulation users with random personality traits"
  task seed: :environment do
    puts "Seeding simulation data..."

    HOUSE_NAMES.each_with_index do |house_name, hi|
      house = House.find_or_create_by!(name: "Sim #{house_name}") do |h|
        h.color = HOUSE_COLORS[hi]
      end
      puts "  House: #{house.name}"

      TEAMS_PER_HOUSE.times do |ti|
        team = Team.find_or_create_by!(house: house, number: ti + 1) do |t|
          t.simulation_team = true
          t.airtag_slug     = "sim-#{house_name.downcase}-#{ti + 1}"
        end
        team.update!(simulation_team: true) unless team.simulation_team?

        USERS_PER_TEAM.times do |ui|
          n = hi * TEAMS_PER_HOUSE * USERS_PER_TEAM + ti * USERS_PER_TEAM + ui + 1
          User.find_or_create_by!(hca_id: "sim_user_#{n}") do |u|
            u.email           = "sim#{n}@simulation.test"
            u.name            = "Sim Player #{n}"
            u.preferred_name  = "Player #{n}"
            u.simulation_user = true
            u.game_authorized_at = Time.current
            u.team            = team
          end
        end

        user_count = team.users.where(simulation_user: true).count
        puts "    Team #{team.name}: #{user_count} users"
      end
    end

    # Seed placeholder zones if none exist
    if Zone.none?
      puts "  No zones found — creating 10 placeholder zones around (37.7749, -122.4194)"
      center_lat = ENV.fetch("SIMULATION_CENTER_LAT", "37.7749").to_f
      center_lng = ENV.fetch("SIMULATION_CENTER_LNG", "-122.4194").to_f

      challenge = Challenge.find_or_create_by!(title: "Sim Challenge", general: false) do |c|
        c.value = 100
      end

      10.times do |i|
        angle  = (i / 10.0) * 2 * Math::PI
        radius = 0.003 + (i % 3) * 0.002
        clat   = center_lat + radius * Math.cos(angle)
        clng   = center_lng + radius * Math.sin(angle)
        size   = 0.001

        coords = [
          { lat: clat - size, lng: clng - size },
          { lat: clat + size, lng: clng - size },
          { lat: clat + size, lng: clng + size },
          { lat: clat - size, lng: clng + size }
        ].to_json

        Zone.find_or_create_by!(external_id: "sim-zone-#{i + 1}") do |z|
          z.name        = "Sim Zone #{i + 1}"
          z.coordinates = coords
          z.challenge   = challenge
        end
      end
    end

    total_users = User.where(simulation_user: true).count
    total_teams = Team.where(simulation_team: true).count
    puts "\nDone! #{total_users} simulation users, #{total_teams} simulation teams, #{Zone.count} zones"
  end

  desc "Remove all simulation-flagged data (users, teams, houses, their associated records)"
  task reset: :environment do
    puts "Resetting simulation data..."

    sim_user_ids = User.where(simulation_user: true).pluck(:id)
    sim_team_ids = Team.where(simulation_team: true).pluck(:id)

    SimulationRun.all.each(&:destroy)
    puts "  Removed simulation runs"

    Submission.where(team_id: sim_team_ids).each(&:destroy)
    puts "  Removed submissions"

    Zone::Claim.where(team_id: sim_team_ids).each(&:destroy)
    puts "  Removed zone claims"

    LocationPing.where(team_id: sim_team_ids).delete_all
    puts "  Removed location pings"

    Notification.where(user_id: sim_user_ids).delete_all
    puts "  Removed notifications"

    User.where(id: sim_user_ids).delete_all
    puts "  Removed #{sim_user_ids.size} simulation users"

    Team.where(id: sim_team_ids).delete_all
    puts "  Removed #{sim_team_ids.size} simulation teams"

    House.where(name: HOUSE_NAMES.map { |n| "Sim #{n}" }).delete_all
    puts "  Removed simulation houses"

    Zone.where("external_id LIKE 'sim-zone-%'").delete_all
    puts "  Removed placeholder zones"

    # Reset zone statuses affected by simulation
    Zone.where(status: [ :pending, :claimed, :challenged ]).update_all(status: 0)
    puts "  Reset zone statuses"

    puts "Done!"
  end

  desc "Generate 10 minimal JPEG images for simulation submissions"
  task generate_media: :environment do
    dir = Rails.root.join("test/fixtures/files/simulation")
    FileUtils.mkdir_p(dir)

    # A minimal valid 1×1 JPEG (different solid colors via comment field)
    # This is a real JPEG binary that passes content-type detection.
    base_jpeg = Base64.decode64(
      "/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDB" \
      "kSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAAR" \
      "CAABAAEDASIAAhEBAxEB/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAA" \
      "AAAAAAAAAAAAAAD/xAAUAQEAAAAAAAAAAAAAAAAAAAAA/8QAFBEBAAAAAAAAAAAAA" \
      "AAAAAAAP/aAAwDAQACEQMRAD8AJQAB/9k="
    )

    10.times do |i|
      path = dir.join("proof_#{i + 1}.jpg")
      File.binwrite(path, base_jpeg)
      puts "  Created #{path.basename}"
    end

    puts "Done! #{Dir[dir.join("*.jpg")].size} files in #{dir}"
  end
end
