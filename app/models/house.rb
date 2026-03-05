class House < ApplicationRecord
  has_many :teams, dependent: :destroy
  has_many :users, through: :teams

  validates :name, presence: true, uniqueness: true

  def points
    teams.sum(&:points)
  end
end
