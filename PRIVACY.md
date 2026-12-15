# Privacy

[العربية](PRIVACY.ar.md)

Waraq collects nothing about you. It has no accounts, no analytics, no
ads and no crash reporting, and it sends nothing to the developer.

## What stays on your device

Your library, reading progress, history, bookmarks, categories,
settings, downloaded chapters and site cookies are stored only on your
device. Backups are files you create and save where you choose; Waraq
doesn't upload them anywhere.

## What Waraq connects to

Waraq connects only to:

- **Plugin repositories you add**, to list and install plugins and show
  their icons.
- **The sites your installed plugins read from**, to load novels,
  chapters and covers, and to check your library for new chapters,
  including in the background if you turn that on. These sites see your
  IP address and the requests, as when you visit them in a browser, and
  their own privacy policies apply.
- **Google Fonts**, once, to download the app's fonts (Inter and Lora).
  Google sees your IP address for that download.
- **GitHub**, to look for a new version of Waraq (once a day if
  "Check for updates automatically" is on, and when you tap Check for
  updates), and to download it when you choose Update. GitHub sees your
  IP address for these requests. Waraq installs only releases signed by
  its author.

When you open a site in the in-app browser, for example to pass a
Cloudflare check, it uses your system's web view (Android System WebView,
or Microsoft Edge WebView2 on Windows). On Windows, "Solve in your
browser" opens your own browser and reads its user agent through a
one-time link on your own computer (127.0.0.1); nothing leaves your
device for that.

## Plugins

Plugins are written by other people. They run inside Waraq and can only
make requests through Waraq, which blocks requests to your local
network (except to a repository address you typed in yourself). A plugin can still send what it requests to the site it reads
from, so only install plugins you trust.

## Debug info

About → Debug info puts your app version, platform, language and
installed plugins on your clipboard, only when you tap it, so you can
paste it into a bug report yourself.

## Changes

If this ever changes, this file and the app's release notes will say so
first.

Questions: kiritex@spacie.net
