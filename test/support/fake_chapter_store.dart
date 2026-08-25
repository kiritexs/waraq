// A no-op [ChapterStore] for tests to extend.
//
// WHY THIS EXISTS
// ---------------
// Test fakes that `implements ChapterStore` break the moment the
// interface gains a member — which it has three times in as many
// sessions (`usageBytes`, `readNovelIndex`, `listRoot`/`listIn`/
// `readBytes`). Each time, unrelated suites stopped COMPILING and had to
// be patched one by one.
//
// Extending this instead means a new member breaks only here. The
// defaults are the boring ones (empty, null, no-op), so a subclass
// overrides just the behaviour its test is actually about — which also
// makes each fake read as "this is the one thing that matters".

import 'package:novel/features/downloads/data/chapter_store.dart';

class FakeChapterStore implements ChapterStore {
  @override
  bool get isReady => true;

  @override
  String get displayLocation => 'fake';

  @override
  Future<String?> writeChapter(ChapterRef ref, String text) async => null;

  @override
  Future<String?> readChapter(String locator) async => null;

  @override
  Future<List<int>?> readBytes(String locator) async => null;

  @override
  Future<void> deleteChapter(String locator) async {}

  @override
  Future<List<DetectedChapter>> scan() async => const [];

  @override
  Future<String?> writeAuxFile(List<String> segments, List<int> bytes) async =>
      null;

  @override
  Future<List<String>> listAux(String dirName) async => const [];

  @override
  Future<void> deleteAux(String locator) async {}

  @override
  Future<List<StoredEntry>> listRoot(String dirName) async => const [];

  @override
  Future<List<StoredEntry>> listIn(String dirLocator) async => const [];

  @override
  Future<String?> readNovelIndex(String novelDirLocator) async => null;

  @override
  Future<int> usageBytes() async => 0;
}
