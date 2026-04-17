class Challenge < ApplicationRecord
  has_paper_trail

  has_rich_text :description

  has_many :zones, dependent: :nullify
  has_many :submissions

  scope :general,    -> { where(general: true) }
  scope :zone_based, -> { where(general: false) }

  validates :title, presence: true
  validates :points, numericality: { only_integer: true, greater_than: 0 }
end
