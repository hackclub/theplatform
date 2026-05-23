# == Schema Information
#
# Table name: point_adjustments
# Database name: primary
#
#  id            :bigint           not null, primary key
#  amount        :integer          not null
#  reason        :text             not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  admin_user_id :bigint           not null
#  team_id       :bigint           not null
#
# Indexes
#
#  index_point_adjustments_on_admin_user_id  (admin_user_id)
#  index_point_adjustments_on_team_id        (team_id)
#
# Foreign Keys
#
#  fk_rails_...  (admin_user_id => users.id)
#  fk_rails_...  (team_id => teams.id)
#
class PointAdjustment < ApplicationRecord
  belongs_to :team
  belongs_to :admin_user, class_name: "User"

  validates :amount, presence: true, numericality: { other_than: 0 }
  validates :reason, presence: true
end
