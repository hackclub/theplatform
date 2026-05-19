class GcalNotificationJob < ApplicationJob
  def perform
    events = GoogleCalendarService.events_for_date

    events.each do |e|
      dt = e.start_time - 30.minutes

      if dt.beginning_of_minute == Time.now.beginning_of_minute
        User.all.each do |user|
          Notification.create!(user:, notifiable: nil, message: "*#{e.title}* is starting in 30 minutes #{"at #{e.location}" if e.location.present?}!#{"\n>#{e.description}" if e.description.present?}")
        end
      end
    end
  end
end
