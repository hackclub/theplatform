# == Schema Information
#
# Table name: houses
# Database name: primary
#
#  id               :bigint           not null, primary key
#  color            :string
#  last_synced_at   :datetime
#  name             :string           not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  head_of_house_id :bigint
#
# Indexes
#
#  index_houses_on_head_of_house_id  (head_of_house_id)
#  index_houses_on_name              (name) UNIQUE
#
require "test_helper"

class HouseTest < ActiveSupport::TestCase
  # ── Validations ───────────────────────────────────────────────────────────

  test "name must be present" do
    house = House.new(name: "")
    assert_not house.valid?
    assert_includes house.errors[:name], "can't be blank"
  end

  test "name must be unique" do
    house = House.new(name: "Red")
    assert_not house.valid?
    assert_includes house.errors[:name], "has already been taken"
  end

  test "head_of_house must be an admin when set" do
    house = House.new(name: "Yellow", head_of_house: users(:member_alice))
    assert_not house.valid?
    assert_includes house.errors[:head_of_house], "must be an admin"
  end

  test "head_of_house can be nil" do
    house = House.new(name: "Yellow", head_of_house: nil)
    assert house.valid?
  end

  test "head_of_house can be an admin user" do
    house = House.new(name: "Purple", head_of_house: users(:admin_user))
    assert house.valid?
  end

  # ── Points ────────────────────────────────────────────────────────────────

  test "points returns sum of all team points" do
    house = houses(:red_house)
    expected = house.teams.sum(&:points)
    assert_equal expected, house.points
  end

  test "house with no teams has zero points" do
    house = House.create!(name: "Empty House")
    assert_equal 0, house.points
  end

  # ── Associations ─────────────────────────────────────────────────────────

  test "house has many teams" do
    house = houses(:red_house)
    assert_includes house.teams, teams(:red_team_1)
    assert_includes house.teams, teams(:red_team_2)
  end

  test "house has many users through teams" do
    house = houses(:red_house)
    assert_includes house.users, users(:member_alice)
    assert_includes house.users, users(:member_bob)
  end

  test "destroying a house destroys its teams" do
    house = House.create!(name: "Temp House")
    Team.create!(house: house, number: 1)
    assert_difference "Team.count", -1 do
      house.destroy!
    end
  end
end
