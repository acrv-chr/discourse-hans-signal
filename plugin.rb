# frozen_string_literal: true

# name: discourse-hans-signal
# about: Lets users call Hans for a new topic, and alerts Hans once enough of them have.
# version: 0.3.0
# authors: acrv-chr
# url: https://github.com/acrv-chr/discourse-hans-signal
# required_version: 3.4.0

enabled_site_setting :hans_signal_enabled

register_asset "stylesheets/common/hans-signal.scss"

module ::DiscourseHansSignal
  PLUGIN_NAME = "discourse-hans-signal"

  def self.target_user_ids
    SiteSetting.hans_signal_user_ids.to_s.split("|").map(&:to_i).reject(&:zero?).uniq
  end

  def self.target_user?(user)
    return false if user.blank?

    target_user_ids.include?(user.id)
  end
end

after_initialize do
  require_relative "app/models/post_signal_request"
  require_relative "app/controllers/post_signal_requests_controller"
  require_relative "lib/discourse_hans_signal/signal_state"

  reloadable_patch { User.has_many :post_signal_requests, dependent: :delete_all }

  Discourse::Application.routes.append do
    post "/hans-signal/requests" => "post_signal_requests#create"
    post "/hans-signal/acknowledge" => "post_signal_requests#acknowledge"
  end

  add_to_serializer(
    :current_user,
    :hans_signal_state,
    include_condition: -> { scope.user.present? },
  ) { DiscourseHansSignal::SignalState.for_user(scope.user) }
end
