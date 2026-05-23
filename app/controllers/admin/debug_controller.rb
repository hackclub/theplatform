class Admin::DebugController < Admin::BaseController
  def index
    setting = GameSetting.instance
    @setting = setting
    @team_statuses = Team.includes(:users, :check_ins).order(:number).map do |team|
      deadline = team.check_in_deadline
      minutes  = team.minutes_until_check_in_deadline
      sent     = {}

      if deadline
        CheckInReminderJob::THRESHOLDS.each do |t|
          sent[t] = Rails.cache.exist?("checkin_reminder:#{team.id}:#{deadline.to_i}:#{t}")
        end
        sent[:blocked]        = Rails.cache.exist?("checkin_reminder:#{team.id}:#{deadline.to_i}:blocked")
        sent[:blocked_repeat] = Rails.cache.exist?("checkin_blocked_repeat:#{team.id}:#{(Time.current.to_i / CheckInReminderJob::BLOCKED_REPEAT_INTERVAL.to_i).floor}")
      end

      {
        team:     team,
        deadline: deadline,
        minutes:  minutes,
        blocked:  team.check_in_required?,
        sent:     sent,
        last_check_in: team.check_ins.where(mock: false).order(:created_at).last
      }
    end
  end

  def mock_check_in
    team = Team.find(params[:team_id])
    check_in = TeamCheckIn.new(team: team, user: current_user, mock: true)
    check_in.image.attach(params[:image]) if params[:image].present?

    if check_in.save
      redirect_to admin_debug_index_path, notice: "Mock check-in submitted for #{team.name}."
    else
      redirect_to admin_debug_index_path, alert: "Failed: #{check_in.errors.full_messages.to_sentence}"
    end
  end

  def clear_reminder_cache
    team     = Team.find(params[:team_id])
    deadline = team.check_in_deadline

    if deadline
      CheckInReminderJob::THRESHOLDS.each do |t|
        Rails.cache.delete("checkin_reminder:#{team.id}:#{deadline.to_i}:#{t}")
      end
      Rails.cache.delete("checkin_reminder:#{team.id}:#{deadline.to_i}:blocked")
    end

    bucket = (Time.current.to_i / CheckInReminderJob::BLOCKED_REPEAT_INTERVAL.to_i).floor
    Rails.cache.delete("checkin_blocked_repeat:#{team.id}:#{bucket}")

    redirect_to admin_debug_index_path, notice: "Reminder cache cleared for #{team.name}. Next job run will re-send."
  end

  def trigger_reminders
    CheckInReminderJob.perform_now
    redirect_to admin_debug_index_path, notice: "CheckInReminderJob ran — check Slack for any messages sent."
  end
end
