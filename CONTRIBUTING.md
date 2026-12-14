# Contributing

Thank you for wanting to help. Waraq is source-available under the
[Waraq Source-Available License](LICENSE), so contributions work a little
differently from an open-source project. Please read Section 4 of the
licence before sending anything: you keep the copyright in your
contribution and give the author a permanent licence to use it in Waraq,
under any terms the author chooses. Every accepted contribution is
credited to you, under the name or handle you choose (at least in the
commit history).

## Welcome

### Bug reports and ideas

Open an issue. Please include:
- your device and system (for example "Android 14, Xiaomi" or
  "Windows 11");
- the source (plugin) and its version, if a source is involved;
- what you did, what you saw, and what you expected.

For a problem with one source, say whether the site itself opens in the
in-app browser (the globe button on the source's page).

### Translations

Waraq's strings live in `lib/l10n/app_<language>.arb`. To improve the
Arabic or English wording, or to add a language, open a pull request that
changes those files. Keep every placeholder (`{count}`, `{name}`) as it
is.

### Code changes

Pull requests from your fork are welcome, and preferred over keeping
changes only in a fork. For a larger change, open an issue describing it
first, so we can agree on whether and how it fits.

### Plugins

Sources are plugins, and they don't belong in this repository. Publish
yours in your own plugin repository, under any licence you like
(Section 2(d) of the [licence](LICENSE)); anyone can add its URL in
Browse → Extensions. Sources for Waraq's own plugin repository, Hibr, go
to that repository.

### Forks

You may fork Waraq and change your fork. Under Section 2 of the
[licence](LICENSE), the fork must stay public, keep the licence and its
notices unchanged, say clearly that it is a fork of Waraq by Kiritex,
and be used only non-commercially; it must not be distributed elsewhere
as source, builds or installers.

## Not accepted

- Novel text, covers or other content from websites.
- Fonts or other files under someone else's licence.
- Code copied from other apps, unless its licence allows it and the
  pull request says where it came from.
