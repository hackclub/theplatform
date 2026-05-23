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
class House < ApplicationRecord
  has_paper_trail
  belongs_to :head_of_house, class_name: "User", optional: true
  has_many :teams, dependent: :destroy
  has_many :users, through: :teams

  validates :name, presence: true, uniqueness: true
  validate :head_of_house_must_be_admin

  def points
    teams.sum(&:points)
  end

  private

  def head_of_house_must_be_admin
    return if head_of_house.nil? || head_of_house.admin?

    errors.add(:head_of_house, "must be an admin")
  end

end
