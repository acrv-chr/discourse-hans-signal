# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostSignalRequestsController do
  fab!(:caller_user) { Fabricate(:user) }
  fab!(:hans) { Fabricate(:user) }
  fab!(:admin)

  before do
    SiteSetting.hans_signal_enabled = true
    SiteSetting.hans_signal_user_ids = hans.id.to_s
    SiteSetting.hans_signal_max_index = 100
    SiteSetting.hans_signal_cooldown_hours = 24
    SiteSetting.hans_signal_threshold = 50
  end

  describe "POST /hans-signal/requests.json" do
    it "rejects anonymous users" do
      post "/hans-signal/requests.json", params: { index_value: 5, emoji: "🔥" }
      expect(response.status).to eq(403)
    end

    it "creates a valid request with emoji for a logged-in caller" do
      sign_in(caller_user)

      post "/hans-signal/requests.json", params: { index_value: 25, emoji: "🔥" }
      expect(response.status).to eq(201)

      record = PostSignalRequest.last
      expect(record.user_id).to eq(caller_user.id)
      expect(record.index_value).to eq(25)
      expect(record.emoji).to eq("🔥")

      json = response.parsed_body
      expect(json["state"]["can_request_signal"]).to eq(true)
      expect(json["state"]["signal_count"]).to be_nil
      expect(json["state"]["signal_index_sum"]).to be_nil
    end

    it "rejects non-integer and out-of-bounds index values" do
      sign_in(caller_user)

      post "/hans-signal/requests.json", params: { index_value: "abc" }
      expect(response.status).to eq(422)

      post "/hans-signal/requests.json", params: { index_value: 0 }
      expect(response.status).to eq(422)

      post "/hans-signal/requests.json", params: { index_value: 101 }
      expect(response.status).to eq(422)
    end

    it "enforces the cooldown rate limit per user" do
      sign_in(caller_user)

      post "/hans-signal/requests.json", params: { index_value: 10 }
      expect(response.status).to eq(201)

      post "/hans-signal/requests.json", params: { index_value: 15 }
      expect(response.status).to eq(429)
    end
  end

  describe "POST /hans-signal/acknowledge.json" do
    before do
      PostSignalRequest.create!(user: caller_user, index_value: 60, emoji: "🚀")
    end

    it "forbids non-Hans regular users from acknowledging" do
      sign_in(caller_user)

      post "/hans-signal/acknowledge.json"
      expect(response.status).to eq(403)
    end

    it "allows Hans to acknowledge active signals" do
      sign_in(hans)

      post "/hans-signal/acknowledge.json"
      expect(response.status).to eq(200)
      expect(response.parsed_body["acknowledged_count"]).to eq(1)
      expect(PostSignalRequest.active.count).to eq(0)
    end

    it "allows admin override to acknowledge signals" do
      sign_in(admin)

      post "/hans-signal/acknowledge.json"
      expect(response.status).to eq(200)
      expect(response.parsed_body["acknowledged_count"]).to eq(1)
    end
  end

  describe "current_user serializer states" do
    it "returns idle when there are no active requests" do
      state = DiscourseHansSignal::TopicViewExtension.build_state(hans)
      expect(state[:signal_state]).to eq("idle")
      expect(state[:signal_count]).to eq(0)
    end

    it "returns pending when below threshold and collects emojis" do
      PostSignalRequest.create!(user: caller_user, index_value: 20, emoji: "📣")
      state = DiscourseHansSignal::TopicViewExtension.build_state(hans)
      expect(state[:signal_state]).to eq("pending")
      expect(state[:signal_index_sum]).to eq(20)
      expect(state[:emojis]).to eq(["📣"])
    end

    it "returns triggered when sum meets or exceeds threshold" do
      PostSignalRequest.create!(user: caller_user, index_value: 50, emoji: "🚨")
      state = DiscourseHansSignal::TopicViewExtension.build_state(hans)
      expect(state[:signal_state]).to eq("triggered")
      expect(state[:signal_index_sum]).to eq(50)
      expect(state[:emojis]).to eq(["🚨"])
    end
  end
end
