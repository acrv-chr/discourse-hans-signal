# frozen_string_literal: true

module DiscourseHansSignal
  module SignalState
    CHANNEL = "/hans-signal"
    MAX_LISTED_CALLERS = 50

    # What every logged-in user may see. Also the MessageBus payload.
    def self.shared
      active = PostSignalRequest.active
      count, average, last_request_id =
        active.pick(Arel.sql("COUNT(*)"), Arel.sql("ROUND(AVG(index_value))"), Arel.sql("MAX(id)"))
      required = SiteSetting.hans_signal_required_callers

      {
        signal_state: signal_state(count, required),
        count: count,
        remaining: [required - count, 0].max,
        average_index: average&.to_i,
        last_request_id: last_request_id,
        callers:
          active
            .includes(:user)
            .order(:id)
            .limit(MAX_LISTED_CALLERS)
            .filter_map { |request| serialize_caller(request) },
      }
    end

    def self.for_user(user)
      return if user.blank?

      # Read before the state, so that no update can fall between the two.
      bus_id = MessageBus.last_id(CHANNEL)
      is_hans = DiscourseHansSignal.target_user?(user)

      shared.merge(
        message_bus_last_id: bus_id,
        can_receive_signal: is_hans,
        cooldown_ends_at: (PostSignalRequest.cooldown_ends_at(user_id: user.id) if !is_hans),
      )
    end

    def self.publish
      MessageBus.publish(CHANNEL, shared, group_ids: [Group::AUTO_GROUPS[:trust_level_0]])
    end

    def self.signal_state(count, required)
      return "idle" if count == 0
      count >= required ? "triggered" : "pending"
    end
    private_class_method :signal_state

    def self.serialize_caller(request)
      return if request.user.blank?

      {
        username: request.user.username,
        avatar_template: request.user.avatar_template,
        emoji: request.emoji,
      }
    end
    private_class_method :serialize_caller
  end
end
