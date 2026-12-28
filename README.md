# Discourse Hans Signal

A Discourse plugin that adds a butterfly button next to **New Topic**. When enough different users have clicked it, the butterfly turns into a würstel and Hans knows it's time for a new topic.

## How it works

1. A user clicks the butterfly, picks a nonsense level (1 to 5 by default) and, optionally, an emoji.
2. Their avatar appears next to the button and the counter goes down. Everyone who is logged in sees this live.
3. When the counter reaches zero, the butterfly becomes a würstel and the jingle plays for the last caller, and for Hans on the Latest page.
4. Hans clicks the würstel and reads, for example, "Alice, Bob, and Carol want a new topic tuned to 3."
5. When Hans confirms, the button resets. Calls that arrived in the meantime are kept.

## Installation

1. Clone this repository into your Discourse `plugins/` directory.
2. Run `bundle exec rake db:migrate` (or rebuild your Docker container).
3. Under **Admin → Settings → Plugins**, enable `hans_signal_enabled` and add Hans's numeric user ID to `hans_signal_user_ids`.

## Settings

| Setting | Default | Meaning |
|---|---|---|
| `hans_signal_required_callers` | 3 | Different users needed to light up the signal |
| `hans_signal_max_index` | 5 | Highest nonsense level |
| `hans_signal_cooldown_hours` | 24 | Hours before the same user can call again |
| `hans_signal_image_idle`, `_pending`, `_triggered` | 🦋, 🦋, 🌭 | Custom images for each state |
| `hans_signal_jingle_audio` | none | Jingle in `.mp3`, `.wav` or `.ogg` format |

Browsers may block the jingle until the page has been clicked. In that case it plays when Hans clicks the würstel.

## Upgrading from 0.2.0

- `hans_signal_threshold`, a sum of levels, is replaced by `hans_signal_required_callers`, a number of users.
- If you had changed `hans_signal_max_index`, set it again: the new default is 5 and the maximum is 100.
