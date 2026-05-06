# == Schema Information
#
# Table name: houses
#
#  id             :bigint           not null, primary key
#  last_synced_at :datetime
#  name           :string           not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  airtable_id    :string
#
# Indexes
#
#  index_houses_on_airtable_id  (airtable_id) UNIQUE
#  index_houses_on_name         (name) UNIQUE
#
class House < ApplicationRecord
  has_paper_trail
  has_many :teams, dependent: :destroy
  has_many :users, through: :teams

  validates :name, presence: true, uniqueness: true

  def points
    teams.sum(&:points)
  end
end
