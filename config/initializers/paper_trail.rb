require "paper_trail"

# PaperTrail stores object_changes as YAML using Rails' safe_load. In Ruby 3.1+,
# safe_load requires explicit permitted classes. Without these, timestamps cause
# deserialization to silently fail and changeset returns {}.
Rails.application.config.after_initialize do
  additional = [ ActiveSupport::TimeWithZone, ActiveSupport::TimeZone, Time, Date, DateTime, BigDecimal, Symbol ]
  ActiveRecord.yaml_column_permitted_classes |= additional
end
