# frozen_string_literal: true

class PostSignalRequestsController < ::ApplicationController
  requires_plugin DiscourseHansSignal::PLUGIN_NAME
  before_action :ensure_logged_in

  def create
    if DiscourseHansSignal.target_user?(current_user)
      return render_json_error(I18n.t("hans_signal.errors.hans_cannot_call"), status: 403)
    end

    max_index = SiteSetting.hans_signal_max_index
    raw_index = params[:index_value].to_s
    if !raw_index.match?(/\A\d+\z/) || !raw_index.to_i.between?(1, max_index)
      return(
        render_json_error(I18n.t("hans_signal.errors.invalid_index", max: max_index), status: 422)
      )
    end

    cooldown_ends_at = nil

    current_user.with_lock do
      cooldown_ends_at = PostSignalRequest.cooldown_ends_at(user_id: current_user.id)
      next if cooldown_ends_at

      PostSignalRequest
        .active
        .where(user_id: current_user.id)
        .update_all(acknowledged_at: Time.zone.now)

      PostSignalRequest.create!(
        user_id: current_user.id,
        index_value: raw_index.to_i,
        emoji: params[:emoji].to_s.strip.presence,
      )
    end

    return render_cooldown_error(cooldown_ends_at) if cooldown_ends_at

    DiscourseHansSignal::SignalState.publish
    render json: {
             state: DiscourseHansSignal::SignalState.for_user(current_user),
           },
           status: :created
  rescue ActiveRecord::RecordInvalid => e
    render_json_error(e.record.errors.full_messages.join(", "), status: 422)
  end

  def acknowledge
    if !DiscourseHansSignal.target_user?(current_user) && !current_user.admin?
      return render_json_error(I18n.t("hans_signal.errors.only_hans"), status: 403)
    end

    # Only clears what Hans has actually seen: later calls stay active.
    last_seen_id = params.require(:last_request_id).to_i
    acknowledged_count =
      PostSignalRequest
        .active
        .where("id <= ?", last_seen_id)
        .update_all(acknowledged_at: Time.zone.now)

    DiscourseHansSignal::SignalState.publish
    render json: {
             acknowledged_count: acknowledged_count,
             state: DiscourseHansSignal::SignalState.for_user(current_user),
           }
  end

  private

  def render_cooldown_error(ends_at)
    hours = ((ends_at - Time.zone.now) / 1.hour).ceil.clamp(1..)
    render_json_error(I18n.t("hans_signal.errors.cooldown", count: hours), status: 429)
  end
end
