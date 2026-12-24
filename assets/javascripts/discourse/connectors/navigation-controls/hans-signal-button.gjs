import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { service } from "@ember/service";
import DButton from "discourse/components/d-button";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import i18n from "discourse-common/helpers/i18n";

export default class HansSignalButton extends Component {
  @service siteSettings;
  @service currentUser;
  @service router;

  @tracked indexValue = 1;
  @tracked emoji = "📣";
  @tracked isSubmitting = false;
  @tracked localState = null;

  hasPlayedJingle = false;

  constructor() {
    super(...arguments);
    this.router.on("routeDidChange", this.handleRouteDidChange);
    this.maybePlayJingle();
  }

  willDestroy() {
    super.willDestroy(...arguments);
    this.router.off("routeDidChange", this.handleRouteDidChange);
  }

  @action
  handleRouteDidChange() {
    this.maybePlayJingle();
  }

  get state() {
    return this.localState ?? this.currentUser?.hans_signal_state;
  }

  get isLatestTopicsView() {
    return this.router.currentRouteName === "discovery.latest";
  }

  get isTriggered() {
    return this.state?.signal_state === "triggered";
  }

  get shouldShow() {
    return (
      this.siteSettings.hans_signal_enabled &&
      Boolean(this.currentUser) &&
      Boolean(this.state)
    );
  }

  get currentImageUrl() {
    const signalState = this.state?.signal_state ?? "idle";
    if (signalState === "triggered") {
      return this.siteSettings.hans_signal_image_triggered || null;
    }
    if (signalState === "pending") {
      return this.siteSettings.hans_signal_image_pending || null;
    }
    return this.siteSettings.hans_signal_image_idle || null;
  }

  get emojiString() {
    return (this.state?.emojis ?? []).join(" ");
  }

  get signalLabel() {
    const count = this.state?.signal_count ?? 0;
    const sum = this.state?.signal_index_sum ?? 0;

    if (count === 0) {
      return i18n("hans_signal.signal_empty");
    }
    if (this.isTriggered) {
      return i18n("hans_signal.signal_triggered", { count, sum });
    }
    return i18n("hans_signal.signal_button", { count, sum });
  }

  get requestLabel() {
    if (this.state?.has_active_request) {
      const saved = this.state?.user_active_request;
      const savedEmoji = saved?.emoji ?? "";
      const savedIndex = saved?.index_value ?? this.indexValue;

      if (savedEmoji) {
        return i18n("hans_signal.request_submitted", {
          emoji: savedEmoji,
          index: savedIndex,
        });
      }
      return i18n("hans_signal.request_submitted_no_emoji", {
        index: savedIndex,
      });
    }
    return i18n("hans_signal.request_button");
  }

  maybePlayJingle() {
    const jingleUrl = this.siteSettings.hans_signal_jingle_audio;
    if (
      this.hasPlayedJingle ||
      !jingleUrl ||
      !this.isLatestTopicsView ||
      !this.state?.can_receive_signal ||
      !this.isTriggered
    ) {
      return;
    }

    this.hasPlayedJingle = true;
    const audio = new Audio(jingleUrl);
    audio.play().catch(() => {
      // Browser autoplay policy blocked playback before user gesture
    });
  }

  @action
  updateIndex(event) {
    this.indexValue = event.target.value;
  }

  @action
  updateEmoji(event) {
    this.emoji = event.target.value;
  }

  @action
  async submitRequest() {
    if (this.isSubmitting) {
      return;
    }

    this.isSubmitting = true;
    try {
      const response = await ajax("/hans-signal/requests", {
        type: "POST",
        data: { index_value: this.indexValue, emoji: this.emoji },
      });
      this.localState = response.state;
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.isSubmitting = false;
    }
  }

  @action
  async acknowledgeSignal() {
    if (this.isSubmitting) {
      return;
    }

    this.isSubmitting = true;
    try {
      const response = await ajax("/hans-signal/acknowledge", {
        type: "POST",
      });
      this.localState = response.state;
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.isSubmitting = false;
    }
  }

  <template>
    {{#if this.shouldShow}}
      <div class="hans-signal-controls">
        {{#if this.state.can_receive_signal}}
          <button
            type="button"
            class="btn btn-default hans-signal-indicator {{if this.isTriggered 'btn-primary is-triggered'}}"
            disabled={{this.isSubmitting}}
            {{on "click" this.acknowledgeSignal}}
          >
            {{#if this.currentImageUrl}}
              <img
                src={{this.currentImageUrl}}
                alt=""
                class="hans-signal-custom-img"
                width="20"
                height="20"
              />
            {{/if}}
            {{#if this.emojiString}}
              <span class="hans-signal-emojis">{{this.emojiString}}</span>
            {{/if}}
            <span>{{this.signalLabel}}</span>
          </button>
        {{else if this.state.can_request_signal}}
          <input
            type="text"
            maxlength="16"
            value={{this.emoji}}
            placeholder={{i18n "hans_signal.emoji_placeholder"}}
            aria-label={{i18n "hans_signal.emoji_label"}}
            disabled={{this.isSubmitting}}
            class="hans-signal-emoji-input"
            {{on "input" this.updateEmoji}}
          />
          <input
            type="number"
            min="1"
            max={{this.siteSettings.hans_signal_max_index}}
            step="1"
            value={{this.indexValue}}
            aria-label={{i18n "hans_signal.index_label"}}
            disabled={{this.isSubmitting}}
            class="hans-signal-index-input"
            {{on "input" this.updateIndex}}
          />
          <DButton
            class="btn-default hans-signal-request-btn"
            @icon="hand-point-up"
            @translatedLabel={{this.requestLabel}}
            @disabled={{this.isSubmitting}}
            @action={{this.submitRequest}}
          />
        {{/if}}
      </div>
    {{/if}}
  </template>
}
