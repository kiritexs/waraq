# Contributing

Thank you for wanting to help. Waraq is source-available under the
[Waraq Source-Available License](../LICENSE), so contributions work a little
differently from an open-source project. Please read Section 4 of the
license before sending anything: you keep the copyright in your
contribution and give the author a permanent license to use, change and
relicense it for any purpose, including commercially, as part of Waraq or
on its own. Every accepted contribution is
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
yours in your own plugin repository, under any license you like
(Section 2(d) of the [license](../LICENSE)); anyone can add its URL in
Browse → Extensions. Sources for Waraq's own plugin repository, Hibr, go
to that repository.

### Forks

You may fork Waraq and change your fork. Under Section 2 of the
[license](../LICENSE), the fork must stay public, keep the license and its
notices unchanged, say clearly that it is a fork of Waraq by Kiritex,
and be used only non-commercially; it must not be distributed elsewhere
as source, builds or installers.

## Sending a pull request

1. Fork the repository on GitHub and make your change on a branch.
2. Send only code you wrote yourself, or code whose license lets you
   submit it (for example MIT). If it comes from elsewhere, say where in
   the pull request and keep its license notice.
3. If you have an employer, make sure they don't own code you write in
   your own time, or that they agree to this contribution.
4. Sign off every commit with `git commit -s`. This adds a
   `Signed-off-by:` line with your name, which records that the
   contribution is yours to give.
5. In the pull request, tick the box that says you have read Section 4
   of the [license](../LICENSE) and agree to it for this contribution.
   Pull requests without it can't be merged.
6. Say how you would like to be credited (your name or a handle).

What you agree to, in short: you keep the copyright in your
contribution, and you give the author a permanent license to use, change
and relicense it for any purpose, including commercially (for example if
Waraq later becomes paid or closed), as part of Waraq or on its own.
You are credited for it; you are not paid for it, and the author doesn't
have to merge it.

## Not accepted

- Novel text, covers or other content from websites.
- Fonts or other files under someone else's license.
- Code copied from other apps, unless its license allows it and the
  pull request says where it came from.
