import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { service } from "@ember/service";
import DButton from "discourse/components/d-button";
import avatar from "discourse/helpers/avatar";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { i18n } from "discourse-i18n";

export default class HansSignalButton extends Component {
  @service dialog;
  @service hansSignal;
  @service siteSettings;

  @tracked indexValue = 1;
  @tracked emoji = "";
  @tracked isFormOpen = false;
  @tracked isSubmitting = false;

  get state() {
    return this.hansSignal.state;
  }

  get isHans() {
    return this.state.can_receive_signal;
  }

  get isTriggered() {
    return this.hansSignal.isTriggered;
  }

  get isOnCooldown() {
    const endsAt = this.state.cooldown_ends_at;
    return Boolean(endsAt) && new Date(endsAt) > new Date();
  }

  get isDisabled() {
    return (
      this.isSubmitting || (this.isHans ? !this.isTriggered : this.isOnCooldown)
    );
  }

  get imageUrl() {
    return this.siteSettings[`hans_signal_image_${this.state.signal_state}`];
  }

  get defaultIcon() {
    return this.isTriggered ? "🌭" : "🦋";
  }

  get title() {
    const status = this.isTriggered
      ? i18n("hans_signal.triggered")
      : i18n("hans_signal.waiting", { count: this.state.remaining });

    if (this.isHans) {
      return status;
    }
    const own = this.isOnCooldown
      ? i18n("hans_signal.already_called")
      : i18n("hans_signal.call");
    return `${own} · ${status}`;
  }

  get callerNames() {
    const language = document.documentElement.lang || undefined;
    return new Intl.ListFormat(language).format(
      this.state.callers.map((caller) => caller.username)
    );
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
  handleClick() {
    if (this.isHans) {
      this.reveal();
    } else {
      this.isFormOpen = !this.isFormOpen;
    }
  }

  reveal() {
    // Calls that arrive while the dialog is open must survive the reset.
    const lastRequestId = this.state.last_request_id;

    this.hansSignal.playJingle();
    this.dialog.confirm({
      message: i18n("hans_signal.reveal", {
        count: this.state.count,
        names: this.callerNames,
        level: this.state.average_index,
      }),
      confirmButtonLabel: "hans_signal.reveal_confirm",
      cancelButtonLabel: "hans_signal.reveal_cancel",
      didConfirm: () =>
        this.submit(() => this.hansSignal.acknowledge(lastRequestId)),
    });
  }

  @action
  async callHans() {
    await this.submit(async () => {
      await this.hansSignal.call(this.indexValue, this.emoji);
      this.isFormOpen = false;
    });
  }

  async submit(request) {
    if (this.isSubmitting) {
      return;
    }

    this.isSubmitting = true;
    try {
      await request();
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.isSubmitting = false;
    }
  }

  <template>
    {{#if this.state}}
      <div class="hans-signal-controls">
        {{#if this.state.callers.length}}
          <span class="hans-signal-callers">
            {{#each this.state.callers as |caller|}}
              <span class="hans-signal-caller">
                {{avatar caller imageSize="tiny"}}
                {{#if caller.emoji}}
                  <span class="hans-signal-caller-emoji">{{caller.emoji}}</span>
                {{/if}}
              </span>
            {{/each}}
          </span>
        {{/if}}

        {{#if this.isFormOpen}}
          <input
            aria-label={{i18n "hans_signal.index_label"}}
            class="hans-signal-index-input"
            max={{this.siteSettings.hans_signal_max_index}}
            min="1"
            step="1"
            title={{i18n "hans_signal.index_label"}}
            type="range"
            value={{this.indexValue}}
            {{on "input" this.updateIndex}}
          />
          <output class="hans-signal-index">{{this.indexValue}}</output>
          <input
            aria-label={{i18n "hans_signal.emoji_label"}}
            class="hans-signal-emoji-input"
            maxlength="16"
            placeholder="📣"
            title={{i18n "hans_signal.emoji_label"}}
            type="text"
            value={{this.emoji}}
            {{on "input" this.updateEmoji}}
          />
          <DButton
            class="btn-primary hans-signal-call"
            @action={{this.callHans}}
            @disabled={{this.isSubmitting}}
            @label="hans_signal.call"
          />
        {{/if}}

        <button
          aria-label={{this.title}}
          class="btn btn-default hans-signal-button is-{{this.state.signal_state}}"
          disabled={{this.isDisabled}}
          title={{this.title}}
          type="button"
          {{on "click" this.handleClick}}
        >
          {{#if this.imageUrl}}
            <img alt="" class="hans-signal-icon" src={{this.imageUrl}} />
          {{else}}
            <span class="hans-signal-icon">{{this.defaultIcon}}</span>
          {{/if}}
          {{#unless this.isTriggered}}
            <span class="hans-signal-remaining">{{this.state.remaining}}</span>
          {{/unless}}
        </button>
      </div>
    {{/if}}
  </template>
}
