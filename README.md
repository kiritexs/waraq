# Waraq · ورق

[العربية](README.ar.md)

A reader for web novels, for Android and Windows, built Arabic-first.

> **Source-available, not open source. See [LICENSE](LICENSE).** You're
> welcome to read the code, build it, and use it yourself, and to fork it
> publicly on GitHub. Republishing the code or builds anywhere else is
> not allowed.

Waraq reads novels from websites through plugins. Add a plugin
repository, install the sources you want, and build a library: Waraq
checks it for new chapters, downloads chapters to read offline, and
remembers where you stopped.

- **Library** with categories, and an Updates page that checks your
  novels for new chapters.
- **Reader** made for Arabic first: right-to-left text, comfortable line
  spacing, themes for day and night.
- **Sources as plugins**, from any plugin repository URL. Waraq doesn't
  host any novels.
- **Downloads** for reading offline, **History**, **backup and restore**,
  and moving a novel to another source.
- **Cloudflare**-protected sites can be opened and passed in the app.

## Install

Download Waraq for Android or Windows from the
[Releases](https://github.com/kiritexs/waraq/releases) page:

- **Windows:** `Waraq-Setup-<version>.exe`.
- **Android:** the `arm64-v8a` APK for almost every recent phone,
  `armeabi-v7a` for older 32-bit phones, `x86_64` for emulators and
  Chromebooks.

After that, Waraq checks for new versions itself and installs only
releases signed by its author.

To build it yourself you need the Flutter SDK (3.50 or newer):

```
flutter pub get
flutter build apk       # Android
flutter build windows   # Windows
```

## Sources

Sources are plugins written by other people. Waraq doesn't make, review
or host them, and isn't affiliated with the sites they read from. Only
install sources you trust.

To start, add Waraq's own plugin repository,
[Hibr](https://github.com/kiritexs/hibr), in **Browse → Extensions**:

```
https://raw.githubusercontent.com/kiritexs/hibr/main/index.min.json
```

## Privacy

Waraq collects nothing about you. See [PRIVACY.md](docs/PRIVACY.md).

## Contributing

Bug reports, translations and pull requests are welcome; see
[CONTRIBUTING.md](docs/CONTRIBUTING.md). Waraq's own sources live in its
plugin repository, [Hibr](https://github.com/kiritexs/hibr); other
plugins belong in your own plugin repository, not here.

## License

Copyright © 2026 Kiritex. All rights reserved.

Waraq is published under the
[Waraq Source-Available License](LICENSE). It is not open source.

**Allowed:**
- reading the code;
- installing official builds, or building it yourself, and using it
  yourself, for free;
- changing your own copy for yourself;
- writing plugins for Waraq and publishing them under any license;
- sharing the link to this repository;
- screenshots and videos of the app for reviews, tutorials and posts;
- forking it on GitHub and changing your fork, as long as the fork stays
  public, keeps the license, says it's a fork, and isn't sold or
  published as builds (not even on the fork's own Releases page). A
  fork may ask for voluntary donations for its developer's work, but
  nothing in it may require paying. Pull requests back here are
  preferred over keeping changes in a fork.

**Not allowed without written permission:**
- re-uploading the code or builds anywhere;
- publishing it to a store;
- rebranding it;
- selling it;
- running it as a service for other people;
- using it to train AI models.

Novels belong to their authors and the sites that publish them. Plugins,
the Public Suffix List, fonts and libraries keep their own licenses; see
[THIRD_PARTY_NOTICES.md](docs/THIRD_PARTY_NOTICES.md).
The license is also in Arabic, [LICENSE.ar.md](LICENSE.ar.md), for
convenience; the English text governs.

The license covers every version of Waraq, and a new version of the
license applies to all of them from the day it's published, except that
it never takes away a permission you already had for a copy you got
before it. If the Author announces in this repository or at kiritex.com
that the source is no longer published under this license, source
permissions end 30 days later: no new builds, forks or changes, existing
forks stay frozen, and builds already installed keep working. Continuing
the project in any form needs a written license from the Author.
Charging for features while the source stays published does not end the
project.

Permission requests: kiritex@spacie.net
