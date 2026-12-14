// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Which novels a library update checks — Mihon's rules, pinned.
//
// Every one of these is silent when wrong: a novel that should be checked
// simply never gets new chapters, or one that should be left alone keeps
// costing its site a request per sweep. Nothing errors either way.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/settings/update_preferences.dart';
import 'package:novel/features/updates/data/library_update_rules.dart';

NovelEntity _novel({
  int id = 1,
  String sourceId = 'src',
  String? title,
  String? status,
  DateTime? nextUpdate,
}) => NovelEntity(
  id: id,
  sourceId: sourceId,
  url: 'https://example.test/$id',
  title: title ?? 'Novel $id',
  status: status,
  inLibrary: true,
  unreadCount: 0,
  isManga: false,
  nextUpdate: nextUpdate,
);

UpdateCandidate _candidate({
  int id = 1,
  String sourceId = 'src',
  String? title,
  String? status,
  DateTime? nextUpdate,
  Set<int> categories = const {},
  int total = 10,
  int read = 10,
}) => UpdateCandidate(
  novel: _novel(
    id: id,
    sourceId: sourceId,
    title: title,
    status: status,
    nextUpdate: nextUpdate,
  ),
  categoryIds: categories,
  totalChapters: total,
  readChapters: read,
);

void main() {
  final now = DateTime(2026, 12, 10, 12);

  group('SmartUpdateRule storage', () {
    test('never written means Mihon defaults: all four on', () {
      expect(SmartUpdateRule.decode(null), SmartUpdateRule.defaults);
      expect(SmartUpdateRule.defaults, SmartUpdateRule.values.toSet());
    });

    test('an empty value is the user turning every rule off', () {
      // Snapping back to the defaults would silently undo the choice.
      expect(SmartUpdateRule.decode(''), isEmpty);
    });

    test('round-trips and ignores unknown keys', () {
      const rules = {SmartUpdateRule.skipUnread, SmartUpdateRule.skipNotDue};
      expect(SmartUpdateRule.decode(SmartUpdateRule.encode(rules)), rules);
      expect(SmartUpdateRule.decode('unread,bogus'), {
        SmartUpdateRule.skipUnread,
      });
    });
  });

  group('CategoryScope', () {
    test('unrestricted allows everything, uncategorized included', () {
      const scope = CategoryScope();
      expect(scope.isUnrestricted, isTrue);
      expect(scope.allows({1}), isTrue);
      expect(scope.allows({}), isTrue);
    });

    test('include limits to those categories', () {
      const scope = CategoryScope(included: {1});
      expect(scope.allows({1, 2}), isTrue);
      expect(scope.allows({2}), isFalse);
      expect(scope.allows({}), isFalse);
    });

    test('exclude wins over include', () {
      const scope = CategoryScope(included: {1}, excluded: {2});
      expect(scope.allows({1, 2}), isFalse);
    });

    test('a novel in no category is the uncategorized pseudo-category', () {
      const inc = CategoryScope(included: {CategoryScope.uncategorized});
      const exc = CategoryScope(excluded: {CategoryScope.uncategorized});
      expect(inc.allows({}), isTrue);
      expect(inc.allows({3}), isFalse);
      expect(exc.allows({}), isFalse);
      expect(exc.allows({3}), isTrue);
    });

    test('withCategory moves a category between the three states', () {
      var scope = const CategoryScope();
      scope = scope.withCategory(1, include: true);
      expect(scope, const CategoryScope(included: {1}));
      scope = scope.withCategory(1, exclude: true);
      expect(scope, const CategoryScope(excluded: {1}));
      scope = scope.withCategory(1);
      expect(scope, const CategoryScope());
    });

    test('restrictedTo drops deleted categories, keeps uncategorized', () {
      const scope = CategoryScope(included: {0, 1, 9}, excluded: {8});
      expect(scope.restrictedTo({1}), const CategoryScope(included: {0, 1}));
    });

    test('round-trips; corrupt widens to unrestricted, never narrows', () {
      const scope = CategoryScope(included: {3, 1}, excluded: {2});
      expect(CategoryScope.decode(scope.encode()), scope);
      expect(CategoryScope.decode('{not json'), const CategoryScope());
      expect(CategoryScope.decode('[1,2]'), const CategoryScope());
      expect(CategoryScope.decode(null), const CategoryScope());
    });
  });

  group('skipReasonFor', () {
    final all = SmartUpdateRule.defaults;

    test('a finished, ongoing, due novel is checked', () {
      expect(skipReasonFor(_candidate(status: 'ongoing'), all, now), isNull);
    });

    test('completed is skipped, whatever the casing', () {
      expect(
        skipReasonFor(_candidate(status: 'Completed'), all, now),
        SkipReason.completed,
      );
    });

    test('unread chapters skip', () {
      expect(skipReasonFor(_candidate(read: 4), all, now), SkipReason.unread);
    });

    test('not started is reported as such when unread is off', () {
      final rules = {SmartUpdateRule.skipNotStarted};
      expect(
        skipReasonFor(_candidate(read: 0), rules, now),
        SkipReason.notStarted,
      );
      // A novel with no chapters yet has nothing to start.
      expect(skipReasonFor(_candidate(total: 0, read: 0), rules, now), isNull);
    });

    test('not due: prediction more than the grace day away', () {
      expect(
        skipReasonFor(
          _candidate(nextUpdate: now.add(const Duration(days: 3))),
          all,
          now,
        ),
        SkipReason.notDue,
      );
      // Within a day of the prediction it is due.
      expect(
        skipReasonFor(
          _candidate(nextUpdate: now.add(const Duration(hours: 20))),
          all,
          now,
        ),
        isNull,
      );
      // No prediction yet: always due.
      expect(skipReasonFor(_candidate(), all, now), isNull);
    });

    test('Mihon order: completed is reported before unread', () {
      expect(
        skipReasonFor(_candidate(status: 'completed', read: 0), all, now),
        SkipReason.completed,
      );
    });

    test('with every rule off nothing is skipped', () {
      expect(
        skipReasonFor(
          _candidate(
            status: 'completed',
            read: 0,
            nextUpdate: now.add(const Duration(days: 9)),
          ),
          const {},
          now,
        ),
        isNull,
      );
    });
  });

  group('selectTargets', () {
    final library = [
      _candidate(id: 1, categories: {1}),
      _candidate(id: 2, categories: {2}),
      _candidate(id: 3),
      _candidate(id: 4, categories: {1, 2}),
    ];
    List<int> ids(List<UpdateCandidate> l) => [for (final c in l) c.novel.id];

    test('library request honours the scope', () {
      expect(
        ids(
          selectTargets(
            library,
            const LibraryUpdateRequest.library(),
            const CategoryScope(excluded: {2}),
          ),
        ),
        [1, 3],
      );
    });

    test('a category request ignores the scope (as Mihon does)', () {
      expect(
        ids(
          selectTargets(
            library,
            const LibraryUpdateRequest.category(2),
            const CategoryScope(excluded: {2}),
          ),
        ),
        [2, 4],
      );
    });

    test('the uncategorized tab means novels in no category', () {
      expect(
        ids(
          selectTargets(
            library,
            const LibraryUpdateRequest.category(CategoryScope.uncategorized),
            const CategoryScope(),
          ),
        ),
        [3],
      );
    });

    test('explicit novels bypass the scope', () {
      final request = LibraryUpdateRequest.novels(const {2, 9});
      expect(request.isExplicit, isTrue);
      expect(
        ids(
          selectTargets(library, request, const CategoryScope(excluded: {2})),
        ),
        [2],
      );
    });
  });

  group('groupBySource', () {
    test('biggest source first, each source by title', () {
      final groups = groupBySource([
        _candidate(id: 1, sourceId: 'small', title: 'b'),
        _candidate(id: 2, sourceId: 'big', title: 'Zeta'),
        _candidate(id: 3, sourceId: 'big', title: 'alpha'),
        _candidate(id: 4, sourceId: 'big', title: 'Mid'),
      ]);
      expect(
        [for (final g in groups) g.first.novel.sourceId],
        ['big', 'small'],
      );
      expect(
        [for (final c in groups.first) c.novel.title],
        ['alpha', 'Mid', 'Zeta'],
      );
    });

    test('ties keep a stable order', () {
      final a = groupBySource([
        _candidate(id: 1, sourceId: 'b'),
        _candidate(id: 2, sourceId: 'a'),
      ]);
      expect([for (final g in a) g.first.novel.sourceId], ['a', 'b']);
    });
  });
}
