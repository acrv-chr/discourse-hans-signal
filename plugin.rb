# frozen_string_literal: true

# name: discourse-hans-signal
# about: Allows users to submit weighted requests for a new post and alerts configured users with a Hans Signal.
# version: 0.2.0
# authors: acrv-chr
# url: https://github.com/acrv-chr/discourse-hans-signal
# required_version: 3.1.0

enabled_site_setting :hans_signal_enabled

register_asset "stylesheets/common/hans-signal.scss"

module ::DiscourseHansSignal
  PLUGIN_NAME = "discourse-hans-signal"
  ENGINE_NAME = "discourse_hans_signal"

  class Engine < ::Rails::Engine
    engine_name ENGINE_NAME
    isolate_namespace DiscourseHansSignal
  end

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
  require_relative "app/serializers/post_signal_topic_view_extension"

  Discourse::Application.routes.append do
    post "/hans-signal/requests" => "post_signal_requests#create"
    post "/hans-signal/acknowledge" => "post_signal_requests#acknowledge"
  end

  add_to_serializer(:current_user, :hans_signal_state) do
    DiscourseHansSignal::TopicViewExtension.build_state(scope.user)
  end

  add_to_serializer(:current_user, :include_hans_signal_state?) do
    SiteSetting.hans_signal_enabled && scope.user.present?
  end
end
