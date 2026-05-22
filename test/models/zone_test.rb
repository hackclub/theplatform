# == Schema Information
#
# Table name: zones
# Database name: primary
#
#  id             :bigint           not null, primary key
#  coordinates    :string
#  last_synced_at :datetime
#  name           :string
#  status         :integer          default("unclaimed"), not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  challenge_id   :bigint
#  external_id    :string
#
# Indexes
#
#  index_zones_on_challenge_id  (challenge_id)
#  index_zones_on_external_id   (external_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (challenge_id => challenges.id) ON DELETE => nullify
#
require "test_helper"

class ZoneTest < ActiveSupport::TestCase
  # ── point_in_polygon? ────────────────────────────────────────────────────
  # Rectangle: SW(40.757,-73.987) NW(40.760,-73.987) NE(40.760,-73.984) SE(40.757,-73.984)
  # The polygon in times_square_zone fixture uses these exact corners.

  TIMES_SQUARE_COORDS = JSON.parse(
    '[{"lat":40.760,"lng":-73.987},{"lat":40.760,"lng":-73.984},{"lat":40.757,"lng":-73.984},{"lat":40.757,"lng":-73.987}]'
  )

  test "point_in_polygon? returns true for a point inside the polygon" do
    assert Zone.point_in_polygon?(40.758, -73.985, TIMES_SQUARE_COORDS)
  end

  test "point_in_polygon? returns false for a point clearly outside the polygon" do
    assert_not Zone.point_in_polygon?(40.755, -73.985, TIMES_SQUARE_COORDS)
  end

  test "point_in_polygon? returns false for a point north of the polygon" do
    assert_not Zone.point_in_polygon?(40.762, -73.985, TIMES_SQUARE_COORDS)
  end

  test "point_in_polygon? returns false for a point east of the polygon" do
    assert_not Zone.point_in_polygon?(40.758, -73.982, TIMES_SQUARE_COORDS)
  end

  test "point_in_polygon? returns false for an empty coordinate array" do
    assert_not Zone.point_in_polygon?(40.758, -73.985, [])
  end

  test "point_in_polygon? returns false for a single-point polygon" do
    assert_not Zone.point_in_polygon?(40.758, -73.985, [ { "lat" => 40.758, "lng" => -73.985 } ])
  end

  test "point_in_polygon? works with a triangle polygon" do
    triangle = [
      { "lat" => 40.760, "lng" => -73.986 },
      { "lat" => 40.757, "lng" => -73.989 },
      { "lat" => 40.757, "lng" => -73.983 }
    ]
    assert Zone.point_in_polygon?(40.758, -73.986, triangle)
    assert_not Zone.point_in_polygon?(40.756, -73.986, triangle)
  end

  # ── effective_points_per_hour ─────────────────────────────────────────────

  test "effective_points_per_hour at index 0 equals full challenge value" do
    zone = zones(:claimed_zone)  # challenge value = 100
    assert_equal 100, zone.effective_points_per_hour(claim_index: 0)
  end

  test "effective_points_per_hour at index 1 is 80% of challenge value" do
    zone = zones(:claimed_zone)  # value 100 → 100 * 0.8^1 = 80
    assert_equal 80, zone.effective_points_per_hour(claim_index: 1)
  end

  test "effective_points_per_hour at index 2 is 64% of challenge value" do
    zone = zones(:claimed_zone)  # value 100 → (100 * 0.8^2).to_i = 64
    assert_equal 64, zone.effective_points_per_hour(claim_index: 2)
  end

  test "effective_points_per_hour truncates to integer (no rounding up)" do
    # Use a challenge worth 10 pts: 10 * 0.8^1 = 8.0 → 8
    zone = zones(:central_park_zone)  # zone_challenge_easy, value: 10
    assert_equal 8, zone.effective_points_per_hour(claim_index: 1)
  end

  # ── from_location_ping ────────────────────────────────────────────────────

  test "from_location_ping finds the zone containing the ping's coordinates" do
    ping = location_pings(:airtag_inside_times_square)
    found = Zone.from_location_ping(ping)
    assert_equal zones(:times_square_zone), found
  end

  test "from_location_ping returns nil when no zone contains the ping" do
    ping = location_pings(:airtag_outside_zone)
    # lat=40.755 is outside the Times Square polygon
    result = Zone.from_location_ping(ping)
    assert_nil result
  end

  # ── Status enum ──────────────────────────────────────────────────────────

  test "zone status defaults to unclaimed (0)" do
    zone = Zone.new(coordinates: "[]")
    assert zone.unclaimed?
  end

  test "zone can be set to pending" do
    zone = zones(:pending_zone)
    assert zone.pending?
  end

  test "zone can be set to claimed" do
    zone = zones(:claimed_zone)
    assert zone.claimed?
  end

  test "zone can be set to challenged" do
    zone = zones(:challenged_zone)
    assert zone.challenged?
  end

  # ── Validations ───────────────────────────────────────────────────────────

  test "coordinates must be present" do
    zone = Zone.new(name: "No Coords", coordinates: nil)
    assert_not zone.valid?
    assert_includes zone.errors[:coordinates], "can't be blank"
  end

  test "zone is valid with coordinates" do
    zone = Zone.new(name: "Valid Zone", coordinates: '[{"lat":40.0,"lng":-74.0}]')
    assert zone.valid?
  end

  # ── pending_teams ─────────────────────────────────────────────────────────

  test "pending_teams returns teams with pending submissions for that zone" do
    zone = zones(:pending_zone)
    pending = zone.pending_teams
    assert_includes pending, teams(:red_team_1)
  end

  test "pending_teams is empty for a zone with no pending submissions" do
    zone = zones(:times_square_zone)
    assert_empty zone.pending_teams
  end
end
