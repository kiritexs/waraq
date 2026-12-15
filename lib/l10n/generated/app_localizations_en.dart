// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Waraq';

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
      'This source isn\'t responding correctly. You can disable it for now.';

  @override
  String get sourceDetailDisablePlugin => 'Disable source';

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
  String get pluginReposSectionTitle => 'Extension repositories';

  @override
  String get pluginReposExplainer =>
      'Add a GitHub raw URL pointing at an index.min.json to pull installable extensions.';

  @override
  String get pluginReposAddAction => 'Add repo URL';

  @override
  String get pluginReposAddDialogTitle => 'Add extension repository';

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
  String get pluginReposEmpty => 'No extension repositories yet.';

  @override
  String get availablePluginsSection => 'Available';

  @override
  String get availablePluginsEmptyForFilter =>
      'No extensions in the languages you picked. Change the filter to see the rest.';

  @override
  String get availablePluginsEmpty =>
      'No new extensions to install — add a repository to see extensions listed here.';

  @override
  String get availablePluginsInstall => 'Install';

  @override
  String get onboardingRestoreTitle => 'Have you used Waraq before?';

  @override
  String get onboardingRestoreBody =>
      'If you have a backup from another device, restore it now and your library, history and settings come back with it.';

  @override
  String get onboardingRestoreFresh => 'Start fresh';

  @override
  String get onboardingRestoreFreshSubtitle => 'Set everything up from scratch';

  @override
  String get onboardingRestoreFromBackup => 'Restore a backup';

  @override
  String get onboardingRestoreFromBackupSubtitle => 'Pick a .waraq backup file';

  @override
  String get onboardingRestoreAlreadyDone =>
      'The backup is already restored — carry on to finish setting up.';

  @override
  String get onboardingRestoreStorageNote =>
      'You will still be asked for a download folder — a backup doesn\'t carry one, because it names a folder on the device it was made on.';

  @override
  String get pluginReposEdit => 'Edit URL';

  @override
  String get pluginReposEditDialogTitle => 'Edit repository URL';

  @override
  String get pluginReposSaveAction => 'Save';

  @override
  String get pluginReposDuplicateUrl =>
      'Another repository already uses this URL.';

  @override
  String get browseFilterLanguages => 'Filter by language';

  @override
  String get browseFilterLanguagesAll => 'Show all';

  @override
  String get availablePluginsInstalling => 'Installing…';

  @override
  String get availablePluginsInstallFailed =>
      'Install failed — the extension couldn\'t be downloaded.';

  @override
  String get availablePluginsInstallChecksum =>
      'Install failed — the downloaded file doesn\'t match the checksum this repo published. The repo\'s manifest is probably out of date.';

  @override
  String availablePluginsInstallBlocked(String reason) {
    return 'Install failed — $reason';
  }

  @override
  String get availablePluginsAlreadyInstalled => 'Installed';

  @override
  String get availablePluginsUpdate => 'Update';

  @override
  String get pluginSettingsTitle => 'Source settings';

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
  String get settingsAppearanceSubtitle => 'Theme, colours, language';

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
      'When OFF, 18+ sources are hidden from Sources and the Available list. Library novels stay visible.';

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
  String get settingsReaderSubtitle =>
      'Theme, text size, spacing, layout and more';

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
  String get readerSettingsTextWidth => 'Text width';

  @override
  String get readerTextWidthNarrow => 'Narrow';

  @override
  String get readerTextWidthNormal => 'Normal';

  @override
  String get readerTextWidthWide => 'Wide';

  @override
  String get readerTextWidthFull => 'Full';

  @override
  String get readerChaptersTitle => 'Chapters';

  @override
  String get readerPreviousChapter => 'Previous chapter';

  @override
  String get readerNextChapter => 'Next chapter';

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
  String get readerRefresh => 'Refresh';

  @override
  String get readerRefreshUnavailableOffline =>
      'Saved offline — remove the download to fetch it again';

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
  String get historyLoadFailed => 'Couldn\'t load your history.';

  @override
  String get historyRemove => 'Remove';

  @override
  String historyRemovedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries removed',
      one: '1 entry removed',
    );
    return '$_temp0';
  }

  @override
  String get historyRemoved => 'Removed from history';

  @override
  String get historyRemovedAll => 'Removed this novel from history';

  @override
  String get historyRemoveSheetTitle => 'Remove from history';

  @override
  String get historyRemoveThisChapter => 'Remove this entry';

  @override
  String get historyRemoveThisNovel => 'Remove all of this novel';

  @override
  String get historyRowActions => 'Remove options';

  @override
  String get commonUndo => 'Undo';

  @override
  String get historyGroupToday => 'Today';

  @override
  String get historyGroupYesterday => 'Yesterday';

  @override
  String get updatesEmptyTitle => 'No new chapters';

  @override
  String get updatesEmptySubtitle =>
      'Pull to refresh — we\'ll check your library for new chapters.';

  @override
  String get updatesRefreshing => 'Checking for updates…';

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
  String get downloadsSectionPaused => 'Paused';

  @override
  String get chapterDownloadPause => 'Pause download';

  @override
  String get chapterDownloadResume => 'Resume download';

  @override
  String get chapterDownloadPaused => 'Paused';

  @override
  String get downloadsBulkPauseTooltip => 'Pause all for this novel';

  @override
  String get downloadsBulkResumeTooltip => 'Resume all for this novel';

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
  String get downloadsRemoveEntry => 'Remove from list';

  @override
  String get downloadsBulkRemoveEntries => 'Remove these from the list';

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
      'This source is behind a Cloudflare check. Pass it once in your own browser, then copy its cf_clearance cookie into the field below — your browser’s User-Agent fills in by itself.';

  @override
  String get cloudflareSolve => 'Verify in browser';

  @override
  String get cloudflareOpenInBrowser => 'Open in browser';

  @override
  String get cloudflareStep1 =>
      '1. Open the site in your browser and wait until the \"Just a moment…\" check is done.';

  @override
  String get cloudflareStep2 =>
      '2. Copy the cf_clearance cookie: press F12, open Application → Cookies, pick the site, and copy the value next to cf_clearance.';

  @override
  String get cloudflareStep3 =>
      '3. Your browser’s User-Agent fills in by itself when you open the site with the button above. You can also leave it empty to use the app’s own (Settings → Advanced).';

  @override
  String get cloudflareClearanceLabel => 'cf_clearance cookie value';

  @override
  String get cloudflareUserAgentLabel => 'Your browser’s User-Agent (optional)';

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
  String get cloudflareMissingFields => 'Paste the cf_clearance cookie first.';

  @override
  String get cloudflareCouldNotOpen =>
      'Couldn\'t open a browser on this device.';

  @override
  String get cloudflareWebViewHint =>
      'Complete the check below — this closes automatically once you\'re through.';

  @override
  String get cloudflareApplying => 'Applying…';

  @override
  String get settingsBackup => 'Backup & restore';

  @override
  String get settingsBackupSubtitle => 'Export your library, automatic backups';

  @override
  String get backupManualSection => 'Back up and restore';

  @override
  String get backupExportAction => 'Export backup';

  @override
  String get backupExportSubtitle => 'Save a copy you can keep anywhere';

  @override
  String get backupExportTitle => 'Save backup';

  @override
  String get backupExportDone => 'Backup saved';

  @override
  String get backupExportFailed => 'Couldn\'t save the backup.';

  @override
  String get backupRestoreAction => 'Restore from file';

  @override
  String get backupRestoreSubtitle => 'Merge a backup into this device';

  @override
  String get backupRestoreTitle => 'Choose a backup';

  @override
  String get backupRestoreConfirmTitle => 'Restore this backup?';

  @override
  String get backupRestoreConfirmBody =>
      'Your current library is kept. Anything from the backup that is missing here is added, and chapters you have already read stay read.';

  @override
  String backupRestoreDone(int novels, int chapters) {
    return 'Restored $novels novels and $chapters chapters';
  }

  @override
  String get backupRestoreFailed => 'Couldn\'t read that backup file.';

  @override
  String get backupMissingPluginsTitle => 'Some sources aren\'t installed';

  @override
  String backupMissingPluginsBody(String plugins) {
    return 'Install these sources to read the novels that came with this backup:\n\n$plugins';
  }

  @override
  String get backupAutoSection => 'Automatic backups';

  @override
  String get backupFrequencyOff => 'Off';

  @override
  String get backupFrequencyDaily => 'Daily';

  @override
  String get backupFrequencyWeekly => 'Weekly';

  @override
  String get backupRunNow => 'Back up now';

  @override
  String get backupNeverRun => 'No automatic backup yet';

  @override
  String backupLastRun(String when) {
    return 'Last backup $when';
  }

  @override
  String get backupSavedLocal => 'Backup saved on this device';

  @override
  String backupStoredCopies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saved copies',
      one: '1 saved copy',
      zero: 'No saved copies',
    );
    return '$_temp0';
  }

  @override
  String get backupStoredCopiesSubtitle =>
      'Older copies are removed automatically';

  @override
  String get backupContentsSection => 'What\'s included';

  @override
  String get backupContentsBody =>
      'Your library, reading progress, bookmarks, categories, history, sources list and settings.\n\nDownloaded chapters and covers are not included - they can be downloaded again, and including them would make backups enormous. Sign-in cookies are never backed up.';

  @override
  String get backupUninstallWarning =>
      'Automatic backups are stored inside the app, so they are deleted if you uninstall it. Use Export backup to keep a copy somewhere safe.';

  @override
  String get commonOk => 'OK';

  @override
  String browseExtensionEnabled(String name) {
    return '$name enabled';
  }

  @override
  String get browseExtensionUninstall => 'Uninstall';

  @override
  String browseExtensionUninstallTitle(String name) {
    return 'Uninstall $name?';
  }

  @override
  String get browseExtensionUninstallBody =>
      'Novels you added from this source stay in your library, but you won\'t be able to read new chapters until you reinstall it.';

  @override
  String browseExtensionUninstalled(String name) {
    return '$name uninstalled';
  }

  @override
  String get browseDevInstall => 'Install test source (dev)';

  @override
  String get browseDevInstallDone => 'Test source installed';

  @override
  String get browseDevInstallFailed => 'Couldn\'t install the test source.';

  @override
  String get commonRetry => 'Retry';

  @override
  String get browseExtensionsEmpty => 'No extensions installed yet.';

  @override
  String get settingsLoadFailed => 'Couldn\'t load these settings.';

  @override
  String get categoriesLoadFailed => 'Couldn\'t load your categories.';

  @override
  String get migrateLoadSourcesFailed => 'Couldn\'t load your sources.';

  @override
  String get migrateLoadNovelsFailed =>
      'Couldn\'t load novels from this source.';

  @override
  String get pluginReposLoadFailed => 'Couldn\'t load your repositories.';

  @override
  String get availablePluginsLoadFailed =>
      'Couldn\'t load available extensions.';

  @override
  String get downloadsLocationCurrent => 'Storage folder';

  @override
  String get downloadsLocationNotSet => 'Choose a folder';

  @override
  String get downloadsLocationChanged => 'Storage folder updated';

  @override
  String get downloadsLocationFailed => 'Couldn\'t set that folder.';

  @override
  String get downloadsRescanAction => 'Find downloaded chapters';

  @override
  String get downloadsRescanSubtitle =>
      'Match files already in the folder to your library';

  @override
  String downloadsRescanDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Found $count downloaded chapters',
      one: 'Found 1 downloaded chapter',
      zero: 'No new chapters found',
    );
    return '$_temp0';
  }

  @override
  String get downloadsRescanFailed => 'Couldn\'t scan the folder.';

  @override
  String get browseLoadSourcesFailed => 'Couldn\'t load your sources.';

  @override
  String get browseSourcesEmptyTitle => 'No sources installed';

  @override
  String get browseSourcesEmptyBody =>
      'Install a source to discover and read novels.';

  @override
  String get browseSourcesEmptyCta => 'Browse extensions';

  @override
  String get browseInstalledSection => 'Installed';

  @override
  String get browseSearchExtensions => 'Search extensions';

  @override
  String get browseSearchExtensionsHint => 'Search installed extensions';

  @override
  String get browseManageExtension => 'Manage extension';

  @override
  String get browseExtensionDisable => 'Disable';

  @override
  String get browseExtensionEnable => 'Enable';

  @override
  String browseExtensionDisabled(String name) {
    return '$name disabled';
  }

  @override
  String get settingsDownloads => 'Downloads';

  @override
  String get settingsDownloadsSubtitle =>
      'Storage folder, find downloaded chapters';

  @override
  String get downloadsLocationSection => 'Storage folder';

  @override
  String get downloadsLocationNote =>
      'Chapters are saved as readable text files in this folder, so you can open them anywhere. They stay there if you uninstall the app — use \"Find downloaded chapters\" to reconnect them afterwards.';

  @override
  String get backupFolderNote =>
      'Backups are saved in your storage folder, alongside your chapters, so they survive uninstalling the app. On Android you need to choose that folder first.';

  @override
  String get pluginErrorBannerBody =>
      'This source isn\'t responding correctly — it may be broken or out of date.';

  @override
  String get pluginErrorDisable => 'Disable source';

  @override
  String get pluginErrorDisabled =>
      'Source disabled. Re-enable it from Browse → Extensions.';

  @override
  String get readerSettingsReadingSection => 'Reading';

  @override
  String get readerSettingsKeepScreenOn => 'Keep screen on';

  @override
  String get readerSettingsKeepScreenOnSubtitle =>
      'Stays on while you read; sleeps after 10 minutes untouched';

  @override
  String get readerSettingsImmersive => 'Full screen';

  @override
  String get readerSettingsImmersiveSubtitle =>
      'Hide the status and navigation bars too. Swipe from an edge to bring them back.';

  @override
  String get readerSettingsShowProgress => 'Show progress';

  @override
  String get readerSettingsShowProgressSubtitle =>
      'Percentage read, next to the chapter counter';

  @override
  String get errorDownloadedOnlyMode =>
      'Downloaded-only mode is on, so nothing was fetched. Turn it off in Settings to load this from the source.';

  @override
  String get settingsGeneralSection => 'General';

  @override
  String get settingsIncognitoMode => 'Incognito mode';

  @override
  String get settingsIncognitoModeSubtitle =>
      'Do not record history, read progress, or your place in a chapter';

  @override
  String get settingsDownloadedOnlyMode => 'Downloaded only';

  @override
  String get settingsDownloadedOnlySubtitle =>
      'Hide novels with nothing saved, and never fetch from a source';

  @override
  String get settingsParallelDownloads => 'Simultaneous sources';

  @override
  String get settingsParallelDownloadsSubtitle =>
      'How many different sources download at once.';

  @override
  String get settingsParallelChapters => 'Chapters at once';

  @override
  String get settingsParallelChaptersSubtitle =>
      'How many chapters download at once from the same source. Lower it if a source rate-limits you or asks for a Cloudflare check.';

  @override
  String get settingsDownloadAhead => 'Download ahead';

  @override
  String get settingsDownloadAheadSubtitle =>
      'Queue the next chapters while you read. Off keeps downloads manual.';

  @override
  String get settingsDownloadAheadOff => 'Off';

  @override
  String get moreUpcoming => 'Upcoming';

  @override
  String get moreUpcomingSubtitle =>
      'When your library expects its next chapters';

  @override
  String get upcomingTitle => 'Upcoming';

  @override
  String get upcomingEmptyTitle => 'Nothing scheduled yet';

  @override
  String get upcomingEmptyBody =>
      'Refresh your library and Waraq will work out how often each novel updates.';

  @override
  String get upcomingBucketOverdue => 'Expected already';

  @override
  String get upcomingBucketToday => 'Today';

  @override
  String get upcomingBucketTomorrow => 'Tomorrow';

  @override
  String get upcomingBucketThisWeek => 'This week';

  @override
  String get upcomingBucketLater => 'Later';

  @override
  String upcomingEveryNDays(Object days) {
    return 'About every $days days';
  }

  @override
  String get upcomingEveryDay => 'About every day';

  @override
  String get upcomingEstimateNote =>
      'Estimates come from each novel\'s own release history, so they get better as more chapters arrive.';

  @override
  String get aboutDebugInfo => 'Debug info';

  @override
  String get aboutDebugInfoSubtitle =>
      'Copy your versions and installed sources for a bug report';

  @override
  String get aboutDebugInfoCopied => 'Debug info copied';

  @override
  String get aboutPluginDisclaimer =>
      'Sources are plugins written by other people. Waraq doesn\'t make, review or host them, and isn\'t affiliated with the sites they read from. Only install sources you trust — you\'re responsible for what you install.';

  @override
  String get settingsKeepReadChapters => 'Delete read chapters';

  @override
  String get settingsKeepReadChaptersSubtitle =>
      'Free space by removing downloads you have finished. Bookmarked chapters are always kept.';

  @override
  String get settingsKeepReadChaptersOff => 'Never';

  @override
  String get settingsKeepReadChaptersImmediate => 'Once read';

  @override
  String settingsKeepReadChaptersKeep(Object count) {
    return 'Keep last $count';
  }

  @override
  String get readerImageHidden => 'Image hidden';

  @override
  String get readerImageShowThis => 'Show this image';

  @override
  String get readerImageLoading => 'Loading image…';

  @override
  String get readerImageFailed => 'Image unavailable';

  @override
  String get settingsDownloadImages => 'Include images in downloads';

  @override
  String get settingsDownloadImagesSubtitle =>
      'Saved beside the chapter; uses more storage on long novels';

  @override
  String get settingsReaderShowImages => 'Show images in chapters';

  @override
  String get settingsReaderShowImagesSubtitle =>
      'Novels sometimes include maps or illustrations';

  @override
  String get readerSettingsClockBattery => 'Clock and battery';

  @override
  String get readerSettingsClockBatterySubtitle =>
      'In full screen, show the time and battery level';

  @override
  String get readerSettingsHideHarakat => 'Hide harakat';

  @override
  String get readerSettingsHideHarakatSubtitle =>
      'Show Arabic text without diacritics';

  @override
  String get errorCloudflareBlocked =>
      'This source has temporarily blocked you — too many requests. Wait a while before trying again; there is no captcha to solve for this one.';

  @override
  String get errorUntrustedPlugin =>
      'This source\'s code has changed since you installed it, so it was not run. Reinstall it from Browse to approve the new version.';

  @override
  String get settingsRevokePluginTrust => 'Revoke source approvals';

  @override
  String get settingsRevokePluginTrustSubtitle =>
      'Every installed source must be reinstalled before it runs again';

  @override
  String get settingsRevokePluginTrustDone => 'Source approvals revoked';

  @override
  String get settingsSecuritySection => 'Security';

  @override
  String get moreStats => 'Statistics';

  @override
  String get moreStatsSubtitle => 'What you have read and how much is saved';

  @override
  String get statsTitle => 'Statistics';

  @override
  String get statsLibrarySection => 'Library';

  @override
  String get statsReadingSection => 'Reading';

  @override
  String get statsStorageSection => 'Storage';

  @override
  String get statsNovels => 'Novels';

  @override
  String get statsSources => 'Sources';

  @override
  String get statsChapters => 'Chapters';

  @override
  String get statsChaptersRead => 'Chapters read';

  @override
  String get statsCompleted => 'Finished novels';

  @override
  String get statsTimeRead => 'Time spent reading';

  @override
  String get statsDownloaded => 'Downloaded chapters';

  @override
  String get statsNoReadingTime => 'Not yet';

  @override
  String statsHoursMinutes(Object hours, Object minutes) {
    return '${hours}h ${minutes}m';
  }

  @override
  String statsMinutes(Object minutes) {
    return '${minutes}m';
  }

  @override
  String get libraryFilterDownloaded => 'Downloaded';

  @override
  String get libraryFilterStarted => 'Started';

  @override
  String get libraryFilterBookmarked => 'Bookmarked';

  @override
  String get libraryFilterTriHint => 'Tap to include, tap again to exclude';

  @override
  String get settingsSecurity => 'Security';

  @override
  String get settingsSecuritySubtitle =>
      'Lock the app and hide it from screenshots';

  @override
  String get settingsAppLock => 'App lock';

  @override
  String get settingsAppLockSubtitle =>
      'Require your fingerprint, face, or device PIN to open Waraq';

  @override
  String get settingsAppLockUnavailable =>
      'Set up a screen lock on your device first';

  @override
  String get settingsAppLockNever => 'Never';

  @override
  String get settingsAppLockImmediately => 'Immediately';

  @override
  String get settingsAppLockOneMinute => 'After 1 minute';

  @override
  String get settingsAppLockFiveMinutes => 'After 5 minutes';

  @override
  String get settingsSecureScreen => 'Hide from screenshots';

  @override
  String get settingsSecureScreenSubtitle =>
      'Blocks screenshots, screen recording, and the app switcher preview';

  @override
  String get appLockPrompt => 'Unlock Waraq';

  @override
  String get appLockLocked => 'Waraq is locked';

  @override
  String get appLockUnlockAction => 'Unlock';

  @override
  String get statsStorageUsed => 'Space used';

  @override
  String statsBytes(Object bytes) {
    return '$bytes B';
  }

  @override
  String statsKilobytes(Object size) {
    return '$size KB';
  }

  @override
  String statsMegabytes(Object size) {
    return '$size MB';
  }

  @override
  String statsGigabytes(Object size) {
    return '$size GB';
  }

  @override
  String get settingsHideInLibrary => 'Hide novels already in your library';

  @override
  String get settingsHideInLibrarySubtitle =>
      'Browse and search results only show what you have not added yet';

  @override
  String get globalSearchAllInLibrary =>
      'All results are already in your library';

  @override
  String downloadsReindexRemoved(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters were no longer on disk',
      one: '1 chapter was no longer on disk',
    );
    return '$_temp0';
  }

  @override
  String get downloadsReindexNothing => 'Everything already matches';

  @override
  String downloadsReindexDuplicates(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count duplicate files removed',
      one: '1 duplicate file removed',
    );
    return '$_temp0';
  }

  @override
  String get settingsAutoCheck => 'Check downloads folder';

  @override
  String get settingsAutoCheckSubtitle =>
      'Notice chapters you added or deleted outside the app';

  @override
  String get settingsAutoCheckNever => 'Only when I ask';

  @override
  String get settingsAutoCheckLaunch => 'Every launch';

  @override
  String get settingsAutoCheckHourly => 'Hourly';

  @override
  String get settingsAutoCheckDaily => 'Daily';

  @override
  String get settingsStorageSection => 'Cache and cookies';

  @override
  String get settingsClearCookies => 'Clear cookies';

  @override
  String get settingsClearCookiesSubtitle =>
      'Signs you out of every source. Try this when a source starts failing for no clear reason.';

  @override
  String get settingsClearWebView => 'Clear browser data';

  @override
  String get settingsClearWebViewSubtitle =>
      'The in-app browser keeps its own cookies and cache, separate from the above';

  @override
  String get settingsClearCache => 'Clear cache';

  @override
  String get settingsClearCacheSubtitle =>
      'Frees space by dropping cached images. Downloads, library, history and sign-ins are kept.';

  @override
  String get settingsCleared => 'Cleared';

  @override
  String get settingsClearFailed => 'Couldn\'t clear that.';

  @override
  String get moreSectionLibrary => 'Your reading';

  @override
  String get moreSectionApp => 'App';

  @override
  String get moreSettingsSubtitle => 'Appearance, reader, downloads, security';

  @override
  String get bannerDownloadedOnly => 'Downloaded only';

  @override
  String get bannerIncognito => 'Incognito';

  @override
  String get bannerReindexing => 'Checking downloads folder…';

  @override
  String downloadsReindexImported(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count novels restored from files',
      one: '1 novel restored from files',
    );
    return '$_temp0';
  }

  @override
  String get localSourceName => 'My files';

  @override
  String get settingsLocalScan => 'Import my own novels';

  @override
  String get settingsLocalScanSubtitle =>
      'Put a folder of .txt chapters in the local folder and it appears in your library';

  @override
  String settingsLocalScanDone(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imported $count novels',
      one: 'Imported 1 novel',
      zero: 'No novels found in the local folder',
    );
    return '$_temp0';
  }

  @override
  String get browseOnThisDevice => 'On this device';

  @override
  String get browseMyFiles => 'My files';

  @override
  String get browseMyFilesEmpty =>
      'Read your own chapters — no extension needed';

  @override
  String browseMyFilesCount(num chapters, num novels) {
    String _temp0 = intl.Intl.pluralLogic(
      novels,
      locale: localeName,
      other: '$novels novels',
      one: '1 novel',
    );
    String _temp1 = intl.Intl.pluralLogic(
      chapters,
      locale: localeName,
      other: '$chapters chapters',
      one: '1 chapter',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get localSourceTitle => 'My files';

  @override
  String get localSourceHowTo => 'How to add novels';

  @override
  String get localSourceHowToBody =>
      'In your storage folder, make a folder called local. Inside it, one folder per novel — its name becomes the title. Put the chapters in as .txt files; they read in name order, so number them.';

  @override
  String get localSourceOptional =>
      'Optional: a cover.jpg for the artwork, and a details.json for author, description and genres.';

  @override
  String get localSourceImport => 'Check for new files';

  @override
  String get localSourceEmptyTitle => 'No novels yet';

  @override
  String get extensionUpdatesSection => 'Update available';

  @override
  String get extensionUpdatesUpdateAll => 'Update all';

  @override
  String extensionUpdatesDone(int count) {
    return 'Updated $count extensions.';
  }

  @override
  String extensionUpdatesPartial(int done, int total) {
    return 'Updated $done of $total — some failed.';
  }

  @override
  String browseExtensionsNoMatch(String query) {
    return 'No extensions match “$query”.';
  }

  @override
  String get sourceNotResponding => 'Not responding';

  @override
  String get migrateLeadIn =>
      'Moving a novel to another source keeps its place in your library — chapters you’ve read, bookmarks and categories all come across. Pick the source you’re moving away from.';

  @override
  String get migrateSourcesInLibrary => 'Sources in your library';

  @override
  String get settingsNavStyle => 'Navigation style';

  @override
  String get navStyleAnchored => 'Anchored';

  @override
  String get navStyleAnchoredSubtitle =>
      'Full width, resting on the bottom edge';

  @override
  String get navStyleFloating => 'Floating';

  @override
  String get navStyleFloatingSubtitle => 'A pill hovering above the page';

  @override
  String get settingsNavLabels => 'Navigation labels';

  @override
  String get navLabelsAll => 'All tabs';

  @override
  String get navLabelsSelected => 'Selected tab only';

  @override
  String get navLabelsBeside => 'Beside the icon, active tab only';

  @override
  String get navLabelsNone => 'No labels';

  @override
  String get settingsNavTabs => 'Navigation tabs';

  @override
  String get settingsNavShowUpdates => 'Show Updates';

  @override
  String get settingsNavShowHistory => 'Show History';

  @override
  String get settingsNavTabsHint => 'Hidden tabs stay reachable from More.';

  @override
  String get browseManageRepos => 'Extension repositories';

  @override
  String get settingsExtensionRepos => 'Extension repositories';

  @override
  String get settingsExtensionReposSubtitle =>
      'Where extensions are installed from';

  @override
  String get onboardingWelcomeTitle => 'Welcome to Waraq';

  @override
  String get onboardingWelcomeBody =>
      'A reader for web novels, with sources you choose. Four short steps and you\'re reading.';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingBack => 'Back';

  @override
  String get onboardingFinish => 'Start reading';

  @override
  String onboardingStepOf(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get onboardingLanguageTitle => 'Choose your language';

  @override
  String get onboardingLanguageBody =>
      'This changes the app, not the novels you read. Arabic lays the whole interface out right-to-left.';

  @override
  String get onboardingThemeTitle => 'Pick a look';

  @override
  String get onboardingThemeBody =>
      'You can change this any time in Settings, along with separate colours for the reader itself.';

  @override
  String get onboardingStorageTitle => 'Choose where files go';

  @override
  String get onboardingStorageBodyAndroid =>
      'Downloaded chapters, backups and any novels you add yourself live in a folder you pick. Android asks you to grant access to it — Waraq cannot read or write anywhere else.';

  @override
  String get onboardingStorageBodyDesktop =>
      'Downloaded chapters, backups and novels you add yourself live here. You can move this later in Settings.';

  @override
  String get onboardingStorageChoose => 'Choose folder';

  @override
  String get onboardingStorageChange => 'Change folder';

  @override
  String get onboardingStorageChosen => 'Folder set';

  @override
  String get onboardingStorageSkip => 'Set this up later';

  @override
  String get onboardingStorageSkipNote =>
      'Downloads, backups and your own files stay unavailable until you choose a folder.';

  @override
  String get onboardingStorageFailed =>
      'Couldn\'t open the folder picker on this device.';

  @override
  String get onboardingSourcesTitle => 'Add a source';

  @override
  String get onboardingSourcesBody =>
      'Waraq ships with no sources. Extensions come from repositories — a link to a list someone maintains. Add one now, or restore a backup that already has yours.';

  @override
  String get onboardingSourcesAddRepo => 'Add a repository';

  @override
  String get onboardingSourcesRestore => 'Restore a backup';

  @override
  String get onboardingSourcesLater =>
      'You can do either of these later from Browse or Settings.';

  @override
  String get settingsRunSetupAgain => 'Run first-time setup again';

  @override
  String get settingsRunSetupAgainSubtitle =>
      'Language, theme, folder and sources';

  @override
  String get onboardingAppUpdatesTitle => 'Updates from inside Waraq';

  @override
  String get onboardingAppUpdatesBody =>
      'To install its own new versions, Waraq needs Android\'s permission to install apps. Allow it once here.';

  @override
  String get onboardingAppUpdatesWhatFor => 'How updates work';

  @override
  String get onboardingAppUpdatesDownload =>
      'New versions download inside Waraq, from its GitHub releases';

  @override
  String get onboardingAppUpdatesSigned =>
      'Only versions signed by Waraq\'s developer are installed';

  @override
  String get onboardingAppUpdatesAllow => 'Allow installs';

  @override
  String get onboardingAppUpdatesGranted => 'Waraq can install its updates';

  @override
  String get onboardingAppUpdatesDenied =>
      'Not allowed yet. Waraq will ask again when an update is ready.';

  @override
  String get onboardingAppUpdatesUnavailable =>
      'This copy of Waraq can\'t install its own updates; it will open the download page instead.';

  @override
  String get onboardingNotificationsTitle => 'Stay notified';

  @override
  String get onboardingNotificationsBody =>
      'Waraq can tell you when new chapters arrive for novels in your library, and when downloads finish. Nothing else.';

  @override
  String get onboardingNotificationsAllow => 'Allow notifications';

  @override
  String get onboardingNotificationsGranted => 'Notifications allowed';

  @override
  String get onboardingNotificationsDenied =>
      'Not allowed — you can turn these on later in Android settings.';

  @override
  String get onboardingNotificationsWhatFor => 'What you\'ll get';

  @override
  String get onboardingNotificationsNewChapters =>
      'New chapters in your library';

  @override
  String get onboardingNotificationsProgress => 'Update and download progress';

  @override
  String get onboardingNotificationsSkip => 'No thanks';

  @override
  String get settingsNotifications => 'Updates & notifications';

  @override
  String get settingsNotificationsSubtitle =>
      'Library updates, new chapters, background checks';

  @override
  String get settingsNotificationsBlocked =>
      'Notifications are turned off for Waraq in Android settings.';

  @override
  String get settingsNotifyNewChapters => 'New chapters';

  @override
  String get settingsNotifyNewChaptersSubtitle =>
      'When a library novel gains chapters';

  @override
  String get settingsNotifyDownloads => 'Downloads';

  @override
  String get settingsNotifyDownloadsSubtitle => 'When downloads finish or fail';

  @override
  String get settingsAutoUpdate => 'Check library automatically';

  @override
  String get settingsAutoUpdateSubtitle =>
      'How often Waraq looks for new chapters';

  @override
  String get autoUpdateNever => 'Never';

  @override
  String get autoUpdateEvery12h => 'Every 12 hours';

  @override
  String get autoUpdateDaily => 'Daily';

  @override
  String get autoUpdateEvery2Days => 'Every 2 days';

  @override
  String get autoUpdateWeekly => 'Weekly';

  @override
  String get settingsAutoUpdateRestrictions => 'Only when';

  @override
  String get settingsAutoUpdateWifi => 'On Wi-Fi';

  @override
  String get settingsAutoUpdateWifiSubtitle => 'Never check over mobile data';

  @override
  String get settingsAutoUpdateCharging => 'Charging';

  @override
  String get settingsAutoUpdateChargingSubtitle =>
      'Wait until the device is plugged in';

  @override
  String get settingsAutoUpdateNote =>
      'Android decides exactly when a background check runs, so it may be later than the interval you pick.';

  @override
  String get settingsCleanupDatabase => 'Clean up database';

  @override
  String get settingsCleanupDatabaseSubtitle =>
      'Remove novels you only browsed';

  @override
  String get settingsCleanupNothing => 'Nothing to clean up.';

  @override
  String settingsCleanupConfirm(int novels, int chapters) {
    return 'Remove $novels novels and $chapters saved chapters? Anything you\'ve read, downloaded or have history for is kept.';
  }

  @override
  String settingsCleanupDone(int novels) {
    return 'Removed $novels novels.';
  }

  @override
  String get notificationChannelNewChapters => 'New chapters';

  @override
  String get notificationChannelNewChaptersDescription =>
      'Chapters found for novels in your library.';

  @override
  String get notificationChannelProgress => 'Checking for updates';

  @override
  String get notificationChannelProgressDescription =>
      'The progress bar shown while your library is checked.';

  @override
  String get notificationChannelDownloads => 'Downloads';

  @override
  String get notificationChannelDownloadsDescription =>
      'Download completion and failures.';

  @override
  String get notificationNewChaptersTitle => 'New chapters';

  @override
  String notificationMoreChapters(int count) {
    return '+ $count more';
  }

  @override
  String notificationChapterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters',
      one: '1 chapter',
    );
    return '$_temp0';
  }

  @override
  String notificationNovelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count novels',
      one: '1 novel',
    );
    return '$_temp0';
  }

  @override
  String notificationNewChaptersSummary(String chapters, String novels) {
    return '$chapters in $novels';
  }

  @override
  String get notificationSweepFailedTitle => 'Some sources didn\'t respond';

  @override
  String notificationSweepFailedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count novels could not be checked',
      one: '1 novel could not be checked',
    );
    return '$_temp0';
  }

  @override
  String get notificationDownloading => 'Downloading';

  @override
  String get notificationDownloadsFinished => 'Downloads finished';

  @override
  String get notificationDownloadsFinishedWithErrors =>
      'Downloads finished with errors';

  @override
  String notificationDownloadsDoneBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters downloaded',
      one: '1 chapter downloaded',
    );
    return '$_temp0';
  }

  @override
  String notificationDownloadsPartialBody(int completed, int failed) {
    return '$completed downloaded, $failed failed';
  }

  @override
  String libraryUpdateProgressTitle(int done, int total) {
    return 'Checking for updates ($done/$total)';
  }

  @override
  String libraryUpdateProgress(int done, int total) {
    return 'Checking $done of $total';
  }

  @override
  String get libraryUpdateStarting => 'Getting ready…';

  @override
  String get libraryUpdateStarted => 'Checking your library for new chapters';

  @override
  String get libraryUpdateCategoryStarted =>
      'Checking this category for new chapters';

  @override
  String get libraryUpdateAlreadyRunning => 'An update is already running';

  @override
  String get libraryUpdateDownloadedOnly =>
      'Downloaded-only mode is on, so the library can\'t be checked.';

  @override
  String get libraryUpdateStartFailed => 'Couldn\'t start the update.';

  @override
  String get libraryUpdateCancel => 'Stop checking';

  @override
  String get libraryUpdateCancelling => 'Stopping…';

  @override
  String get updatesViewErrors => 'View';

  @override
  String get updateErrorsTitle => 'Update errors';

  @override
  String get updateErrorsCheckAgain => 'Check again';

  @override
  String get updateErrorsEmptyTitle => 'No errors';

  @override
  String get updateErrorsEmptyBody =>
      'The last update checked every novel it tried.';

  @override
  String get updateErrorsLoadFailed => 'Couldn\'t load the errors.';

  @override
  String get updateErrorKindConnection => 'No internet connection';

  @override
  String get updateErrorKindCloudflareChallenge => 'Security check needed';

  @override
  String get updateErrorKindCloudflareBlocked => 'Blocked by the site';

  @override
  String get updateErrorKindSourceMissing => 'Source not installed';

  @override
  String get updateErrorKindSourceDisabled => 'Source disabled';

  @override
  String get updateErrorKindSourceUntrusted => 'Source needs reinstalling';

  @override
  String get updateErrorKindTimeout => 'Timed out';

  @override
  String get updateErrorKindSource => 'Source error';

  @override
  String get updateErrorKindOther => 'Other errors';

  @override
  String get settingsLibraryUpdate => 'Library update';

  @override
  String get settingsSmartUpdateNote =>
      'These apply to every update, whether you start it or it runs on schedule.';

  @override
  String get settingsSmartSkipUnread => 'Skip novels with unread chapters';

  @override
  String get settingsSmartSkipNotStarted => 'Skip novels you haven\'t started';

  @override
  String get settingsSmartSkipCompleted => 'Skip completed novels';

  @override
  String get settingsSmartSkipNotDue => 'Predict the next release';

  @override
  String get settingsSmartSkipNotDueSubtitle =>
      'Skip novels not expected to have a new chapter yet';

  @override
  String get categoryScopeAll => 'All categories';

  @override
  String categoryScopeSummary(int included, int excluded) {
    return 'Included: $included · Excluded: $excluded';
  }

  @override
  String get categoryScopeUpdateTitle => 'Categories to update';

  @override
  String get categoryScopeDownloadTitle => 'Categories to download';

  @override
  String get categoryScopeHint =>
      'Tap to include, again to exclude. A novel in an excluded category is left out even if it is also in an included one. Include nothing to cover every category.';

  @override
  String get categoryUncategorized => 'Uncategorized';

  @override
  String get settingsDownloadNewChapters => 'Download new chapters';

  @override
  String get settingsDownloadNewChaptersSubtitle =>
      'Chapters a library update finds are downloaded too';

  @override
  String get settingsNotificationsSection => 'Notifications';

  @override
  String get updateErrorHintCloudflareChallenge =>
      'Open the novel and pass the check in the app\'s browser, then check again.';

  @override
  String get updateErrorHintSourceMissing =>
      'Install it again from Browse › Extensions.';

  @override
  String get updateErrorHintSourceDisabled =>
      'Turn it back on in Browse › Extensions.';

  @override
  String get updateErrorHintSourceUntrusted =>
      'Reinstall it from Browse › Extensions.';

  @override
  String get updatesCheckNow => 'Check for updates';

  @override
  String get updatesActionFailed => 'Couldn\'t do that — try again.';

  @override
  String get triStateIncluded => 'Included';

  @override
  String get triStateExcluded => 'Excluded';

  @override
  String get triStateIgnored => 'Not set';

  @override
  String get libraryUpdateCrashed => 'The update stopped because of an error.';

  @override
  String libraryUpdateAllSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Nothing to check: smart update skipped $count novels',
      one: 'Nothing to check: smart update skipped 1 novel',
    );
    return '$_temp0';
  }

  @override
  String get updatesDismissErrors => 'Dismiss';

  @override
  String get migrateSameSource =>
      'Same source: find these novels again at their new address';

  @override
  String get globalSearchHasResults => 'Has results';

  @override
  String get globalSearchAllLanguages => 'All languages';

  @override
  String globalSearchNothingFound(String query) {
    return 'No source found “$query”';
  }

  @override
  String globalSearchOpenSource(String source) {
    return 'Search in $source';
  }

  @override
  String get pluginReposRemoved => 'Repository removed';

  @override
  String get pluginReposRemoveFailed => 'Couldn’t remove the repository';

  @override
  String get pluginReposRestoreFailed => 'Couldn’t put the repository back';

  @override
  String get settingsRevokePluginTrustUndoFailed =>
      'Couldn’t restore the source approvals';

  @override
  String get commonDone => 'Done';

  @override
  String get historyCleared => 'History cleared';

  @override
  String get historyClearFailed => 'Couldn’t clear your history';

  @override
  String get historyRestoreFailed => 'Couldn’t bring your history back';

  @override
  String get settingsRevokePluginTrustFailed =>
      'Couldn’t revoke the source approvals';

  @override
  String get errorSourceUnreachable =>
      'Couldn’t reach this source. Check your connection, or try again later.';

  @override
  String get migrateFailedLoadTarget =>
      'Couldn’t open this novel on the new source.';

  @override
  String get migrateFailedApply =>
      'Couldn’t move this novel. Nothing was changed.';

  @override
  String get timeShortNow => 'now';

  @override
  String timeShortMinutes(int n) {
    return '${n}m';
  }

  @override
  String timeShortHours(int n) {
    return '${n}h';
  }

  @override
  String timeShortDays(int n) {
    return '${n}d';
  }

  @override
  String timeAgo(String time) {
    return '$time ago';
  }

  @override
  String readerChapterCounter(int current, int total) {
    return '$current / $total';
  }

  @override
  String readerCounterWithProgress(String counter, int percent) {
    return '$counter · $percent%';
  }

  @override
  String libraryRemovedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Removed $count novels from your library',
      one: 'Removed 1 novel from your library',
    );
    return '$_temp0';
  }

  @override
  String get libraryRemoveFailed => 'Couldn’t remove those novels';

  @override
  String get libraryRestoreFailed => 'Couldn’t put those novels back';

  @override
  String get cloudflareUserAgentHint => 'Mozilla/5.0 (… your browser …)';

  @override
  String get cloudflareErrorBody =>
      'This source asks for a quick check in a browser first. Do it once, and the app can open it.';

  @override
  String get aboutCopyrightHolder => '© 2026 Kiritex';

  @override
  String get localSourceNovelsSection => 'Your novels';

  @override
  String get readerSettingsThemeSection => 'Theme';

  @override
  String get onboardingStorageNone => 'No folder chosen yet';

  @override
  String get historyEmptyAction => 'Go to Library';

  @override
  String get pluginReposTurnOff => 'Turn off';

  @override
  String get pluginReposTurnOn => 'Turn on';

  @override
  String get pluginReposOff => 'Off · its extensions are hidden';

  @override
  String get pluginReposToggleFailed => 'Couldn’t change the repository';

  @override
  String get onboardingStorageNextHint =>
      'Choose a folder, or set it up later, to go on.';

  @override
  String get chapterReadMark => 'Read';

  @override
  String get readerMoreActions => 'More actions';

  @override
  String selectionCount(int count) {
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
  String get selectionExit => 'Exit selection';

  @override
  String get selectionSelectAll => 'Select all';

  @override
  String get selectionSelectNone => 'Select none';

  @override
  String get selectionInvert => 'Invert selection';

  @override
  String get selectionMore => 'More';

  @override
  String get historyRemoveEntries => 'Remove entries';

  @override
  String get historyRemoveNovels => 'Remove novels’ history';

  @override
  String get downloadsSectionActive => 'In progress';

  @override
  String downloadsProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$totalString chapters',
      one: '$totalString chapter',
    );
    return '$doneString of $_temp0';
  }

  @override
  String downloadsWaitingProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Waiting · $doneString of $totalString';
  }

  @override
  String downloadsPausedProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Paused · $doneString of $totalString';
  }

  @override
  String get downloadsActionFailed => 'Couldn’t change the download';

  @override
  String get downloadsNovelCancelled => 'Downloads cancelled';

  @override
  String get historyRemoveFailed => 'Couldn’t remove it from your history';

  @override
  String get pluginErrorDisableFailed => 'Couldn’t disable the source';

  @override
  String get duplicateNovelTitle => 'Already in your library';

  @override
  String duplicateNovelBody(String title, String source) {
    return '“$title” from $source is in your library. Bring its reading progress here?';
  }

  @override
  String get duplicateNovelMove => 'Move progress here';

  @override
  String get duplicateNovelCopy => 'Copy progress, keep both';

  @override
  String get duplicateNovelAddAnyway => 'Add anyway';

  @override
  String duplicateNovelMoved(String source) {
    return 'Progress moved from $source';
  }

  @override
  String duplicateNovelCopied(String source) {
    return 'Progress copied from $source';
  }

  @override
  String updatesPackCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString new chapters',
      one: '1 new chapter',
    );
    return '$_temp0';
  }

  @override
  String get updatesPackDownload => 'Download these chapters';

  @override
  String get themeModeSystemShort => 'System';

  @override
  String get colorThemeIndigo => 'Indigo';

  @override
  String get colorThemeMidnight => 'Midnight';

  @override
  String get colorThemeTeal => 'Teal';

  @override
  String get colorThemeRose => 'Rose';

  @override
  String get colorThemeAmber => 'Amber';

  @override
  String get colorThemeMono => 'Mono';

  @override
  String get themePureBlack => 'Pure black';

  @override
  String get themePureBlackSubtitle =>
      'Black pages in dark mode, for OLED screens';

  @override
  String get webViewBlockedPopup => 'Blocked a pop-up from this site';

  @override
  String get webViewBlockedDownload => 'Blocked a download from this site';

  @override
  String get cloudflareUserAgentFromBrowser => 'Filled in from your browser';

  @override
  String get cloudflareSolveInBrowser => 'Solve in your browser';

  @override
  String get cloudflareWebViewBlocked =>
      'This site blocks the in-app browser — pass the check in your own browser instead.';

  @override
  String get cloudflareUserAgentEmptyHelper =>
      'Left empty, the app’s own User-Agent is used (Settings → Advanced). The cookie works only if it matches the browser that got it.';

  @override
  String get cloudflareWebViewNoCheck =>
      'This site opens here without any check, yet it still refuses the app’s own requests — so there is nothing to pass. The app can’t read this source on this device yet.';

  @override
  String get cloudflareBadCookie =>
      'That doesn’t look like a cookie value — copy just the value next to cf_clearance.';

  @override
  String get cloudflareWebViewRefused =>
      'This site lets the browser in but still refuses the app’s own requests, even with a fresh pass.';

  @override
  String get webViewSaveFailed => 'Couldn’t save your sign-in. Try Done again.';

  @override
  String get settingsClearedAtNextStart =>
      'Cleared — the last of it goes the next time you open Waraq.';

  @override
  String get cloudflareCheckLoading => 'Still checking: page still loading';

  @override
  String get cloudflareCheckChallenge =>
      'Still checking: the Cloudflare check is showing';

  @override
  String get cloudflareCheckSite => 'Still checking: the site is showing';

  @override
  String get cloudflareCheckPass => 'pass found';

  @override
  String get cloudflareCheckNoPass => 'no pass yet';

  @override
  String get cloudflareCheckError =>
      'Still checking: couldn’t read the page or its cookies';

  @override
  String settingsInUse(String size) {
    return '$size in use';
  }

  @override
  String get aboutLicenseName => 'Waraq Source-Available License';

  @override
  String get aboutOpenSourceLicenses => 'Open-source licenses';

  @override
  String get aboutOpenSourceLicensesSubtitle =>
      'The libraries and code Waraq uses';

  @override
  String get webViewStartFailed => 'Couldn\'t start the in-app browser.';

  @override
  String get libraryMoveToCategoryFailed =>
      'Couldn\'t move them to that category';

  @override
  String get commonDecrease => 'Less';

  @override
  String get commonIncrease => 'More';

  @override
  String get appUpdateTitle => 'App updates';

  @override
  String get appUpdateCheckNow => 'Check for updates';

  @override
  String get appUpdateChecking => 'Checking…';

  @override
  String get appUpdateUpToDate => 'Waraq is up to date';

  @override
  String appUpdateAvailable(String version) {
    return 'Waraq $version is available';
  }

  @override
  String get appUpdateUpdate => 'Update';

  @override
  String get appUpdateLater => 'Later';

  @override
  String get appUpdateSkip => 'Skip this version';

  @override
  String get appUpdateWhatsNew => 'What’s new';

  @override
  String appUpdateDownloading(int percent) {
    return 'Downloading… $percent%';
  }

  @override
  String get appUpdateAutoCheck => 'Check for updates automatically';

  @override
  String get appUpdateAutoCheckSubtitle => 'Once a day, from GitHub';

  @override
  String get appUpdateReleases => 'All releases';

  @override
  String get appUpdateProblemOffline =>
      'Couldn’t reach GitHub. Check your connection.';

  @override
  String get appUpdateProblemUnverified =>
      'The download didn’t match its signature, so it wasn’t installed.';

  @override
  String get appUpdateProblemCantVerify =>
      'A newer version exists but couldn’t be verified, so it isn’t offered.';

  @override
  String get appUpdateProblemNotInstalled =>
      'The last update didn’t install. Try again, or get it from the releases page.';

  @override
  String get appUpdateProblemOther =>
      'The update didn’t work. Try again later.';

  @override
  String get appUpdateProblemOff => 'Updates aren’t set up in this build.';

  @override
  String get appUpdateNeedsPermission =>
      'Allow Waraq to install apps, then tap Update again.';

  @override
  String get appUpdateOpenSettings => 'Open settings';

  @override
  String get appUpdateChannel => 'App updates';

  @override
  String get appUpdateReadyTitle => 'Waraq update ready';

  @override
  String get appUpdateReadyText => 'Tap to install';

  @override
  String get appUpdateUpdatedTitle => 'Waraq was updated';

  @override
  String get appUpdateView => 'View';
}
