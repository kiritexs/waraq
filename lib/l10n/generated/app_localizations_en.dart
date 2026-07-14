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
  String get novelTitleCopied => 'Title copied to clipboard';

  @override
  String get migrateEmpty => 'No sources have library novels yet.';

  @override
  String get migrateSelectSource => 'Choose a source to move novels away from.';

  @override
  String migrateSourceCount(int count) {
    return '$count in library';
  }

  @override
  String get migrateNoLibraryHere => 'No library novels from this source.';

  @override
  String migrateSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get migrateSelectAll => 'All';

  @override
  String get migrateClearSelection => 'None';

  @override
  String get migrateToButton => 'Migrate to…';

  @override
  String get migratePickTargetTitle => 'Migrate to which source?';

  @override
  String get migrateNoTargets => 'Install another source to migrate to.';

  @override
  String migrateMatchingProgress(int current, int total) {
    return 'Finding matches… $current/$total';
  }

  @override
  String get migrateNoMatch => 'No match';

  @override
  String get migratePickMatchTitle => 'Choose a match';

  @override
  String migrateStartButton(int count) {
    return 'Migrate $count';
  }

  @override
  String migrateRunningProgress(int current, int total) {
    return 'Migrating… $current/$total';
  }

  @override
  String get migrateSummaryHeading => 'Migration complete';

  @override
  String migrateSummaryMigrated(int count) {
    return '$count migrated';
  }

  @override
  String migrateSummarySkipped(int count) {
    return '$count skipped';
  }

  @override
  String migrateSummaryFailed(int count) {
    return '$count failed';
  }

  @override
  String get migrateDone => 'Done';

  @override
  String get globalSearchHint => 'Search all sources…';

  @override
  String get globalSearchPrompt => 'Search across every installed source.';

  @override
  String get globalSearchNoSources =>
      'No sources installed. Add one from Extensions.';

  @override
  String get globalSearchSourceError => 'Couldn\'t load';

  @override
  String get globalSearchSourceEmpty => 'No results';

  @override
  String get commonClear => 'Clear';

  @override
  String get pressBackAgainToExit => 'Press back again to exit';

  @override
  String get sourceDetailSearch => 'Search';

  @override
  String get sourceWebViewOpen => 'Open in WebView';

  @override
  String get sourceWebViewSignedIn => 'Signed in — session saved';

  @override
  String get sourceWebViewUnavailable => 'Couldn\'t open this source\'s site';

  @override
  String get webViewDone => 'Done';

  @override
  String get webViewSignInHint =>
      'Sign in to the site, then tap Done. Your login is saved for this source.';

  @override
  String get sourceDetailFilter => 'Filter';

  @override
  String get sourceDetailFilterEmpty => 'This source has no filters.';

  @override
  String get sourceDetailFilterPhaseHint =>
      'Browse the Popular or Latest tab instead.';

  @override
  String get sourceDetailFilterButton => 'Filters';

  @override
  String get sourceDetailFilterApply => 'Apply';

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
  String get novelDetailsContinue => 'Continue';

  @override
  String get novelDetailsStartReading => 'Start reading';

  @override
  String get chapterOptionsTitle => 'Chapters';

  @override
  String get chapterOptionsTooltip => 'Filter, sort & display';

  @override
  String get chapterOptionsFilter => 'Filter';

  @override
  String get chapterOptionsSort => 'Sort';

  @override
  String get chapterOptionsDisplay => 'Display';

  @override
  String get chapterFilterUnread => 'Unread';

  @override
  String get chapterFilterDownloaded => 'Downloaded';

  @override
  String get chapterFilterBookmarked => 'Bookmarked';

  @override
  String get chapterSortBySource => 'By source';

  @override
  String get chapterSortByNumber => 'By chapter number';

  @override
  String get chapterDisplaySourceTitle => 'Source title';

  @override
  String get chapterDisplayChapterNumber => 'Chapter number';

  @override
  String chapterNumberLabel(String number) {
    return 'Chapter $number';
  }

  @override
  String get chapterSearchTooltip => 'Search chapters';

  @override
  String get chapterSearchHint => 'Search by name or number';

  @override
  String get chapterSearchNoResults => 'No chapters match your search';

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
  String get novelStatusLicensed => 'Licensed';

  @override
  String get novelStatusPublishingFinished => 'Publishing finished';

  @override
  String get novelStatusCancelled => 'Cancelled';

  @override
  String get chapterActionMarkRead => 'Mark as read';

  @override
  String get chapterActionMarkUnread => 'Mark as unread';

  @override
  String get chapterActionBookmark => 'Add bookmark';

  @override
  String get chapterActionUnbookmark => 'Remove bookmark';

  @override
  String get chapterActionMarkPreviousRead => 'Mark previous as read';

  @override
  String chapterSelectionTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get chapterSelectionSelectAll => 'Select all';

  @override
  String get chapterSelectionInvert => 'Invert selection';

  @override
  String get chapterSelectionExit => 'Exit selection';

  @override
  String get chapterActionDownload => 'Download';

  @override
  String get chapterDownloadQueued => 'Cancel download';

  @override
  String get chapterDownloadDownloading => 'Cancel download';

  @override
  String get chapterDownloadRemove => 'Remove download';

  @override
  String get chapterDownloadRemoveConfirmTitle => 'Remove downloaded chapter?';

  @override
  String get chapterDownloadRemoveConfirmBody =>
      'The downloaded file will be deleted. You can re-download it later if needed.';

  @override
  String get chapterDownloadRetry => 'Retry download';

  @override
  String get chapterDownloadNextTooltip => 'Download next unread';

  @override
  String get chapterDownloadNextTitle => 'Download next unread';

  @override
  String chapterDownloadNextCount(int count) {
    return 'Next $count';
  }

  @override
  String get chapterDownloadNextCustom => 'Custom…';

  @override
  String get chapterDownloadNextCustomTitle => 'How many chapters?';

  @override
  String get chapterDownloadNextCustomHint => 'Number of chapters';

  @override
  String get chapterDownloadNextConfirm => 'Download';

  @override
  String get chapterDownloadNextNone => 'No unread chapters left to download';

  @override
  String chapterDownloadNextQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Downloading $count chapters',
      one: 'Downloading 1 chapter',
    );
    return '$_temp0';
  }

  @override
  String get commonCancel => 'Cancel';

  @override
  String get chapterSwipeMarkRead => 'Mark as read';

  @override
  String get chapterSwipeBookmark => 'Bookmark';

  @override
  String get pluginReposSectionTitle => 'Plugin repositories';

  @override
  String get pluginReposExplainer =>
      'Add a GitHub raw URL pointing at an `index.min.json` to pull installable plugins.';

  @override
  String get pluginReposAddAction => 'Add repo URL';

  @override
  String get pluginReposAddDialogTitle => 'Add plugin repository';

  @override
  String get pluginReposAddDialogHint =>
      'https://raw.githubusercontent.com/.../index.min.json';

  @override
  String get pluginReposAddFailed => 'Couldn\'t read manifest at that URL.';

  @override
  String get pluginReposCancel => 'Cancel';

  @override
  String get pluginReposSyncNow => 'Sync now';

  @override
  String get pluginReposSyncing => 'Syncing…';

  @override
  String get pluginReposSyncFailed =>
      'Sync failed — leaving cached manifest in place.';

  @override
  String get pluginReposLastSyncedNever => 'Not synced yet';

  @override
  String get pluginReposLastSyncedJust => 'Synced just now';

  @override
  String get pluginReposRemove => 'Remove repository';

  @override
  String get pluginReposRemoveConfirmTitle => 'Remove this repository?';

  @override
  String get pluginReposRemoveConfirmBody =>
      'Plugins you already installed from this repo stay installed — they just won\'t receive updates from here anymore.';

  @override
  String get pluginReposEmpty => 'No plugin repositories yet.';

  @override
  String get availablePluginsSection => 'Available';

  @override
  String get availablePluginsEmpty =>
      'No new plugins to install — add a repository to see plugins listed here.';

  @override
  String get availablePluginsInstall => 'Install';

  @override
  String get availablePluginsInstalling => 'Installing…';

  @override
  String get availablePluginsInstallFailed =>
      'Install failed — checksum mismatch or network error.';

  @override
  String get availablePluginsAlreadyInstalled => 'Installed';

  @override
  String get availablePluginsUpdate => 'Update';

  @override
  String get pluginSettingsTitle => 'Plugin settings';

  @override
  String get pluginSettingsSave => 'Save';

  @override
  String get pluginSettingsCancel => 'Cancel';

  @override
  String get pluginSettingsResetDefaults => 'Reset to defaults';

  @override
  String get pluginSettingsMenuItem => 'Settings';

  @override
  String get pluginSettingsSaveFailed =>
      'Couldn\'t save settings — please try again.';

  @override
  String get moreSettings => 'Settings';

  @override
  String get moreAbout => 'About';

  @override
  String get moreAboutTagline => 'Version, license, source code';

  @override
  String get aboutLicense => 'License';

  @override
  String get aboutSourceCode => 'Source code';

  @override
  String get aboutCopyright => 'Copyright';

  @override
  String get aboutCopiedToClipboard => 'Link copied to clipboard';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsAppearanceSubtitle => 'Theme, dark mode, AMOLED';

  @override
  String get settingsContent => 'Content';

  @override
  String get settingsContentSubtitle => 'NSFW filter, language defaults';

  @override
  String get settingsAdvanced => 'Advanced';

  @override
  String get settingsAdvancedSubtitle => 'User-Agent, network';

  @override
  String get settingsUserAgentTitle => 'Default User-Agent';

  @override
  String get settingsUserAgentDescription =>
      'Sent with every source request. Some sites (e.g. behind Cloudflare) only respond to a real browser\'s User-Agent — paste your browser\'s here if a source keeps failing. Leave it as the default unless you need to change it.';

  @override
  String get settingsUserAgentSave => 'Save';

  @override
  String get settingsUserAgentReset => 'Reset to default';

  @override
  String get settingsUserAgentSaved => 'User-Agent saved';

  @override
  String get settingsShowNsfwSources => 'Show NSFW sources';

  @override
  String get settingsShowNsfwSourcesSubtitle =>
      'When OFF, 18+ plugins are hidden from Sources and the Available list. Library novels stay visible.';

  @override
  String get themeModeSystem => 'System default';

  @override
  String get themeModeSystemSubtitle =>
      'Follow the device\'s light/dark setting';

  @override
  String get themeModeLight => 'Light';

  @override
  String get themeModeDark => 'Dark';

  @override
  String get themeModeAmoled => 'AMOLED Black';

  @override
  String get themeModeAmoledSubtitle =>
      'Pure-black surfaces — saves power on OLED displays';

  @override
  String get settingsAppearanceThemeSection => 'Theme';

  @override
  String get settingsAppearanceLanguageSection => 'Language';

  @override
  String get settingsAppearanceReaderSection => 'Reader';

  @override
  String get readerThemeFollowApp => 'Follow app theme';

  @override
  String get readerThemeFollowAppSubtitle =>
      'Use the same colours as the rest of the app';

  @override
  String get readerThemeLight => 'Light';

  @override
  String get readerThemeSepia => 'Sepia';

  @override
  String get readerThemeDark => 'Dark';

  @override
  String get readerThemeAmoled => 'AMOLED Black';

  @override
  String get readerSettingsTitle => 'Reader settings';

  @override
  String get readerSettingsFontSize => 'Font size';

  @override
  String get readerSettingsLineHeight => 'Line height';

  @override
  String get readerSettingsTypographySection => 'Typography';

  @override
  String get settingsReader => 'Reader';

  @override
  String get settingsReaderSubtitle => 'Reader theme, font size, line height';

  @override
  String get readerSettingsLayoutSection => 'Layout';

  @override
  String get readerSettingsParagraphSpacing => 'Paragraph spacing';

  @override
  String get readerSettingsTextAlign => 'Text alignment';

  @override
  String get readerTextAlignStart => 'Start';

  @override
  String get readerTextAlignJustify => 'Justify';

  @override
  String get readerSettingsMargin => 'Margin';

  @override
  String get readerMarginNarrow => 'Narrow';

  @override
  String get readerMarginNormal => 'Normal';

  @override
  String get readerMarginWide => 'Wide';

  @override
  String get readerChaptersTitle => 'Chapters';

  @override
  String get readerChaptersOne => 'chapter';

  @override
  String get readerChaptersMany => 'chapters';

  @override
  String get localeSystem => 'System default';

  @override
  String get localeSystemSubtitle => 'Follow the device\'s language setting';

  @override
  String get libraryEmptyTitle => 'Your library is empty';

  @override
  String get libraryEmptySubtitle =>
      'Add a novel from Browse to start your collection.';

  @override
  String get libraryBrowseSources => 'Browse Sources';

  @override
  String get libraryLoadFailed => 'Couldn\'t load your library.';

  @override
  String get librarySearch => 'Search library';

  @override
  String get librarySearchHint => 'Search your library';

  @override
  String get librarySearchClose => 'Close search';

  @override
  String librarySearchNoResults(String query) {
    return 'No novels match \"$query\".';
  }

  @override
  String get librarySort => 'Sort';

  @override
  String get librarySortTitle => 'Title';

  @override
  String get librarySortDateAdded => 'Date added';

  @override
  String get librarySortLastRead => 'Last read';

  @override
  String get libraryViewModeSwitchToList => 'List view';

  @override
  String get libraryViewModeSwitchToGrid => 'Grid view';

  @override
  String get libraryFilterTitle => 'Filter library';

  @override
  String get libraryFilterReadStatus => 'Read status';

  @override
  String get libraryFilterReadAll => 'All';

  @override
  String get libraryFilterReadHasUnread => 'Has unread';

  @override
  String get libraryFilterReadAllRead => 'All read';

  @override
  String get libraryFilterStatus => 'Status';

  @override
  String get libraryFilterLanguage => 'Language';

  @override
  String get libraryFilterSource => 'Source';

  @override
  String get libraryFilterReset => 'Reset filters';

  @override
  String get libraryFilterNoResults => 'No novels match the current filters.';

  @override
  String get libraryContinueReading => 'Continue reading';

  @override
  String get libraryCategoryAll => 'All';

  @override
  String get librarySelectionClose => 'Close selection';

  @override
  String librarySelectionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString selected',
      one: '$countString selected',
    );
    return '$_temp0';
  }

  @override
  String get librarySelectionAll => 'Select all';

  @override
  String get librarySelectionInvert => 'Invert selection';

  @override
  String get librarySelectionRemove => 'Remove from library';

  @override
  String get librarySelectionMoveToCategory => 'Move to category';

  @override
  String get categoriesTitle => 'Categories';

  @override
  String get categoriesAdd => 'Add category';

  @override
  String get categoriesRename => 'Rename category';

  @override
  String get categoriesNameHint => 'Category name';

  @override
  String get categoriesDelete => 'Delete';

  @override
  String categoriesDeleteTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get categoriesDeleteBody =>
      'Novels in this category stay in your library — they just lose the tag.';

  @override
  String get categoriesEmptyTitle => 'No categories yet';

  @override
  String get categoriesEmptyBody =>
      'Add a category to organise your library — Reading, Plan to read, Finished, etc.';

  @override
  String get readerLoadFailed => 'Couldn\'t load this chapter.';

  @override
  String get readerRefreshFailed =>
      'Couldn\'t refresh — showing previous text.';

  @override
  String get readerNoContent => 'This chapter is empty.';

  @override
  String get readerOpenNovel => 'Novel page';

  @override
  String get readerRetry => 'Retry';

  @override
  String get historyEmptyTitle => 'No reading history yet';

  @override
  String get historyEmptySubtitle =>
      'Open a chapter in your library and the History tab will track it for you.';

  @override
  String get historyClearAll => 'Clear history';

  @override
  String get historyClearConfirmTitle => 'Clear reading history?';

  @override
  String get historyClearConfirmBody =>
      'This removes every entry from your reading history. Your library and chapter read-state are not affected.';

  @override
  String get historyGroupToday => 'Today';

  @override
  String get historyGroupYesterday => 'Yesterday';

  @override
  String get historyGroupThisWeek => 'Earlier this week';

  @override
  String get historyGroupEarlier => 'Earlier';

  @override
  String get updatesEmptyTitle => 'No new chapters';

  @override
  String get updatesEmptySubtitle =>
      'Pull to refresh — we\'ll check your library for new chapters.';

  @override
  String get updatesRefreshing => 'Checking for updates…';

  @override
  String get updatesRefreshFailed => 'Some sources didn\'t respond.';

  @override
  String get updatesLoadFailed => 'Couldn\'t load updates.';

  @override
  String updatesRefreshedAgo(String ago) {
    return 'Refreshed $ago';
  }

  @override
  String get updatesRefreshedJustNow => 'just now';

  @override
  String get updatesRefreshedNever =>
      'Pull down or tap refresh to check for updates';

  @override
  String get updatesNewBadge => 'NEW';

  @override
  String get moreDownloads => 'Downloads';

  @override
  String get moreDownloadsSubtitle => 'Manage your chapter downloads';

  @override
  String get downloadsQueueTitle => 'Downloads';

  @override
  String get downloadsLoadFailed => 'Couldn\'t load downloads.';

  @override
  String get downloadsEmptyTitle => 'No downloads yet';

  @override
  String get downloadsEmptyBody =>
      'Chapters you download for offline reading appear here.';

  @override
  String get downloadsSectionDownloading => 'Downloading';

  @override
  String get downloadsSectionQueued => 'Queued';

  @override
  String get downloadsSectionFailed => 'Failed';

  @override
  String get downloadsSectionCancelled => 'Cancelled';

  @override
  String get downloadsSectionDone => 'Completed';

  @override
  String get downloadsClearCompleted => 'Clear completed';

  @override
  String get downloadsClearCompletedConfirmTitle =>
      'Clear completed downloads?';

  @override
  String get downloadsClearCompletedConfirmBody =>
      'All completed download files will be deleted. You can re-download chapters later.';

  @override
  String downloadsChapterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters',
      one: '$count chapter',
    );
    return '$_temp0';
  }

  @override
  String get downloadsBulkDeleteTooltip =>
      'Delete all downloads for this novel';

  @override
  String get downloadsBulkCancelTooltip => 'Cancel all for this novel';

  @override
  String get downloadsBulkRetryTooltip => 'Retry all for this novel';

  @override
  String get downloadsBulkDeleteConfirmTitle => 'Delete all downloads?';

  @override
  String downloadsBulkDeleteConfirmBody(String novelTitle) {
    return 'Every downloaded chapter for \"$novelTitle\" will be removed. You can re-download them later.';
  }

  @override
  String get routeNotFound => 'Page not found';

  @override
  String get routeNotFoundGoHome => 'Go to Library';

  @override
  String get errorNoConnection =>
      'No internet connection. Check your connection and try again.';

  @override
  String get networkRetrying => 'Retrying…';

  @override
  String get cloudflareTitle => 'Protected by Cloudflare';

  @override
  String get cloudflareBody =>
      'This source is behind a Cloudflare check. Solve it once in your browser, then paste the clearance below to continue.';

  @override
  String get cloudflareSolve => 'Solve Cloudflare';

  @override
  String get cloudflareOpenInBrowser => 'Open in browser';

  @override
  String get cloudflareStep1 =>
      '1. Open the site in your browser and wait for the \"Just a moment…\" check to finish.';

  @override
  String get cloudflareStep2 =>
      '2. Open DevTools (F12) → Application → Cookies, and copy the value of the cf_clearance cookie.';

  @override
  String get cloudflareStep3 =>
      '3. Paste the cf_clearance value below. The User-Agent is pre-filled to match the app — only change it if you solved in a browser with a different one.';

  @override
  String get cloudflareClearanceLabel => 'cf_clearance cookie value';

  @override
  String get cloudflareUserAgentLabel => 'User-Agent';

  @override
  String get cloudflareTest => 'Test connection';

  @override
  String get cloudflareApply => 'Save & retry';

  @override
  String get cloudflareTestSuccess => 'Clearance works — you\'re through.';

  @override
  String get cloudflareTestStillChallenged =>
      'Still challenged — double-check the cookie and User-Agent match the browser you solved it in.';

  @override
  String get cloudflareTestNetworkError =>
      'Couldn\'t reach the source to test. Check your connection.';

  @override
  String get cloudflareMissingFields =>
      'Paste both the cf_clearance value and the User-Agent.';

  @override
  String get cloudflareCouldNotOpen =>
      'Couldn\'t open a browser on this device.';

  @override
  String get cloudflareWebViewHint =>
      'Complete the check below — this closes automatically once you\'re through.';

  @override
  String get cloudflareApplying => 'Applying…';

  @override
  String get pluginErrorBannerBody =>
      'This source isn\'t responding correctly — it may be broken or out of date.';

  @override
  String get pluginErrorDisable => 'Disable source';

  @override
  String get pluginErrorDismiss => 'Dismiss';

  @override
  String get pluginErrorDisabled =>
      'Source disabled. Re-enable it from Browse → Extensions.';
}
