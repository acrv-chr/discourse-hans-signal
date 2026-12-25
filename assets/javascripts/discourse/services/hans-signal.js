import { tracked } from "@glimmer/tracking";
import Service, { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { bind } from "discourse/lib/decorators";

const CHANNEL = "/hans-signal";

// Lives as long as the page, so the state survives moving between routes.
export default class HansSignal extends Service {
  @service currentUser;
  @service messageBus;
  @service router;
  @service siteSettings;

  @tracked state = null;

  jinglePlayed = false;

  constructor() {
    super(...arguments);

    this.state = this.currentUser?.hans_signal_state;
    if (!this.state) {
      return;
    }

    this.messageBus.subscribe(
      CHANNEL,
      this.onMessage,
      this.state.message_bus_last_id
    );
    this.router.on("routeDidChange", this.playJingleForHans);
    this.playJingleForHans();
  }

  willDestroy() {
    super.willDestroy(...arguments);
    this.messageBus.unsubscribe(CHANNEL, this.onMessage);
    this.router.off("routeDidChange", this.playJingleForHans);
  }

  get isTriggered() {
    return this.state?.signal_state === "triggered";
  }

  @bind
  onMessage(sharedState) {
    this.updateState(sharedState);
    this.playJingleForHans();
  }

  updateState(newState) {
    this.state = { ...this.state, ...newState };
    if (!this.isTriggered) {
      this.jinglePlayed = false;
    }
  }

  async call(indexValue, emoji) {
    const { state } = await ajax("/hans-signal/requests", {
      type: "POST",
      data: { index_value: indexValue, emoji },
    });
    this.updateState(state);
    this.playJingle();
  }

  async acknowledge(lastRequestId) {
    const { state } = await ajax("/hans-signal/acknowledge", {
      type: "POST",
      data: { last_request_id: lastRequestId },
    });
    this.updateState(state);
  }

  @bind
  playJingleForHans() {
    if (
      this.state.can_receive_signal &&
      this.router.currentRouteName === "discovery.latest"
    ) {
      this.playJingle();
    }
  }

  async playJingle() {
    const url = this.siteSettings.hans_signal_jingle_audio;
    if (!url || !this.isTriggered || this.jinglePlayed) {
      return;
    }

    this.jinglePlayed = true;
    try {
      await new Audio(url).play();
    } catch {
      // Autoplay was blocked: leave it for Hans's click.
      this.jinglePlayed = false;
    }
  }
}
