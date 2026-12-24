# frozen_string_literal: true

module DiscourseHansSignal
  module TopicViewExtension
    def self.build_state(user)
      return nil if user.blank?

      is_hans = DiscourseHansSignal.target_user?(user)
      is_staff_override = user.admin?
      can_receive = is_hans || is_staff_override

      active_request = PostSignalRequest.active.find_by(user_id: user.id)

      base = {
        can_receive_signal: can_receive,
        can_request_signal: !can_receive,
        has_active_request: active_request.present?,
      }

      if active_request.present?
        base[:user_active_request] = {
          index_value: active_request.index_value,
          emoji: active_request.emoji,
        }
      end

      if can_receive
        aggregates = PostSignalRequest.global_aggregate
        sum = aggregates[:index_sum]
        threshold = SiteSetting.hans_signal_threshold

        signal_state =
          if aggregates[:count] == 0
            "idle"
          elsif sum >= threshold
            "triggered"
          else
            "pending"
          end

        base.merge!(
          signal_count: aggregates[:count],
          signal_index_sum: sum,
          signal_threshold: threshold,
          signal_state: signal_state,
          emojis: aggregates[:emojis],
        )
      end

      base
    end
  end
end
