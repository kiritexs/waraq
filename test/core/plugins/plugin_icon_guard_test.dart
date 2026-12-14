// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Whether an extension's icon can be fetched from the repo it came with.
//
// Everything a repository serves sits on the host the user typed when
// they added it: the manifest, `plugin.js`, and the icon beside them.
// The exemption that lets a self-hosted repo install was added to the
// CODE fetch only, so on such a repo the plugin installed and its icon
// was refused by the guard and never cached — silently, because
// `saveIcon` is best-effort by contract and swallows every failure.
//
// The exemption stays narrow: the repo's own host, nothing else.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/network/url_guard.dart';

void main() {
  group('trustedHostsFor', () {
    test('yields the host of a repo URL', () {
      expect(trustedHostsFor('http://192.168.1.50:8080/index.min.json'), {
        '192.168.1.50',
      });
    });

    test('lower-cases, so the set comparison matches', () {
      // `pluginUrlRejectionReason` lower-cases the host it checks; a
      // mixed-case repo URL would otherwise never match.
      expect(trustedHostsFor('https://Repo.Example.TEST/i.json'), {
        'repo.example.test',
      });
    });

    test('an unusable URL trusts nothing', () {
      expect(trustedHostsFor(null), isEmpty);
      expect(trustedHostsFor(''), isEmpty);
      expect(trustedHostsFor('not a url'), isEmpty);
      expect(trustedHostsFor('file:///etc/passwd'), isEmpty);
    });
  });

  group('the icon URL of a self-hosted repo', () {
    const repo = 'http://192.168.1.50:8080/index.min.json';

    test('is allowed when it sits on the repo host', () {
      expect(
        pluginUrlRejectionReason(
          'http://192.168.1.50:8080/icons/p.png',
          trustedHosts: trustedHostsFor(repo),
        ),
        isNull,
        reason: 'the icon beside an installable plugin was refused',
      );
    });

    test('is refused without the exemption', () {
      // What the code did before: the guard ran with no trusted host, so
      // this returned a rejection and the icon was never cached.
      expect(
        pluginUrlRejectionReason('http://192.168.1.50:8080/icons/p.png'),
        isNotNull,
      );
    });

    test('does NOT open a different private address', () {
      // The boundary. A repo on a LAN address is trusted for ITS host.
      expect(
        pluginUrlRejectionReason(
          'http://169.254.169.254/latest/meta',
          trustedHosts: trustedHostsFor(repo),
        ),
        isNotNull,
        reason: 'a trusted repo became a route to the metadata endpoint',
      );
      expect(
        pluginUrlRejectionReason(
          'http://127.0.0.1/x.png',
          trustedHosts: trustedHostsFor(repo),
        ),
        isNotNull,
      );
    });

    test('does NOT exempt the scheme rule', () {
      expect(
        pluginUrlRejectionReason(
          'file://192.168.1.50/icon.png',
          trustedHosts: trustedHostsFor(repo),
        ),
        isNotNull,
      );
    });
  });

  group('the shapes a local dev server actually takes', () {
    // A repo served off the developer's own machine is reached by
    // whichever of these the phone can route to, and all three are
    // blocked hosts by default.
    for (final repo in [
      'http://192.168.1.50:8080/index.min.json', // LAN IP
      'http://localhost:8080/index.min.json', // adb reverse
      'http://10.0.2.2:8080/index.min.json', // emulator host alias
    ]) {
      test('$repo can serve its own icons', () {
        final host = Uri.parse(repo).host;
        expect(
          pluginUrlRejectionReason(
            'http://$host:8080/icons/p.png',
            trustedHosts: trustedHostsFor(repo),
          ),
          isNull,
        );
        // And is still blocked for anyone who did not name it.
        expect(
          pluginUrlRejectionReason('http://$host:8080/icons/p.png'),
          isNotNull,
        );
      });
    }
  });

  group('a public repo is unaffected', () {
    test('its icon was never blocked and still is not', () {
      const repo = 'https://raw.githubusercontent.com/u/r/main/index.min.json';
      expect(
        pluginUrlRejectionReason(
          'https://raw.githubusercontent.com/u/r/main/icons/p.png',
          trustedHosts: trustedHostsFor(repo),
        ),
        isNull,
      );
    });
  });
}
