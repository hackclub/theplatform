# == Schema Information
#
# Table name: airtag_api_logs
# Database name: primary
#
#  id             :bigint           not null, primary key
#  fetched_at     :datetime         not null
#  location_count :integer          default(0), not null
#  response_body  :text
#  slug           :string
#  success        :boolean          default(TRUE), not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#
# Indexes
#
#  index_airtag_api_logs_on_fetched_at  (fetched_at)
#
class AirtagApiLog < ApplicationRecord
end
