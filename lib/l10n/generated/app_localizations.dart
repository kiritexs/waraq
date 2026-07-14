import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// Brand name shown in the app bar
  ///
  /// In en, this message translates to:
  /// **'Novel'**
  String get appName;

  /// Bottom navigation tab — saved novels (landing screen)
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get tabLibrary;

  /// Bottom navigation tab — new chapters detected
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get tabUpdates;

  /// Bottom navigation tab — recently read
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get tabHistory;

  /// Bottom navigation tab — install plugins, discover sources
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get tabBrowse;

  /// Bottom navigation tab — settings, downloads, about
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get tabMore;

  /// Browse sub-tab — installed plugins (your sources)
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get browseTabSources;

  /// Browse sub-tab — installable plugins from added repos
  ///
  /// In en, this message translates to:
  /// **'Extensions'**
  String get browseTabExtensions;

  /// Browse sub-tab — move library novels between sources
  ///
  /// In en, this message translates to:
  /// **'Migrate'**
  String get browseTabMigrate;

  /// Source Detail inner tab — popular novels from this source
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get sourceDetailPopular;

  /// Source Detail inner tab — most recently updated novels
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get sourceDetailLatest;

  /// Confirmation shown after long-pressing a novel's title to copy it
  ///
  /// In en, this message translates to:
  /// **'Title copied to clipboard'**
  String get novelTitleCopied;

  /// Migrate tab empty state — no source owns any library novels
  ///
  /// In en, this message translates to:
  /// **'No sources have library novels yet.'**
  String get migrateEmpty;

  /// Migrate tab subtitle prompting the user to pick a source
  ///
  /// In en, this message translates to:
  /// **'Choose a source to move novels away from.'**
  String get migrateSelectSource;

  /// Count badge on a Migrate source row
  ///
  /// In en, this message translates to:
  /// **'{count} in library'**
  String migrateSourceCount(int count);

  /// Shown when a migrate source has no library novels
  ///
  /// In en, this message translates to:
  /// **'No library novels from this source.'**
  String get migrateNoLibraryHere;

  /// How many novels are selected for migration
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String migrateSelectedCount(int count);

  /// Select-all action on the migrate source screen
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get migrateSelectAll;

  /// Deselect-all action on the migrate source screen
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get migrateClearSelection;

  /// Button opening the target-source picker
  ///
  /// In en, this message translates to:
  /// **'Migrate to…'**
  String get migrateToButton;

  /// Title of the target-source picker sheet
  ///
  /// In en, this message translates to:
  /// **'Migrate to which source?'**
  String get migratePickTargetTitle;

  /// Shown in the target picker when no other source is installed
  ///
  /// In en, this message translates to:
  /// **'Install another source to migrate to.'**
  String get migrateNoTargets;

  /// Progress while searching the target source for each title
  ///
  /// In en, this message translates to:
  /// **'Finding matches… {current}/{total}'**
  String migrateMatchingProgress(int current, int total);

  /// Shown for a novel with no candidate on the target source
  ///
  /// In en, this message translates to:
  /// **'No match'**
  String get migrateNoMatch;

  /// Title of the per-novel match picker sheet
  ///
  /// In en, this message translates to:
  /// **'Choose a match'**
  String get migratePickMatchTitle;

  /// Start-migration button with the count of novels that will move
  ///
  /// In en, this message translates to:
  /// **'Migrate {count}'**
  String migrateStartButton(int count);

  /// Progress while migrations run
  ///
  /// In en, this message translates to:
  /// **'Migrating… {current}/{total}'**
  String migrateRunningProgress(int current, int total);

  /// Heading on the migration summary screen
  ///
  /// In en, this message translates to:
  /// **'Migration complete'**
  String get migrateSummaryHeading;

  /// Summary line — successfully migrated count
  ///
  /// In en, this message translates to:
  /// **'{count} migrated'**
  String migrateSummaryMigrated(int count);

  /// Summary line — skipped count
  ///
  /// In en, this message translates to:
  /// **'{count} skipped'**
  String migrateSummarySkipped(int count);

  /// Summary line — failed count
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String migrateSummaryFailed(int count);

  /// Dismiss button on the migration summary screen
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get migrateDone;

  /// Hint text in the global search field
  ///
  /// In en, this message translates to:
  /// **'Search all sources…'**
  String get globalSearchHint;

  /// Empty-state prompt on global search before a query is entered
  ///
  /// In en, this message translates to:
  /// **'Search across every installed source.'**
  String get globalSearchPrompt;

  /// Shown on global search when there are no enabled sources
  ///
  /// In en, this message translates to:
  /// **'No sources installed. Add one from Extensions.'**
  String get globalSearchNoSources;

  /// Per-source error line on the global search screen
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load'**
  String get globalSearchSourceError;

  /// Per-source empty line on the global search screen
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get globalSearchSourceEmpty;

  /// Generic Clear action (e.g. clear a search field)
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// Hint shown on the first back-press on the Library tab; a second press within 2s exits the app
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get pressBackAgainToExit;

  /// AppBar action label (and tooltip) on Source Detail — opens the in-place search input
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get sourceDetailSearch;

  /// Tooltip for the globe AppBar action on Source Detail that opens the site in a WebView to sign in
  ///
  /// In en, this message translates to:
  /// **'Open in WebView'**
  String get sourceWebViewOpen;

  /// Snackbar after the WebView sign-in captures the site's cookies
  ///
  /// In en, this message translates to:
  /// **'Signed in — session saved'**
  String get sourceWebViewSignedIn;

  /// Error snackbar when the source's baseUrl can't be resolved for the WebView
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open this source\'s site'**
  String get sourceWebViewUnavailable;

  /// Button in the sign-in WebView that captures cookies and closes
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get webViewDone;

  /// Hint banner at the top of the sign-in WebView
  ///
  /// In en, this message translates to:
  /// **'Sign in to the site, then tap Done. Your login is saved for this source.'**
  String get webViewSignInHint;

  /// Source Detail inner tab — applies per-source filters to Popular/Latest results
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get sourceDetailFilter;

  /// Empty state shown on the Filter tab for plugins that don't declare any filter schema
  ///
  /// In en, this message translates to:
  /// **'This source has no filters.'**
  String get sourceDetailFilterEmpty;

  /// Secondary hint on the Filter tab when the source has no filters
  ///
  /// In en, this message translates to:
  /// **'Browse the Popular or Latest tab instead.'**
  String get sourceDetailFilterPhaseHint;

  /// Button on the Filter tab that opens the filter sheet
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get sourceDetailFilterButton;

  /// Button in the filter sheet that applies the selected filters
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get sourceDetailFilterApply;

  /// Placeholder text inside the search input on the Search tab
  ///
  /// In en, this message translates to:
  /// **'Search this source…'**
  String get sourceDetailSearchHint;

  /// Empty-state shown on the Search tab before the user has typed a query
  ///
  /// In en, this message translates to:
  /// **'Type to search this source.'**
  String get sourceDetailSearchEmpty;

  /// Shown when a Popular/Latest/Search call returns an empty list
  ///
  /// In en, this message translates to:
  /// **'No novels found.'**
  String get sourceDetailEmptyResults;

  /// Headline of the inline full-screen error when no cached data is available
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load novels.'**
  String get sourceDetailLoadFailed;

  /// Retry button on error states and snackbars
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get sourceDetailRetry;

  /// Snackbar shown when a refresh fails but cached data is still on screen (cache-aware degradation)
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh — showing previous results.'**
  String get sourceDetailRefreshFailed;

  /// Snackbar shown when paginated loadMore() fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load more.'**
  String get sourceDetailLoadMoreFailed;

  /// Snackbar shown when a first-load fetch hasn't completed after 10 seconds
  ///
  /// In en, this message translates to:
  /// **'This source is slow — still waiting…'**
  String get sourceDetailSlowSource;

  /// Banner title shown when a plugin throws or returns an unexpected shape
  ///
  /// In en, this message translates to:
  /// **'This source returned bad data'**
  String get sourceDetailPluginErrorTitle;

  /// Banner body shown alongside sourceDetailPluginErrorTitle
  ///
  /// In en, this message translates to:
  /// **'The plugin failed or returned an unexpected shape. You can disable it for now.'**
  String get sourceDetailPluginErrorMessage;

  /// Banner action that disables a misbehaving plugin
  ///
  /// In en, this message translates to:
  /// **'Disable plugin'**
  String get sourceDetailDisablePlugin;

  /// Generic dismiss action on banners
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get sourceDetailDismiss;

  /// Toggle label / button on Novel Details when the novel is NOT in the library
  ///
  /// In en, this message translates to:
  /// **'Add to library'**
  String get novelDetailsAddToLibrary;

  /// Toggle label / button on Novel Details when the novel IS in the library
  ///
  /// In en, this message translates to:
  /// **'In library'**
  String get novelDetailsInLibrary;

  /// Section header on Novel Details for the synopsis paragraph
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get novelDetailsDescription;

  /// Section header on Novel Details introducing the chapter list
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get novelDetailsChapters;

  /// Novel Details FAB label when the user has started reading — resumes the in-progress / next-unread chapter
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get novelDetailsContinue;

  /// Novel Details FAB label when nothing has been read yet — opens the first chapter
  ///
  /// In en, this message translates to:
  /// **'Start reading'**
  String get novelDetailsStartReading;

  /// Title of the chapter Filter/Sort/Display sheet
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get chapterOptionsTitle;

  /// Tooltip on the chapter-list options button that opens the Filter/Sort/Display sheet
  ///
  /// In en, this message translates to:
  /// **'Filter, sort & display'**
  String get chapterOptionsTooltip;

  /// Tab label — filter chapters
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get chapterOptionsFilter;

  /// Tab label — sort chapters
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get chapterOptionsSort;

  /// Tab label — chapter display mode
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get chapterOptionsDisplay;

  /// Tri-state chapter filter — unread chapters
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get chapterFilterUnread;

  /// Tri-state chapter filter — downloaded chapters
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get chapterFilterDownloaded;

  /// Tri-state chapter filter — bookmarked chapters
  ///
  /// In en, this message translates to:
  /// **'Bookmarked'**
  String get chapterFilterBookmarked;

  /// Sort chapters by the order the source lists them
  ///
  /// In en, this message translates to:
  /// **'By source'**
  String get chapterSortBySource;

  /// Sort chapters by chapter number
  ///
  /// In en, this message translates to:
  /// **'By chapter number'**
  String get chapterSortByNumber;

  /// Display chapters using the title scraped from the source
  ///
  /// In en, this message translates to:
  /// **'Source title'**
  String get chapterDisplaySourceTitle;

  /// Display chapters as 'Chapter N'
  ///
  /// In en, this message translates to:
  /// **'Chapter number'**
  String get chapterDisplayChapterNumber;

  /// Chapter row label in 'Chapter number' display mode
  ///
  /// In en, this message translates to:
  /// **'Chapter {number}'**
  String chapterNumberLabel(String number);

  /// Tooltip on the chapter-list search toggle button
  ///
  /// In en, this message translates to:
  /// **'Search chapters'**
  String get chapterSearchTooltip;

  /// Placeholder in the chapter search field
  ///
  /// In en, this message translates to:
  /// **'Search by name or number'**
  String get chapterSearchHint;

  /// Shown when the chapter search / filter hides every chapter
  ///
  /// In en, this message translates to:
  /// **'No chapters match your search'**
  String get chapterSearchNoResults;

  /// Expand-truncated-description affordance
  ///
  /// In en, this message translates to:
  /// **'Read more'**
  String get novelDetailsExpand;

  /// Collapse-expanded-description affordance
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get novelDetailsCollapse;

  /// Headline of the inline ErrorState on Novel Details when no cached data exists
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this novel.'**
  String get novelDetailsLoadFailed;

  /// Snackbar shown when a refresh fails but cached novel data is on screen
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh — showing previous data.'**
  String get novelDetailsRefreshFailed;

  /// Empty state in the chapter list section when the plugin returns zero chapters
  ///
  /// In en, this message translates to:
  /// **'No chapters yet.'**
  String get novelDetailsNoChapters;

  /// Placeholder SnackBar shown when tapping a chapter row (Phase 4.3); replaced when the Reader lands in Phase 3
  ///
  /// In en, this message translates to:
  /// **'Reader coming in Phase 3'**
  String get novelDetailsReaderComing;

  /// Novel status badge — work is still being released
  ///
  /// In en, this message translates to:
  /// **'Ongoing'**
  String get novelStatusOngoing;

  /// Novel status badge — work is finished
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get novelStatusCompleted;

  /// Novel status badge — work is paused but not finished
  ///
  /// In en, this message translates to:
  /// **'Hiatus'**
  String get novelStatusHiatus;

  /// Novel status badge — status couldn't be parsed from the source
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get novelStatusUnknown;

  /// Novel status badge — officially licensed (fan translation usually stops)
  ///
  /// In en, this message translates to:
  /// **'Licensed'**
  String get novelStatusLicensed;

  /// Novel status badge — original publication finished (translation may continue)
  ///
  /// In en, this message translates to:
  /// **'Publishing finished'**
  String get novelStatusPublishingFinished;

  /// Novel status badge — the work was cancelled / dropped
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get novelStatusCancelled;

  /// Chapter-row long-press menu action that flips isRead=true
  ///
  /// In en, this message translates to:
  /// **'Mark as read'**
  String get chapterActionMarkRead;

  /// Chapter-row long-press menu action that flips isRead=false
  ///
  /// In en, this message translates to:
  /// **'Mark as unread'**
  String get chapterActionMarkUnread;

  /// Chapter-row long-press menu action that flips isBookmarked=true
  ///
  /// In en, this message translates to:
  /// **'Add bookmark'**
  String get chapterActionBookmark;

  /// Chapter-row long-press menu action that flips isBookmarked=false
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get chapterActionUnbookmark;

  /// Chapter-row long-press menu action that marks every chapter ordered before this one as read
  ///
  /// In en, this message translates to:
  /// **'Mark previous as read'**
  String get chapterActionMarkPreviousRead;

  /// Title of the selection-mode AppBar on Novel Details, showing how many chapters are currently selected
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 selected} other{{count} selected}}'**
  String chapterSelectionTitle(int count);

  /// Overflow menu action in selection mode that selects every chapter in the list
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get chapterSelectionSelectAll;

  /// Overflow menu action in selection mode that flips the selected/unselected state of every chapter
  ///
  /// In en, this message translates to:
  /// **'Invert selection'**
  String get chapterSelectionInvert;

  /// Tooltip on the close button of the selection-mode AppBar
  ///
  /// In en, this message translates to:
  /// **'Exit selection'**
  String get chapterSelectionExit;

  /// Bottom-bar action label / tooltip for the download icon in chapter selection mode
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get chapterActionDownload;

  /// Tooltip on a chapter row whose download is waiting in the queue
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get chapterDownloadQueued;

  /// Tooltip on a chapter row that is actively being downloaded
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get chapterDownloadDownloading;

  /// Tooltip on a chapter row whose download is complete; tap to delete the file
  ///
  /// In en, this message translates to:
  /// **'Remove download'**
  String get chapterDownloadRemove;

  /// Title of the adaptive destructive dialog shown before deleting a downloaded chapter's file
  ///
  /// In en, this message translates to:
  /// **'Remove downloaded chapter?'**
  String get chapterDownloadRemoveConfirmTitle;

  /// Body of the adaptive destructive dialog shown before deleting a downloaded chapter's file
  ///
  /// In en, this message translates to:
  /// **'The downloaded file will be deleted. You can re-download it later if needed.'**
  String get chapterDownloadRemoveConfirmBody;

  /// Tooltip on a chapter row whose download failed or was cancelled
  ///
  /// In en, this message translates to:
  /// **'Retry download'**
  String get chapterDownloadRetry;

  /// Tooltip on the chapter-list toolbar button that bulk-downloads the next N unread, not-yet-downloaded chapters
  ///
  /// In en, this message translates to:
  /// **'Download next unread'**
  String get chapterDownloadNextTooltip;

  /// Title of the sheet that asks how many upcoming unread chapters to download
  ///
  /// In en, this message translates to:
  /// **'Download next unread'**
  String get chapterDownloadNextTitle;

  /// Preset choice in the download-next sheet — downloads the next {count} unread chapters
  ///
  /// In en, this message translates to:
  /// **'Next {count}'**
  String chapterDownloadNextCount(int count);

  /// Choice in the download-next sheet that opens a number field to type a custom count
  ///
  /// In en, this message translates to:
  /// **'Custom…'**
  String get chapterDownloadNextCustom;

  /// Title of the dialog that takes a custom download count
  ///
  /// In en, this message translates to:
  /// **'How many chapters?'**
  String get chapterDownloadNextCustomTitle;

  /// Placeholder inside the custom-count number field
  ///
  /// In en, this message translates to:
  /// **'Number of chapters'**
  String get chapterDownloadNextCustomHint;

  /// Confirm button on the custom-count dialog
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get chapterDownloadNextConfirm;

  /// Snackbar shown when every chapter is already read, downloaded, or queued
  ///
  /// In en, this message translates to:
  /// **'No unread chapters left to download'**
  String get chapterDownloadNextNone;

  /// Snackbar confirming how many chapters the download-next action queued
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Downloading 1 chapter} other{Downloading {count} chapters}}'**
  String chapterDownloadNextQueued(int count);

  /// Generic Cancel action reused across dialogs
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// Label rendered as the swipe-right reveal background on a chapter row
  ///
  /// In en, this message translates to:
  /// **'Mark as read'**
  String get chapterSwipeMarkRead;

  /// Label rendered as the swipe-left reveal background on a chapter row
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get chapterSwipeBookmark;

  /// Title of the Plugin repositories section / card on Browse → Extensions
  ///
  /// In en, this message translates to:
  /// **'Plugin repositories'**
  String get pluginReposSectionTitle;

  /// Helper text under the Plugin repositories section title
  ///
  /// In en, this message translates to:
  /// **'Add a GitHub raw URL pointing at an `index.min.json` to pull installable plugins.'**
  String get pluginReposExplainer;

  /// Button + dialog confirm action for adding a new plugin repo
  ///
  /// In en, this message translates to:
  /// **'Add repo URL'**
  String get pluginReposAddAction;

  /// Title of the add-repo modal dialog
  ///
  /// In en, this message translates to:
  /// **'Add plugin repository'**
  String get pluginReposAddDialogTitle;

  /// Placeholder text inside the add-repo URL TextField
  ///
  /// In en, this message translates to:
  /// **'https://raw.githubusercontent.com/.../index.min.json'**
  String get pluginReposAddDialogHint;

  /// Error shown in the dialog when the URL fetch / JSON parse fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read manifest at that URL.'**
  String get pluginReposAddFailed;

  /// Generic cancel action on the add-repo dialog and remove-repo confirm
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get pluginReposCancel;

  /// Per-repo button that re-fetches the manifest
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get pluginReposSyncNow;

  /// Snackbar shown while a sync is in flight
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get pluginReposSyncing;

  /// Snackbar shown when a sync errors
  ///
  /// In en, this message translates to:
  /// **'Sync failed — leaving cached manifest in place.'**
  String get pluginReposSyncFailed;

  /// Subtitle on a repo row when lastSyncedAt is null
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get pluginReposLastSyncedNever;

  /// Subtitle on a repo row when lastSyncedAt is < 1 minute ago
  ///
  /// In en, this message translates to:
  /// **'Synced just now'**
  String get pluginReposLastSyncedJust;

  /// Per-repo overflow item / destructive button label
  ///
  /// In en, this message translates to:
  /// **'Remove repository'**
  String get pluginReposRemove;

  /// Destructive confirm dialog title for removing a repo
  ///
  /// In en, this message translates to:
  /// **'Remove this repository?'**
  String get pluginReposRemoveConfirmTitle;

  /// Destructive confirm dialog body for removing a repo
  ///
  /// In en, this message translates to:
  /// **'Plugins you already installed from this repo stay installed — they just won\'t receive updates from here anymore.'**
  String get pluginReposRemoveConfirmBody;

  /// Placeholder shown in the Plugin repositories section when zero repos are added
  ///
  /// In en, this message translates to:
  /// **'No plugin repositories yet.'**
  String get pluginReposEmpty;

  /// Section header for installable plugins from synced repos in Browse → Extensions
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get availablePluginsSection;

  /// Placeholder shown when no enabled repo offers any installable plugin (or no repos added)
  ///
  /// In en, this message translates to:
  /// **'No new plugins to install — add a repository to see plugins listed here.'**
  String get availablePluginsEmpty;

  /// Per-row install button for an available plugin
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get availablePluginsInstall;

  /// In-flight install state shown on the row's button
  ///
  /// In en, this message translates to:
  /// **'Installing…'**
  String get availablePluginsInstalling;

  /// Snackbar shown when an install fails (sha256 mismatch or HTTP error)
  ///
  /// In en, this message translates to:
  /// **'Install failed — checksum mismatch or network error.'**
  String get availablePluginsInstallFailed;

  /// Disabled state label on the install button when the plugin is already at the offered version
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get availablePluginsAlreadyInstalled;

  /// Button label on an Available plugin row when the manifest advertises a newer version than the one installed (Phase 5c)
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get availablePluginsUpdate;

  /// Title of the per-plugin settings sheet
  ///
  /// In en, this message translates to:
  /// **'Plugin settings'**
  String get pluginSettingsTitle;

  /// Save button on the settings sheet
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get pluginSettingsSave;

  /// Cancel button on the settings sheet
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get pluginSettingsCancel;

  /// Action that restores every field to the plugin's declared default values
  ///
  /// In en, this message translates to:
  /// **'Reset to defaults'**
  String get pluginSettingsResetDefaults;

  /// Label of the Settings item in the Extensions row overflow menu
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get pluginSettingsMenuItem;

  /// Snackbar shown when the settings setMany write fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save settings — please try again.'**
  String get pluginSettingsSaveFailed;

  /// Title of the Settings row on the More screen
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get moreSettings;

  /// Title of the About row on the More screen
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get moreAbout;

  /// Subtitle of the About row hinting at what the About screen shows
  ///
  /// In en, this message translates to:
  /// **'Version, license, source code'**
  String get moreAboutTagline;

  /// Row label for the license SPDX identifier on the About screen
  ///
  /// In en, this message translates to:
  /// **'License'**
  String get aboutLicense;

  /// Row label for the GitHub repository URL on the About screen
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get aboutSourceCode;

  /// Row label for the copyright notice on the About screen
  ///
  /// In en, this message translates to:
  /// **'Copyright'**
  String get aboutCopyright;

  /// Snackbar shown after tapping the Source code row copies the URL
  ///
  /// In en, this message translates to:
  /// **'Link copied to clipboard'**
  String get aboutCopiedToClipboard;

  /// Title of the Settings index screen (pushed from More)
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Title of the Settings → Appearance row + sub-screen (theme mode picker)
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// Subtitle of the Settings → Appearance row, summarising what it controls
  ///
  /// In en, this message translates to:
  /// **'Theme, dark mode, AMOLED'**
  String get settingsAppearanceSubtitle;

  /// Title of the Settings → Content category (NSFW filter, language defaults)
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get settingsContent;

  /// Subtitle of the Settings → Content row, summarising what it controls
  ///
  /// In en, this message translates to:
  /// **'NSFW filter, language defaults'**
  String get settingsContentSubtitle;

  /// Title of the Settings → Advanced category (network / User-Agent)
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get settingsAdvanced;

  /// Subtitle of the Settings → Advanced row
  ///
  /// In en, this message translates to:
  /// **'User-Agent, network'**
  String get settingsAdvancedSubtitle;

  /// Section header on Settings → Advanced for the User-Agent field
  ///
  /// In en, this message translates to:
  /// **'Default User-Agent'**
  String get settingsUserAgentTitle;

  /// Explanation shown under the User-Agent field on Settings → Advanced
  ///
  /// In en, this message translates to:
  /// **'Sent with every source request. Some sites (e.g. behind Cloudflare) only respond to a real browser\'s User-Agent — paste your browser\'s here if a source keeps failing. Leave it as the default unless you need to change it.'**
  String get settingsUserAgentDescription;

  /// Button that saves the custom User-Agent
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsUserAgentSave;

  /// Button that clears the custom User-Agent back to the built-in default
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get settingsUserAgentReset;

  /// Confirmation snackbar shown after saving the custom User-Agent
  ///
  /// In en, this message translates to:
  /// **'User-Agent saved'**
  String get settingsUserAgentSaved;

  /// Label of the Show-NSFW-sources toggle in Settings → Content
  ///
  /// In en, this message translates to:
  /// **'Show NSFW sources'**
  String get settingsShowNsfwSources;

  /// Subtitle explaining what the Show-NSFW-sources toggle does
  ///
  /// In en, this message translates to:
  /// **'When OFF, 18+ plugins are hidden from Sources and the Available list. Library novels stay visible.'**
  String get settingsShowNsfwSourcesSubtitle;

  /// Theme-mode picker option that follows the OS light/dark setting
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get themeModeSystem;

  /// Subtitle hint under the System theme-mode option
  ///
  /// In en, this message translates to:
  /// **'Follow the device\'s light/dark setting'**
  String get themeModeSystemSubtitle;

  /// Theme-mode picker option — light
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeModeLight;

  /// Theme-mode picker option — Material 3 dark
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeModeDark;

  /// Theme-mode picker option — pure-black dark variant for OLED displays
  ///
  /// In en, this message translates to:
  /// **'AMOLED Black'**
  String get themeModeAmoled;

  /// Subtitle hint under the AMOLED Black theme-mode option
  ///
  /// In en, this message translates to:
  /// **'Pure-black surfaces — saves power on OLED displays'**
  String get themeModeAmoledSubtitle;

  /// Section header above the theme-mode radio group on Settings → Appearance
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsAppearanceThemeSection;

  /// Section header above the locale picker radio group on Settings → Appearance
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsAppearanceLanguageSection;

  /// Section header above the Reader theme preset picker on Settings → Appearance
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get settingsAppearanceReaderSection;

  /// Reader theme preset that inherits whatever the app theme is doing (default)
  ///
  /// In en, this message translates to:
  /// **'Follow app theme'**
  String get readerThemeFollowApp;

  /// Subtitle hint for the Follow app theme reader preset
  ///
  /// In en, this message translates to:
  /// **'Use the same colours as the rest of the app'**
  String get readerThemeFollowAppSubtitle;

  /// Reader theme preset — white background, dark text
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get readerThemeLight;

  /// Reader theme preset — warm cream background, brown text, lowest fatigue
  ///
  /// In en, this message translates to:
  /// **'Sepia'**
  String get readerThemeSepia;

  /// Reader theme preset — dark background, light text
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get readerThemeDark;

  /// Reader theme preset — pure-black background for OLED screens
  ///
  /// In en, this message translates to:
  /// **'AMOLED Black'**
  String get readerThemeAmoled;

  /// Title of the modal bottom sheet for Reader font + spacing tuning
  ///
  /// In en, this message translates to:
  /// **'Reader settings'**
  String get readerSettingsTitle;

  /// Slider label for paragraph font size in the Reader settings sheet
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get readerSettingsFontSize;

  /// Slider label for paragraph line-height multiplier in the Reader settings sheet
  ///
  /// In en, this message translates to:
  /// **'Line height'**
  String get readerSettingsLineHeight;

  /// Section header above the font-size + line-height sliders on Settings → Reader
  ///
  /// In en, this message translates to:
  /// **'Typography'**
  String get readerSettingsTypographySection;

  /// Title of the Settings → Reader category (theme preset + font size + line height)
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get settingsReader;

  /// Subtitle of the Settings → Reader row, summarising what it controls
  ///
  /// In en, this message translates to:
  /// **'Reader theme, font size, line height'**
  String get settingsReaderSubtitle;

  /// Section header for text alignment + margin controls in the Reader settings sheet
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get readerSettingsLayoutSection;

  /// Slider label for em-based paragraph spacing
  ///
  /// In en, this message translates to:
  /// **'Paragraph spacing'**
  String get readerSettingsParagraphSpacing;

  /// Segmented-control label for paragraph alignment (start vs justify)
  ///
  /// In en, this message translates to:
  /// **'Text alignment'**
  String get readerSettingsTextAlign;

  /// Text-align option that flows naturally (left in LTR, right in RTL)
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get readerTextAlignStart;

  /// Text-align option that evens both edges
  ///
  /// In en, this message translates to:
  /// **'Justify'**
  String get readerTextAlignJustify;

  /// Segmented-control label for horizontal page margin
  ///
  /// In en, this message translates to:
  /// **'Margin'**
  String get readerSettingsMargin;

  /// Horizontal margin preset — minimal padding
  ///
  /// In en, this message translates to:
  /// **'Narrow'**
  String get readerMarginNarrow;

  /// Horizontal margin preset — default padding
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get readerMarginNormal;

  /// Horizontal margin preset — generous padding
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get readerMarginWide;

  /// Title of the chapters list sheet
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get readerChaptersTitle;

  /// Singular noun used after the chapter count in the chapters sheet header
  ///
  /// In en, this message translates to:
  /// **'chapter'**
  String get readerChaptersOne;

  /// Plural noun used after the chapter count in the chapters sheet header
  ///
  /// In en, this message translates to:
  /// **'chapters'**
  String get readerChaptersMany;

  /// Locale picker option that follows the OS language
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get localeSystem;

  /// Subtitle hint under the System locale option
  ///
  /// In en, this message translates to:
  /// **'Follow the device\'s language setting'**
  String get localeSystemSubtitle;

  /// Headline of the empty state shown on Library when zero novels have inLibrary=true
  ///
  /// In en, this message translates to:
  /// **'Your library is empty'**
  String get libraryEmptyTitle;

  /// Subtitle of the Library empty state
  ///
  /// In en, this message translates to:
  /// **'Add a novel from Browse to start your collection.'**
  String get libraryEmptySubtitle;

  /// CTA on the Library empty state that navigates to the Browse tab
  ///
  /// In en, this message translates to:
  /// **'Browse Sources'**
  String get libraryBrowseSources;

  /// Headline of the inline ErrorState on Library when the DB stream errors
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your library.'**
  String get libraryLoadFailed;

  /// Tooltip on the AppBar search icon on Library
  ///
  /// In en, this message translates to:
  /// **'Search library'**
  String get librarySearch;

  /// Placeholder text inside the expanded library search field
  ///
  /// In en, this message translates to:
  /// **'Search your library'**
  String get librarySearchHint;

  /// Tooltip on the close-X button of the expanded library search field
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get librarySearchClose;

  /// Empty state when a non-empty search returns zero matching library novels
  ///
  /// In en, this message translates to:
  /// **'No novels match \"{query}\".'**
  String librarySearchNoResults(String query);

  /// Tooltip on the AppBar sort icon on Library
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get librarySort;

  /// Library sort option — alphabetical by title
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get librarySortTitle;

  /// Library sort option — most recently added first
  ///
  /// In en, this message translates to:
  /// **'Date added'**
  String get librarySortDateAdded;

  /// Library sort option — most recently read first
  ///
  /// In en, this message translates to:
  /// **'Last read'**
  String get librarySortLastRead;

  /// Tooltip on the view-mode toggle icon when currently in grid mode
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get libraryViewModeSwitchToList;

  /// Tooltip on the view-mode toggle icon when currently in list mode
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get libraryViewModeSwitchToGrid;

  /// Title of the library filter sheet
  ///
  /// In en, this message translates to:
  /// **'Filter library'**
  String get libraryFilterTitle;

  /// Section header inside the library filter sheet for the read-status group
  ///
  /// In en, this message translates to:
  /// **'Read status'**
  String get libraryFilterReadStatus;

  /// Read-status option — no filter
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get libraryFilterReadAll;

  /// Read-status option — only novels with ≥ 1 unread chapter
  ///
  /// In en, this message translates to:
  /// **'Has unread'**
  String get libraryFilterReadHasUnread;

  /// Read-status option — only novels where every chapter is read
  ///
  /// In en, this message translates to:
  /// **'All read'**
  String get libraryFilterReadAllRead;

  /// Section header for the novel-status multi-select (Ongoing/Completed/…)
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get libraryFilterStatus;

  /// Section header for the language multi-select
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get libraryFilterLanguage;

  /// Section header for the source-plugin multi-select
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get libraryFilterSource;

  /// Button on the library filter sheet that clears every filter
  ///
  /// In en, this message translates to:
  /// **'Reset filters'**
  String get libraryFilterReset;

  /// Empty-state copy when the library has novels but every active filter excludes them
  ///
  /// In en, this message translates to:
  /// **'No novels match the current filters.'**
  String get libraryFilterNoResults;

  /// Label on the FAB that resumes the most-recently-opened library chapter
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get libraryContinueReading;

  /// Default tab name for the categories TabBar — shows every library novel
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get libraryCategoryAll;

  /// Tooltip on the X button that exits library multi-select
  ///
  /// In en, this message translates to:
  /// **'Close selection'**
  String get librarySelectionClose;

  /// AppBar title while in library multi-select
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} selected} other{{count} selected}}'**
  String librarySelectionCount(int count);

  /// Tooltip on the select-all action in library multi-select
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get librarySelectionAll;

  /// Tooltip on the invert action in library multi-select
  ///
  /// In en, this message translates to:
  /// **'Invert selection'**
  String get librarySelectionInvert;

  /// Tooltip on the Remove action in the library selection bottom bar
  ///
  /// In en, this message translates to:
  /// **'Remove from library'**
  String get librarySelectionRemove;

  /// Tooltip on the Move-to-category action in the library selection bottom bar
  ///
  /// In en, this message translates to:
  /// **'Move to category'**
  String get librarySelectionMoveToCategory;

  /// Title of the Settings → Categories screen
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categoriesTitle;

  /// FAB label on the categories screen + dialog title when adding
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get categoriesAdd;

  /// Dialog title when renaming an existing category
  ///
  /// In en, this message translates to:
  /// **'Rename category'**
  String get categoriesRename;

  /// Hint text inside the category add/rename dialog TextField
  ///
  /// In en, this message translates to:
  /// **'Category name'**
  String get categoriesNameHint;

  /// Label of the destructive Delete action on a category row
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get categoriesDelete;

  /// Adaptive-destructive-dialog title when deleting a category
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String categoriesDeleteTitle(String name);

  /// Adaptive-destructive-dialog body explaining what category deletion does
  ///
  /// In en, this message translates to:
  /// **'Novels in this category stay in your library — they just lose the tag.'**
  String get categoriesDeleteBody;

  /// Empty-state headline on the categories screen
  ///
  /// In en, this message translates to:
  /// **'No categories yet'**
  String get categoriesEmptyTitle;

  /// Empty-state subtitle explaining what categories are for
  ///
  /// In en, this message translates to:
  /// **'Add a category to organise your library — Reading, Plan to read, Finished, etc.'**
  String get categoriesEmptyBody;

  /// Headline of the inline ErrorState on the Reader when no cached chapter text is available
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this chapter.'**
  String get readerLoadFailed;

  /// Snackbar shown when a chapter refresh fails but cached text is on screen
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh — showing previous text.'**
  String get readerRefreshFailed;

  /// Empty state shown when the plugin returns zero paragraphs / empty text
  ///
  /// In en, this message translates to:
  /// **'This chapter is empty.'**
  String get readerNoContent;

  /// Tooltip for the home/novel AppBar action in the Reader that returns to the chapter's novel page
  ///
  /// In en, this message translates to:
  /// **'Novel page'**
  String get readerOpenNovel;

  /// Retry action on the Reader error state and snackbars
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get readerRetry;

  /// Headline on the History empty state shown when zero chapters have been marked as read
  ///
  /// In en, this message translates to:
  /// **'No reading history yet'**
  String get historyEmptyTitle;

  /// Subtitle on the History empty state
  ///
  /// In en, this message translates to:
  /// **'Open a chapter in your library and the History tab will track it for you.'**
  String get historyEmptySubtitle;

  /// AppBar action on the History tab that wipes all entries
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get historyClearAll;

  /// Destructive confirm dialog title for clearing all history entries
  ///
  /// In en, this message translates to:
  /// **'Clear reading history?'**
  String get historyClearConfirmTitle;

  /// Destructive confirm dialog body explaining what Clear history does
  ///
  /// In en, this message translates to:
  /// **'This removes every entry from your reading history. Your library and chapter read-state are not affected.'**
  String get historyClearConfirmBody;

  /// Date-group header on the History feed for entries read today
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get historyGroupToday;

  /// Date-group header on the History feed for entries read yesterday
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get historyGroupYesterday;

  /// Date-group header for entries from the past 7 days (excluding today/yesterday)
  ///
  /// In en, this message translates to:
  /// **'Earlier this week'**
  String get historyGroupThisWeek;

  /// Date-group header for entries older than 7 days
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get historyGroupEarlier;

  /// Headline on the Updates empty state when no library novels have new chapters
  ///
  /// In en, this message translates to:
  /// **'No new chapters'**
  String get updatesEmptyTitle;

  /// Subtitle on the Updates empty state
  ///
  /// In en, this message translates to:
  /// **'Pull to refresh — we\'ll check your library for new chapters.'**
  String get updatesEmptySubtitle;

  /// Snackbar shown when a library-wide updates refresh is in flight
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get updatesRefreshing;

  /// Snackbar shown when at least one source's getNovelDetails call failed during a library-wide refresh
  ///
  /// In en, this message translates to:
  /// **'Some sources didn\'t respond.'**
  String get updatesRefreshFailed;

  /// Headline on the Updates inline ErrorState when the DB stream errors
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load updates.'**
  String get updatesLoadFailed;

  /// AppBar subtitle on Updates showing when the last refresh happened. {ago} is a short relative-time chunk like '5m', '3h', '2d', or 'just now'.
  ///
  /// In en, this message translates to:
  /// **'Refreshed {ago}'**
  String updatesRefreshedAgo(String ago);

  /// Inserted as {ago} in updatesRefreshedAgo when the last refresh was less than a minute ago.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get updatesRefreshedJustNow;

  /// AppBar subtitle on Updates before the user has triggered any refresh
  ///
  /// In en, this message translates to:
  /// **'Pull down or tap refresh to check for updates'**
  String get updatesRefreshedNever;

  /// Tiny pill on an Updates row whose chapter dateUpload is newer than the previous refresh watermark
  ///
  /// In en, this message translates to:
  /// **'NEW'**
  String get updatesNewBadge;

  /// Row label on the More screen that opens the Downloads Queue inspector
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get moreDownloads;

  /// Secondary copy on the More → Downloads row
  ///
  /// In en, this message translates to:
  /// **'Manage your chapter downloads'**
  String get moreDownloadsSubtitle;

  /// AppBar title on the Downloads Queue screen
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloadsQueueTitle;

  /// Inline ErrorState headline when the downloads stream errors
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load downloads.'**
  String get downloadsLoadFailed;

  /// Empty state heading on the Downloads Queue screen
  ///
  /// In en, this message translates to:
  /// **'No downloads yet'**
  String get downloadsEmptyTitle;

  /// Empty state subtitle on the Downloads Queue screen
  ///
  /// In en, this message translates to:
  /// **'Chapters you download for offline reading appear here.'**
  String get downloadsEmptyBody;

  /// Section header for chapters currently being downloaded
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get downloadsSectionDownloading;

  /// Section header for chapters waiting in the queue
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get downloadsSectionQueued;

  /// Section header for chapters whose download failed
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get downloadsSectionFailed;

  /// Section header for chapters whose download was cancelled by the user
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get downloadsSectionCancelled;

  /// Section header for chapters whose download finished
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get downloadsSectionDone;

  /// AppBar action on Downloads Queue that removes every `done` download in one batch
  ///
  /// In en, this message translates to:
  /// **'Clear completed'**
  String get downloadsClearCompleted;

  /// Title of the destructive confirm dialog before clearing all completed downloads
  ///
  /// In en, this message translates to:
  /// **'Clear completed downloads?'**
  String get downloadsClearCompletedConfirmTitle;

  /// Body of the destructive confirm dialog before clearing all completed downloads
  ///
  /// In en, this message translates to:
  /// **'All completed download files will be deleted. You can re-download chapters later.'**
  String get downloadsClearCompletedConfirmBody;

  /// Pluralised chapter count shown under each novel header in the Downloads Queue (e.g. '3 chapters')
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} chapter} other{{count} chapters}}'**
  String downloadsChapterCount(int count);

  /// Tooltip on the trailing icon of a Completed-bucket novel row; deletes every downloaded chapter for that novel
  ///
  /// In en, this message translates to:
  /// **'Delete all downloads for this novel'**
  String get downloadsBulkDeleteTooltip;

  /// Tooltip on the trailing icon of a Queued/Downloading-bucket novel row; cancels every in-flight or queued chapter for that novel
  ///
  /// In en, this message translates to:
  /// **'Cancel all for this novel'**
  String get downloadsBulkCancelTooltip;

  /// Tooltip on the trailing icon of a Failed/Cancelled-bucket novel row; re-queues every chapter in that bucket
  ///
  /// In en, this message translates to:
  /// **'Retry all for this novel'**
  String get downloadsBulkRetryTooltip;

  /// Title of the destructive confirm dialog before deleting every downloaded chapter of one novel
  ///
  /// In en, this message translates to:
  /// **'Delete all downloads?'**
  String get downloadsBulkDeleteConfirmTitle;

  /// Body of the destructive confirm dialog before bulk-deleting one novel's downloads; novelTitle is interpolated.
  ///
  /// In en, this message translates to:
  /// **'Every downloaded chapter for \"{novelTitle}\" will be removed. You can re-download them later.'**
  String downloadsBulkDeleteConfirmBody(String novelTitle);

  /// Fallback screen title for an unmatched route or malformed deep link
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get routeNotFound;

  /// Button on the route-not-found screen that returns to the Library tab
  ///
  /// In en, this message translates to:
  /// **'Go to Library'**
  String get routeNotFoundGoHome;

  /// Shown when a request fails because of a network/connection problem (offline, timeout, host unreachable).
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check your connection and try again.'**
  String get errorNoConnection;

  /// Discreet caption shown under a loading spinner while a transient network request is being retried.
  ///
  /// In en, this message translates to:
  /// **'Retrying…'**
  String get networkRetrying;

  /// Title of the inline error / sheet shown when a source is gated behind a Cloudflare challenge.
  ///
  /// In en, this message translates to:
  /// **'Protected by Cloudflare'**
  String get cloudflareTitle;

  /// No description provided for @cloudflareBody.
  ///
  /// In en, this message translates to:
  /// **'This source is behind a Cloudflare check. Solve it once in your browser, then paste the clearance below to continue.'**
  String get cloudflareBody;

  /// Button that opens the Cloudflare solve sheet.
  ///
  /// In en, this message translates to:
  /// **'Solve Cloudflare'**
  String get cloudflareSolve;

  /// No description provided for @cloudflareOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get cloudflareOpenInBrowser;

  /// No description provided for @cloudflareStep1.
  ///
  /// In en, this message translates to:
  /// **'1. Open the site in your browser and wait for the \"Just a moment…\" check to finish.'**
  String get cloudflareStep1;

  /// No description provided for @cloudflareStep2.
  ///
  /// In en, this message translates to:
  /// **'2. Open DevTools (F12) → Application → Cookies, and copy the value of the cf_clearance cookie.'**
  String get cloudflareStep2;

  /// No description provided for @cloudflareStep3.
  ///
  /// In en, this message translates to:
  /// **'3. Paste the cf_clearance value below. The User-Agent is pre-filled to match the app — only change it if you solved in a browser with a different one.'**
  String get cloudflareStep3;

  /// No description provided for @cloudflareClearanceLabel.
  ///
  /// In en, this message translates to:
  /// **'cf_clearance cookie value'**
  String get cloudflareClearanceLabel;

  /// No description provided for @cloudflareUserAgentLabel.
  ///
  /// In en, this message translates to:
  /// **'User-Agent'**
  String get cloudflareUserAgentLabel;

  /// No description provided for @cloudflareTest.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get cloudflareTest;

  /// No description provided for @cloudflareApply.
  ///
  /// In en, this message translates to:
  /// **'Save & retry'**
  String get cloudflareApply;

  /// No description provided for @cloudflareTestSuccess.
  ///
  /// In en, this message translates to:
  /// **'Clearance works — you\'re through.'**
  String get cloudflareTestSuccess;

  /// No description provided for @cloudflareTestStillChallenged.
  ///
  /// In en, this message translates to:
  /// **'Still challenged — double-check the cookie and User-Agent match the browser you solved it in.'**
  String get cloudflareTestStillChallenged;

  /// No description provided for @cloudflareTestNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the source to test. Check your connection.'**
  String get cloudflareTestNetworkError;

  /// No description provided for @cloudflareMissingFields.
  ///
  /// In en, this message translates to:
  /// **'Paste both the cf_clearance value and the User-Agent.'**
  String get cloudflareMissingFields;

  /// No description provided for @cloudflareCouldNotOpen.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open a browser on this device.'**
  String get cloudflareCouldNotOpen;

  /// Hint shown above the in-app WebView while the user solves a Cloudflare challenge on mobile.
  ///
  /// In en, this message translates to:
  /// **'Complete the check below — this closes automatically once you\'re through.'**
  String get cloudflareWebViewHint;

  /// Shown briefly while the extracted clearance is saved after a successful mobile WebView solve.
  ///
  /// In en, this message translates to:
  /// **'Applying…'**
  String get cloudflareApplying;

  /// Persistent banner shown when a plugin throws or returns a malformed result (not a network problem).
  ///
  /// In en, this message translates to:
  /// **'This source isn\'t responding correctly — it may be broken or out of date.'**
  String get pluginErrorBannerBody;

  /// No description provided for @pluginErrorDisable.
  ///
  /// In en, this message translates to:
  /// **'Disable source'**
  String get pluginErrorDisable;

  /// No description provided for @pluginErrorDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get pluginErrorDismiss;

  /// No description provided for @pluginErrorDisabled.
  ///
  /// In en, this message translates to:
  /// **'Source disabled. Re-enable it from Browse → Extensions.'**
  String get pluginErrorDisabled;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
