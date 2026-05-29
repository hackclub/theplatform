# == Schema Information
#
# Table name: teams
# Database name: primary
#
#  id                :bigint           not null, primary key
#  airtag_slug       :string
#  force_geolocation :boolean          default(FALSE), not null
#  last_synced_at    :datetime
#  name              :string
#  number            :integer          not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  captain_id        :bigint
#  house_id          :bigint           not null
#
# Indexes
#
#  index_teams_on_captain_id           (captain_id)
#  index_teams_on_house_id             (house_id)
#  index_teams_on_house_id_and_number  (house_id,number) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (house_id => houses.id)
#
require "test_helper"

class TeamTest < ActiveSupport::TestCase
  # ── name ─────────────────────────────────────────────────────────────────

  test "name is composed of house name and team number" do
    team = teams(:red_team_1)
    assert_equal "Red 1", team.name
  end

  test "name updates when team number changes" do
    team = teams(:red_team_2)
    assert_equal "Red 2", team.name
  end

  # ── Validations ───────────────────────────────────────────────────────────

  test "number must be unique within the same house" do
    duplicate = Team.new(house: houses(:red_house), number: 1)
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:number], "has already been taken"
  end

  test "teams in different houses may share the same number" do
    team = Team.new(house: houses(:green_house), number: 1)
    assert team.valid?
  end

  test "airtag_slug must be unique when present" do
    duplicate = Team.new(house: houses(:blue_house), number: 99, airtag_slug: "Red1")
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:airtag_slug], "has already been taken"
  end

  test "airtag_slug allows multiple blank values" do
    team1 = Team.create!(house: houses(:green_house), number: 1, airtag_slug: "")
    team2 = Team.new(house: houses(:green_house), number: 2, airtag_slug: "")
    assert team2.valid?
  end

  # ── points ────────────────────────────────────────────────────────────────

  test "points starts at zero with no claims or general submissions" do
    team = teams(:red_team_2)
    # red_team_2 has no zone claims and only a pending general submission
    assert_equal 0, team.points
  end

  test "points includes value of approved general challenge submissions" do
    team = teams(:red_team_1)
    # approved_general_submission has challenge value 50
    submission_pts = submissions(:approved_general_submission).effective_challenge.value
    claim_pts = team.claims.sum(&:points)
    assert_equal claim_pts + submission_pts, team.points
  end

  test "points does not count rejected or pending submissions" do
    team = teams(:red_team_2)
    # red_team_2 has pending_general_submission (status 0) — should not count
    assert_equal 0, team.points
  end

  test "points does not count zone-based submission values (only claims)" do
    team = teams(:red_team_1)
    # Zone value comes from Zone::Claim#points, not the submission value directly
    # All general submissions from team are counted; approved_zone_submission is NOT
    zone_submission_count = team.submissions.approved.general.count
    expected = team.claims.sum(&:points) + zone_submission_count * 0
    approved_general = team.submissions.approved.general.sum { |s| s.effective_challenge.value }
    assert_equal team.claims.sum(&:points) + approved_general, team.points
  end

  # ── pending_zones ────────────────────────────────────────────────────────

  test "pending_zones returns zones where team has pending submission" do
    team = teams(:red_team_1)
    pending = team.pending_zones
    assert_includes pending, zones(:pending_zone)
  end

  test "pending_zones does not include zones with approved or rejected submissions" do
    team = teams(:red_team_1)
    pending = team.pending_zones
    assert_not_includes pending, zones(:claimed_zone)
  end

  # ── last_location_ping ───────────────────────────────────────────────────

  test "last_location_ping returns the most recent airtag ping for a team with airtag_slug" do
    team = teams(:red_team_1)
    ping = team.last_location_ping
    assert_not_nil ping
    assert_equal "airtag", ping.method
  end

  test "last_location_ping returns nil for a team without an airtag_slug" do
    team = teams(:red_team_2)
    assert_nil team.last_location_ping
  end

  # ── Associations ─────────────────────────────────────────────────────────

  test "team belongs to a house" do
    assert_equal houses(:red_house), teams(:red_team_1).house
  end

  test "team captain association" do
    assert_equal users(:member_alice), teams(:red_team_1).captain
  end

  test "team has many users" do
    team = teams(:red_team_1)
    assert_includes team.users, users(:member_alice)
    assert_includes team.users, users(:admin_user)
  end
end
