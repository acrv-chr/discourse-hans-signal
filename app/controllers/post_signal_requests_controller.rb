# frozen_string_literal: true

class PostSignalRequestsController < ::ApplicationController
  requires_plugin DiscourseHansSignal::PLUGIN_NAME
  before_action :ensure_logged_in

  def create
    raw_index = params[:index_value]
    unless raw_index.to_s.match?(/\A\d+\z/)
      return render_json_error("Index must be a whole number.", status: 422)
    end

    index_value = raw_index.to_i
    if index_value < 1 || index_value > SiteSetting.hans_signal_max_index
      return render_json_error(
        "Index must be between 1 and #{SiteSetting.hans_signal_max_index}.",
        status: 422,
      )
    end

    clean_emoji = params[:emoji].to_s.strip[0, 16].presence
    request_record = nil
    rate_limited = false

    current_user.with_lock do
      if PostSignalRequest.recently_requested?(user_id: current_user.id)
        rate_limited = true
        next
      end

      PostSignalRequest.active.where(user_id: current_user.id).update_all(
        acknowledged_at: Time.zone.now,
      )

      request_record =
        PostSignalRequest.create!(
          user_id: current_user.id,
          index_value: index_value,
          emoji: clean_emoji,
        )
    end

    if rate_limited
      return render_json_error(
        "You have already called Hans recently. Try again in #{SiteSetting.hans_signal_cooldown_hours} hours.",
        status: 429,
      )
    end

    render json: {
             success: true,
             index_value: request_record.index_value,
             emoji: request_record.emoji,
             state: DiscourseHansSignal::TopicViewExtension.build_state(current_user),
           },
           status: 201
  rescue ActiveRecord::RecordNotUnique
    render_json_error(
      "You have already called Hans recently. Try again in #{SiteSetting.hans_signal_cooldown_hours} hours.",
      status: 429,
    )
  rescue ActiveRecord::RecordInvalid => e
    render_json_error(e.record.errors.full_messages.join(", "), status: 422)
  end

  def acknowledge
    unless DiscourseHansSignal.target_user?(current_user) || current_user.admin?
      return render_json_error("Only Hans can acknowledge the signal.", status: 403)
    end

    acknowledged_count = PostSignalRequest.active.update_all(acknowledged_at: Time.zone.now)

    render json: {
             success: true,
             acknowledged_count: acknowledged_count,
             state: DiscourseHansSignal::TopicViewExtension.build_state(current_user),
           },
           status: 200
  end
end
