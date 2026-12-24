# Discourse Hans Signal

A Discourse plugin that adds a weighted **Call Hans** button (with optional emoji) and a **Hans Signal** indicator next to the **New Topic** button on the Latest Topics view.

## Features
- Admin-configurable threshold (`hans_signal_threshold`)
- User-submitted numeric index weight and optional emoji
- State-dependent custom button images (`idle`, `pending`, `triggered`)
- Optional jingle audio upload played on Latest Topics when threshold is met
- Server-side authorization, cooldown rate limiting, and capability-gated serialization

## Installation
1. Clone this repository into your Discourse `plugins/` directory.
2. Run `bundle exec rake db:migrate` (or rebuild your Docker container).
3. Configure settings under **Admin → Settings → Plugins**.

## Audio Jingle Note
To upload a `.mp3`, `.wav`, or `.ogg` file for `hans_signal_jingle_audio`, make sure those extensions are included in Discourse's `authorized_extensions` site setting.
