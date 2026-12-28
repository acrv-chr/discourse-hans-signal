# frozen_string_literal: true

describe "Hans Signal" do
  fab!(:callers) { %w[alice bob carol].map { |name| Fabricate(:user, username: name) } }
  # MessageBus delivers to the trust_level_0 group, which needs the refresh.
  fab!(:hans) { Fabricate(:user, refresh_auto_groups: true) }
  fab!(:topic) { Fabricate(:post).topic }

  before do
    SiteSetting.hans_signal_enabled = true
    SiteSetting.hans_signal_user_ids = hans.id.to_s
  end

  it "counts a call down and remembers it across routes" do
    sign_in(callers.first)
    visit("/latest")
    expect(page).to have_css(".hans-signal-button.is-idle .hans-signal-remaining", text: "3")

    find(".hans-signal-button").click
    find(".hans-signal-emoji-input").fill_in(with: "🔥")
    find(".hans-signal-call").click

    expect(page).to have_css(".hans-signal-button.is-pending[disabled]", text: "2")
    expect(page).to have_css(".hans-signal-caller .avatar")
    expect(page).to have_css(".hans-signal-caller-emoji", text: "🔥")

    find(".topic-list-item .raw-topic-link").click
    expect(page).to have_css("#topic-title")
    find("#site-logo, .home-logo-wrapper-outlet a", match: :first).click
    expect(page).to have_css(".hans-signal-button.is-pending[disabled]", text: "2")
  end

  it "shows Hans who called, live, then resets for good" do
    callers.first(2).each { |user| PostSignalRequest.create!(user: user, index_value: 5) }
    sign_in(hans)
    visit("/latest")
    expect(page).to have_css(".hans-signal-button.is-pending[disabled]", text: "1")

    PostSignalRequest.create!(user: callers.last, index_value: 1)
    DiscourseHansSignal::SignalState.publish

    find(".hans-signal-button.is-triggered").click
    expect(page).to have_css(
      ".dialog-body",
      text: "alice, bob, and carol want a new topic tuned to 4.",
    )
    find(".dialog-footer .btn-primary").click
    expect(page).to have_css(".hans-signal-button.is-idle[disabled]", text: "3")

    find(".topic-list-item .raw-topic-link").click
    expect(page).to have_css("#topic-title")
    find("#site-logo, .home-logo-wrapper-outlet a", match: :first).click
    expect(page).to have_css(".hans-signal-button.is-idle")
  end

  it "plays the jingle on Hans's click when autoplay was blocked" do
    SiteSetting.hans_signal_jingle_audio = Fabricate(:upload)
    sign_in(hans)
    visit("/latest")
    expect(page).to have_css(".hans-signal-button.is-idle")

    page.execute_script(<<~JS)
      window.jinglePlays = [];
      window.Audio = class {
        play() {
          const blocked = window.jinglePlays.length === 0;
          window.jinglePlays.push(blocked ? "blocked" : "played");
          return blocked ? Promise.reject(new Error("blocked")) : Promise.resolve();
        }
      };
    JS

    callers.each { |user| PostSignalRequest.create!(user: user, index_value: 3) }
    DiscourseHansSignal::SignalState.publish

    find(".hans-signal-button.is-triggered").click
    expect(page).to have_css(".dialog-body")
    find(".dialog-footer .btn-default").click
    expect(page).to have_no_css(".dialog-body")

    find(".hans-signal-button.is-triggered").click
    expect(page).to have_css(".dialog-body")
    expect(page.evaluate_script("window.jinglePlays")).to eq(%w[blocked played])
  end
end
