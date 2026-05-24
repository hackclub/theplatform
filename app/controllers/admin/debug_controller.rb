class Admin::DebugController < Admin::BaseController
  def index
    setting = GameSetting.instance
    @setting = setting
    @live_event_challenges = Challenge.live_events.order(:title)
    @mock_live_challenge_id = session[:mock_live_challenge_id]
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

  def set_debug_check_in
    session[:debug_check_in_minutes] = params[:minutes].to_i
    redirect_to admin_debug_index_path, notice: "Mock check-in mode active: #{params[:minutes]} minutes until deadline."
  end

  def clear_debug_check_in
    session.delete(:debug_check_in_minutes)
    redirect_to admin_debug_index_path, notice: "Mock check-in mode cleared."
  end

  def set_mock_live_event
    session[:mock_live_challenge_id] = params[:challenge_id].to_i
    challenge = Challenge.find_by(id: session[:mock_live_challenge_id])
    redirect_to admin_debug_index_path, notice: "Mocking \"#{challenge&.title}\" as a running live event."
  end

  def clear_mock_live_event
    session.delete(:mock_live_challenge_id)
    redirect_to admin_debug_index_path, notice: "Mock live event cleared."
  end

  def trigger_reminders
    CheckInReminderJob.perform_now
    redirect_to admin_debug_index_path, notice: "CheckInReminderJob ran — check Slack for any messages sent."
  end

  def test_r2_upload
    signed_id = params.dig(:r2_test, :media).presence
    return redirect_to admin_debug_index_path, alert: "No file received — direct upload may have failed." unless signed_id

    blob = ActiveStorage::Blob.find_signed(signed_id)
    return redirect_to admin_debug_index_path, alert: "Could not find blob — invalid signed ID." unless blob

    details = "#{blob.filename} · #{blob.content_type} · #{ActiveSupport::NumberHelper.number_to_human_size(blob.byte_size)}"
    in_storage = ActiveStorage::Blob.service.exist?(blob.key)

    if in_storage
      blob.purge
      redirect_to admin_debug_index_path, notice: "R2 upload OK — #{details}. Blob purged."
    else
      blob.destroy
      redirect_to admin_debug_index_path, alert: "Upload did not reach R2 — file not found in storage (CORS may not be configured). #{details}"
    end
  rescue ActiveSupport::MessageVerifier::InvalidSignature
    redirect_to admin_debug_index_path, alert: "Invalid signed ID — upload did not reach R2."
  end

  def send_test_reminder
    unless current_user.slack_id.present?
      return redirect_to admin_debug_index_path, alert: "Your account has no Slack ID — can't send a DM."
    end

    team_name = params[:team_name].presence || current_user.team&.name || "Your Team"
    kind      = params[:kind]

    message = case kind
    when "20min"   then CheckInReminderJob.approaching_message(team_name, 20)
    when "10min"   then CheckInReminderJob.approaching_message(team_name, 10)
    when "5min"    then CheckInReminderJob.approaching_message(team_name, 5)
    when "blocked" then CheckInReminderJob.blocked_message(team_name)
    else return redirect_to admin_debug_index_path, alert: "Unknown reminder type."
    end

    client = Slack::Web::Client.new
    client.chat_postMessage(channel: current_user.slack_id, text: message)
    redirect_to admin_debug_index_path, notice: "Test \"#{kind}\" reminder sent to you on Slack."
  rescue Slack::Web::Api::Errors::SlackError => e
    redirect_to admin_debug_index_path, alert: "Slack error: #{e.message}"
  end
end
