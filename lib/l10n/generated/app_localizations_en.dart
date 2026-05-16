// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Novel';

  @override
  String get tabLibrary => 'Library';

  @override
  String get tabUpdates => 'Updates';

  @override
  String get tabHistory => 'History';

  @override
  String get tabBrowse => 'Browse';

  @override
  String get tabMore => 'More';

  @override
  String get browseTabSources => 'Sources';

  @override
  String get browseTabExtensions => 'Extensions';

  @override
  String get browseTabMigrate => 'Migrate';

  @override
  String get sourceDetailPopular => 'Popular';

  @override
  String get sourceDetailLatest => 'Latest';

  @override
  String get sourceDetailSearch => 'Search';

  @override
  String get sourceDetailFilter => 'Filter';

  @override
  String get sourceDetailFilterEmpty => 'This source has no filters yet.';

  @override
  String get sourceDetailFilterPhaseHint =>
      'Per-source filters land in Phase 5 alongside the plugin settings system (ARCHITECTURE.md §22).';

  @override
  String get sourceDetailSearchHint => 'Search this source…';

  @override
  String get sourceDetailSearchEmpty => 'Type to search this source.';

  @override
  String get sourceDetailEmptyResults => 'No novels found.';

  @override
  String get sourceDetailLoadFailed => 'Couldn\'t load novels.';

  @override
  String get sourceDetailRetry => 'Retry';

  @override
  String get sourceDetailRefreshFailed =>
      'Couldn\'t refresh — showing previous results.';

  @override
  String get sourceDetailLoadMoreFailed => 'Couldn\'t load more.';

  @override
  String get sourceDetailSlowSource => 'This source is slow — still waiting…';

  @override
  String get sourceDetailPluginErrorTitle => 'This source returned bad data';

  @override
  String get sourceDetailPluginErrorMessage =>
      'The plugin failed or returned an unexpected shape. You can disable it for now.';

  @override
  String get sourceDetailDisablePlugin => 'Disable plugin';

  @override
  String get sourceDetailDismiss => 'Dismiss';

  @override
  String get novelDetailsAddToLibrary => 'Add to library';

  @override
  String get novelDetailsInLibrary => 'In library';

  @override
  String get novelDetailsDescription => 'Description';

  @override
  String get novelDetailsChapters => 'Chapters';

  @override
  String get novelDetailsExpand => 'Read more';

  @override
  String get novelDetailsCollapse => 'Show less';

  @override
  String get novelDetailsLoadFailed => 'Couldn\'t load this novel.';

  @override
  String get novelDetailsRefreshFailed =>
      'Couldn\'t refresh — showing previous data.';

  @override
  String get novelDetailsNoChapters => 'No chapters yet.';

  @override
  String get novelDetailsReaderComing => 'Reader coming in Phase 3';

  @override
  String get novelStatusOngoing => 'Ongoing';

  @override
  String get novelStatusCompleted => 'Completed';

  @override
  String get novelStatusHiatus => 'Hiatus';

  @override
  String get novelStatusUnknown => 'Unknown';

  @override
  String get libraryEmptyTitle => 'Your library is empty';

  @override
  String get libraryEmptySubtitle =>
      'Add a novel from Browse to start your collection.';

  @override
  String get libraryBrowseSources => 'Browse Sources';

  @override
  String get libraryLoadFailed => 'Couldn\'t load your library.';
}
