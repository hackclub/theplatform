# == Schema Information
#
# Table name: location_pings
# Database name: primary
#
#  id         :bigint           not null, primary key
#  latitude   :decimal(10, 7)   not null
#  longitude  :decimal(10, 7)   not null
#  method     :string           default("airtag"), not null
#  pinged_at  :datetime         not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  team_id    :integer          not null
#  user_id    :bigint
#
# Indexes
#
#  index_location_pings_on_team_id                (team_id)
#  index_location_pings_on_team_id_and_pinged_at  (team_id,pinged_at) UNIQUE
#  index_location_pings_on_user_id                (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (team_id => teams.id)
#
require "test_helper"

class LocationPingTest < ActiveSupport::TestCase
  setup do
    @team = teams(:red_team_1)
    @user = users(:member_alice)
  end

  # ── Validations ───────────────────────────────────────────────────────────

  test "latitude must be present" do
    ping = LocationPing.new(team: @team, latitude: nil, longitude: -73.985, pinged_at: Time.current)
    assert_not ping.valid?
    assert_includes ping.errors[:latitude], "can't be blank"
  end

  test "longitude must be present" do
    ping = LocationPing.new(team: @team, latitude: 40.758, longitude: nil, pinged_at: Time.current)
    assert_not ping.valid?
    assert_includes ping.errors[:longitude], "can't be blank"
  end

  test "pinged_at must be present" do
    ping = LocationPing.new(team: @team, latitude: 40.758, longitude: -73.985, pinged_at: nil)
    assert_not ping.valid?
    assert_includes ping.errors[:pinged_at], "can't be blank"
  end

  test "team must be present" do
    ping = LocationPing.new(team: nil, latitude: 40.758, longitude: -73.985, pinged_at: Time.current)
    assert_not ping.valid?
  end

  test "valid ping saves successfully" do
    assert_difference "LocationPing.count", 1 do
      LocationPing.create!(
        team: @team,
        latitude: 40.758,
        longitude: -73.985,
        method: :airtag,
        pinged_at: 30.minutes.ago
      )
    end
  end

  # ── Unique constraint (team_id, pinged_at) ────────────────────────────────

  test "two pings for the same team at the same timestamp are rejected" do
    ts = 15.minutes.ago
    LocationPing.create!(team: @team, latitude: 40.758, longitude: -73.985, method: :airtag, pinged_at: ts)

    duplicate = LocationPing.new(team: @team, latitude: 40.760, longitude: -73.986, method: :browser, pinged_at: ts)
    assert_raises(ActiveRecord::RecordNotUnique) { duplicate.save!(validate: false) }
  end

  test "same timestamp is fine for different teams" do
    ts = 10.minutes.ago
    LocationPing.create!(team: @team, latitude: 40.758, longitude: -73.985, method: :airtag, pinged_at: ts)
    other = LocationPing.new(team: teams(:blue_team_1), latitude: 40.758, longitude: -73.985, method: :airtag, pinged_at: ts)
    assert_nothing_raised { other.save!(validate: false) }
  end

  # ── Method enum ───────────────────────────────────────────────────────────

  test "method defaults to airtag" do
    ping = LocationPing.new
    assert ping.airtag?
  end

  test "browser? is true for browser pings" do
    ping = location_pings(:browser_ping_near)
    assert ping.browser?
  end

  test "airtag? is true for airtag pings" do
    ping = location_pings(:airtag_inside_times_square)
    assert ping.airtag?
  end

  # ── far_from_team? ────────────────────────────────────────────────────────

  test "far_from_team? always returns false for airtag pings" do
    ping = location_pings(:airtag_inside_times_square)
    assert_not ping.far_from_team?
  end

  test "far_from_team? returns false when no prior airtag ping exists for the team" do
    # blue_team_2 has no airtag ping
    ts = 5.minutes.ago
    ping = LocationPing.create!(
      team: teams(:blue_team_2),
      user: users(:blue_member_2),
      latitude: 40.700,
      longitude: -73.980,
      method: :browser,
      pinged_at: ts
    )
    assert_not ping.far_from_team?
  end

  test "far_from_team? returns false when browser ping is close to airtag" do
    # Create an airtag ping in the past
    airtag_ts = 2.hours.ago
    LocationPing.create!(team: @team, latitude: 40.758, longitude: -73.985, method: :airtag, pinged_at: airtag_ts)

    # Create a browser ping close to the airtag (distance ≈ 0.001 < 0.01)
    browser_ts = 1.hour.ago
    browser_ping = LocationPing.create!(
      team: @team, user: @user,
      latitude: 40.759, longitude: -73.985,
      method: :browser, pinged_at: browser_ts
    )

    assert_not browser_ping.far_from_team?
  end

  test "far_from_team? returns true when browser ping is far from airtag (≥ 0.01 degrees)" do
    # Create an airtag ping in the past at Times Square area
    airtag_ts = 2.hours.ago
    LocationPing.create!(team: @team, latitude: 40.758, longitude: -73.985, method: :airtag, pinged_at: airtag_ts)

    # Create a browser ping 0.02 lat degrees away (>> 0.01 threshold)
    browser_ts = 1.hour.ago
    browser_ping = LocationPing.create!(
      team: @team, user: @user,
      latitude: 40.778, longitude: -73.985,
      method: :browser, pinged_at: browser_ts
    )

    assert browser_ping.far_from_team?
  end

  test "far_from_team? respects the WARNING_BROWSER_AIRTAG_DISTANCE constant of 0.01" do
    assert_equal 0.01, LocationPing::WARNING_BROWSER_AIRTAG_DISTANCE
  end

  test "far_from_team? only considers airtag pings before the browser ping's created_at" do
    # Use blue_team_2 which has NO existing fixture pings, so the only airtag
    # ping is the one we insert with a future pinged_at.
    clean_team = teams(:blue_team_2)
    clean_user = users(:blue_member_2)

    # Airtag ping with pinged_at in the future — should be ignored by far_from_team?
    airtag_ts = 1.hour.from_now
    LocationPing.create!(team: clean_team, latitude: 40.758, longitude: -73.985, method: :airtag, pinged_at: airtag_ts)

    browser_ping = LocationPing.create!(
      team: clean_team, user: clean_user,
      latitude: 40.778, longitude: -73.985,
      method: :browser, pinged_at: 30.minutes.ago
    )

    # browser_ping.created_at ≈ now; the airtag pinged_at is 1 hour from now.
    # The query `pinged_at <= created_at` finds nothing → returns false.
    assert_not browser_ping.far_from_team?
  end

  # ── Zone entry notification (AirTag pings) ────────────────────────────────

  test "entering a new zone with an airtag ping creates notifications for team members" do
    # First, create an airtag ping outside the Times Square zone
    outside_ts = 2.hours.ago
    LocationPing.create!(team: @team, latitude: 40.755, longitude: -73.985, method: :airtag, pinged_at: outside_ts)

    # Now create a ping inside the Times Square zone — should trigger zone entry notification
    team_size = @team.users.count
    assert_difference "Notification.count", team_size do
      LocationPing.create!(team: @team, latitude: 40.758, longitude: -73.985, method: :airtag, pinged_at: 1.hour.ago)
    end
  end

  test "re-entering the same zone does not re-notify" do
    # Two consecutive airtag pings inside the same zone
    LocationPing.create!(team: @team, latitude: 40.758, longitude: -73.985, method: :airtag, pinged_at: 2.hours.ago)

    assert_no_difference "Notification.count" do
      LocationPing.create!(team: @team, latitude: 40.758, longitude: -73.985, method: :airtag, pinged_at: 90.minutes.ago)
    end
  end

  test "airtag ping outside any zone does not create notifications" do
    # Two pings outside all zones — no zone transition → no notification
    LocationPing.create!(team: @team, latitude: 40.755, longitude: -73.985, method: :airtag, pinged_at: 2.hours.ago)

    assert_no_difference "Notification.count" do
      LocationPing.create!(team: @team, latitude: 40.754, longitude: -73.985, method: :airtag, pinged_at: 1.hour.ago)
    end
  end
end
