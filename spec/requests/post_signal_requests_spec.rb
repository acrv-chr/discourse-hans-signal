# frozen_string_literal: true

RSpec.describe PostSignalRequestsController do
  fab!(:caller_user, :user)
  fab!(:other_caller, :user)
  fab!(:third_caller, :user)
  fab!(:hans, :user)
  fab!(:admin)

  before do
    SiteSetting.hans_signal_enabled = true
    SiteSetting.hans_signal_user_ids = hans.id.to_s
  end

  def call_hans(user, index_value: 3, emoji: nil)
    PostSignalRequest.create!(user: user, index_value: index_value, emoji: emoji)
  end

  def state_for(user)
    DiscourseHansSignal::SignalState.for_user(user)
  end

  describe "POST /hans-signal/requests.json" do
    it "rejects anonymous users" do
      post "/hans-signal/requests.json", params: { index_value: 5 }
      expect(response.status).to eq(403)
    end

    it "404s when the plugin is disabled" do
      SiteSetting.hans_signal_enabled = false
      sign_in(caller_user)

      post "/hans-signal/requests.json", params: { index_value: 5 }
      expect(response.status).to eq(404)
    end

    it "rejects Hans" do
      sign_in(hans)

      post "/hans-signal/requests.json", params: { index_value: 5 }
      expect(response.status).to eq(403)
    end

    it "lets an admin who isn't Hans call" do
      sign_in(admin)

      post "/hans-signal/requests.json", params: { index_value: 5 }
      expect(response.status).to eq(201)
    end

    it "records the call and tells everyone" do
      sign_in(caller_user)

      messages =
        MessageBus.track_publish("/hans-signal") do
          post "/hans-signal/requests.json", params: { index_value: 4, emoji: "🔥" }
        end

      expect(response.status).to eq(201)
      expect(PostSignalRequest.last).to have_attributes(
        user_id: caller_user.id,
        index_value: 4,
        emoji: "🔥",
      )

      state = response.parsed_body["state"]
      expect(state["remaining"]).to eq(2)
      expect(state["cooldown_ends_at"]).to be_present
      expect(state["callers"].map { |c| c["username"] }).to eq([caller_user.username])

      expect(messages.size).to eq(1)
      expect(messages.first.group_ids).to eq([Group::AUTO_GROUPS[:trust_level_0]])
      expect(messages.first.data[:remaining]).to eq(2)
      expect(messages.first.data).not_to include(:can_receive_signal, :cooldown_ends_at)
    end

    it "rejects invalid levels" do
      sign_in(caller_user)

      ["abc", "1.5", "-1", 0, 6, nil].each do |index_value|
        post "/hans-signal/requests.json", params: { index_value: index_value }
        expect(response.status).to eq(422)
      end
      expect(PostSignalRequest.count).to eq(0)
    end

    it "accepts a single emoji only" do
      sign_in(caller_user)

      %w[ciao 5 🔥🔥 a🔥].each do |emoji|
        post "/hans-signal/requests.json", params: { index_value: 1, emoji: emoji }
        expect(response.status).to eq(422)
      end

      post "/hans-signal/requests.json", params: { index_value: 1, emoji: "👨‍👩‍👧‍👦" }
      expect(response.status).to eq(201)
    end

    it "reports the time left on the cooldown" do
      freeze_time
      sign_in(caller_user)
      call_hans(caller_user)

      freeze_time 20.hours.from_now
      post "/hans-signal/requests.json", params: { index_value: 1 }
      expect(response.status).to eq(429)
      expect(response.parsed_body["errors"]).to eq(
        [I18n.t("hans_signal.errors.cooldown", count: 4)],
      )
    end

    it "replaces a user's own unanswered call once the cooldown is over" do
      freeze_time
      sign_in(caller_user)
      call_hans(caller_user)

      freeze_time 25.hours.from_now
      post "/hans-signal/requests.json", params: { index_value: 1 }
      expect(response.status).to eq(201)
      expect(PostSignalRequest.active.count).to eq(1)
    end
  end

  describe "POST /hans-signal/acknowledge.json" do
    fab!(:request) { PostSignalRequest.create!(user: caller_user, index_value: 5) }

    it "forbids regular users" do
      sign_in(caller_user)

      post "/hans-signal/acknowledge.json", params: { last_request_id: request.id }
      expect(response.status).to eq(403)
    end

    it "keeps calls that Hans hasn't seen" do
      unseen = call_hans(other_caller)
      sign_in(hans)

      post "/hans-signal/acknowledge.json", params: { last_request_id: request.id }
      expect(response.status).to eq(200)
      expect(response.parsed_body["acknowledged_count"]).to eq(1)
      expect(PostSignalRequest.active).to contain_exactly(unseen)
    end

    it "requires the last seen call" do
      sign_in(hans)

      post "/hans-signal/acknowledge.json"
      expect(response.status).to eq(400)
      expect(PostSignalRequest.active.count).to eq(1)
    end

    it "allows admins" do
      sign_in(admin)

      post "/hans-signal/acknowledge.json", params: { last_request_id: request.id }
      expect(response.status).to eq(200)
    end
  end

  describe "signal state" do
    it "is idle without calls" do
      expect(state_for(hans)).to include(
        signal_state: "idle",
        count: 0,
        remaining: 3,
        average_index: nil,
        callers: [],
        can_receive_signal: true,
      )
    end

    it "counts callers, not levels" do
      call_hans(caller_user, index_value: 5)
      call_hans(other_caller, index_value: 5)
      expect(state_for(hans)).to include(signal_state: "pending", remaining: 1)

      call_hans(third_caller, index_value: 1)
      expect(state_for(hans)).to include(signal_state: "triggered", remaining: 0, average_index: 4)
    end

    it "drops the calls of deleted users" do
      call_hans(caller_user)
      UserDestroyer.new(admin).destroy(caller_user)

      expect(state_for(hans)).to include(count: 0, callers: [])
    end

    it "is serialized for the current user only while enabled" do
      sign_in(caller_user)

      get "/session/current.json"
      expect(response.parsed_body["current_user"]["hans_signal_state"]).to include(
        "can_receive_signal" => false,
      )

      SiteSetting.hans_signal_enabled = false
      get "/session/current.json"
      expect(response.parsed_body["current_user"]).not_to have_key("hans_signal_state")
    end
  end

  it "accepts an audio file as the jingle" do
    upload =
      Fabricate.build(
        :upload,
        user: admin,
        original_filename: "jingle.mp3",
        extension: "mp3",
        for_site_setting: true,
        site_setting_name: "hans_signal_jingle_audio",
      )
    expect(upload).to be_valid
  end
end
