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

  /// Brand name shown in the app bar. Latin rendering of the Arabic ورق ("paper") — the Arabic locale renders it in Arabic script.
  ///
  /// In en, this message translates to:
  /// **'Waraq'**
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
  /// **'This source isn\'t responding correctly. You can disable it for now.'**
  String get sourceDetailPluginErrorMessage;

  /// Banner action that disables a misbehaving plugin
  ///
  /// In en, this message translates to:
  /// **'Disable source'**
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
  /// **'Extension repositories'**
  String get pluginReposSectionTitle;

  /// Helper text under the Plugin repositories section title
  ///
  /// In en, this message translates to:
  /// **'Add a GitHub raw URL pointing at an index.min.json to pull installable extensions.'**
  String get pluginReposExplainer;

  /// Button + dialog confirm action for adding a new plugin repo
  ///
  /// In en, this message translates to:
  /// **'Add repo URL'**
  String get pluginReposAddAction;

  /// Title of the add-repo modal dialog
  ///
  /// In en, this message translates to:
  /// **'Add extension repository'**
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

  /// Placeholder shown in the Plugin repositories section when zero repos are added
  ///
  /// In en, this message translates to:
  /// **'No extension repositories yet.'**
  String get pluginReposEmpty;

  /// Section header for installable plugins from synced repos in Browse → Extensions
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get availablePluginsSection;

  /// Shown in place of the Available list when a language filter hides every entry — distinguishes 'the filter hid it' from 'the repo has nothing', which look identical otherwise
  ///
  /// In en, this message translates to:
  /// **'No extensions in the languages you picked. Change the filter to see the rest.'**
  String get availablePluginsEmptyForFilter;

  /// Placeholder shown when no enabled repo offers any installable plugin (or no repos added)
  ///
  /// In en, this message translates to:
  /// **'No new extensions to install — add a repository to see extensions listed here.'**
  String get availablePluginsEmpty;

  /// Per-row install button for an available plugin
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get availablePluginsInstall;

  /// Title of the first onboarding step, which offers to restore a backup
  ///
  /// In en, this message translates to:
  /// **'Have you used Waraq before?'**
  String get onboardingRestoreTitle;

  /// Body of the restore onboarding step
  ///
  /// In en, this message translates to:
  /// **'If you have a backup from another device, restore it now and your library, history and settings come back with it.'**
  String get onboardingRestoreBody;

  /// Choice for a user with no backup
  ///
  /// In en, this message translates to:
  /// **'Start fresh'**
  String get onboardingRestoreFresh;

  /// Subtitle under the start-fresh choice
  ///
  /// In en, this message translates to:
  /// **'Set everything up from scratch'**
  String get onboardingRestoreFreshSubtitle;

  /// Choice that opens the file picker to restore a backup during setup
  ///
  /// In en, this message translates to:
  /// **'Restore a backup'**
  String get onboardingRestoreFromBackup;

  /// Subtitle under the restore choice, before a restore has run
  ///
  /// In en, this message translates to:
  /// **'Pick a .waraq backup file'**
  String get onboardingRestoreFromBackupSubtitle;

  /// Snackbar when the user taps start-fresh after a restore has already merged; a restore cannot be undone from here
  ///
  /// In en, this message translates to:
  /// **'The backup is already restored — carry on to finish setting up.'**
  String get onboardingRestoreAlreadyDone;

  /// Note shown after a successful restore during setup, explaining why the storage step still appears
  ///
  /// In en, this message translates to:
  /// **'You will still be asked for a download folder — a backup doesn\'t carry one, because it names a folder on the device it was made on.'**
  String get onboardingRestoreStorageNote;

  /// Menu action on a repository row that opens the dialog for changing its URL
  ///
  /// In en, this message translates to:
  /// **'Edit URL'**
  String get pluginReposEdit;

  /// Title of the dialog for changing an existing repository's URL
  ///
  /// In en, this message translates to:
  /// **'Edit repository URL'**
  String get pluginReposEditDialogTitle;

  /// Confirm button on the edit-repository dialog
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get pluginReposSaveAction;

  /// Inline error when the edited URL belongs to a repository that is already added
  ///
  /// In en, this message translates to:
  /// **'Another repository already uses this URL.'**
  String get pluginReposDuplicateUrl;

  /// Tooltip on the Extensions tab's filter icon and title of the language filter sheet
  ///
  /// In en, this message translates to:
  /// **'Filter by language'**
  String get browseFilterLanguages;

  /// Action clearing the extension language filter back to every language
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get browseFilterLanguagesAll;

  /// In-flight install state shown on the row's button
  ///
  /// In en, this message translates to:
  /// **'Installing…'**
  String get availablePluginsInstalling;

  /// Snackbar shown when an install fails for a reason with no more specific message. Deliberately does NOT name the checksum: this string used to read 'checksum mismatch or network error' and was shown for every failure, so a 404, a blocked address and a real mismatch all reported themselves as a checksum problem and nobody could tell them apart.
  ///
  /// In en, this message translates to:
  /// **'Install failed — the extension couldn\'t be downloaded.'**
  String get availablePluginsInstallFailed;

  /// Snackbar shown when the plugin code's sha256 genuinely does not match the manifest's — names the repo as the likely cause, because it usually is
  ///
  /// In en, this message translates to:
  /// **'Install failed — the downloaded file doesn\'t match the checksum this repo published. The repo\'s manifest is probably out of date.'**
  String get availablePluginsInstallChecksum;

  /// Snackbar when the install is refused before or during the fetch. Carries the guard's own reason verbatim rather than a paraphrase: 'pointed at an address the app won't fetch from' named a cause without evidence, which is the same mistake as the checksum string it replaced.
  ///
  /// In en, this message translates to:
  /// **'Install failed — {reason}'**
  String availablePluginsInstallBlocked(String reason);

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
  /// **'Source settings'**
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
  /// **'Theme, colours, language'**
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
  /// **'When OFF, 18+ sources are hidden from Sources and the Available list. Library novels stay visible.'**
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
  /// **'Theme, text size, spacing, layout and more'**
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

  /// Reader setting: how wide the text column may grow on a wide window (desktop / tablet)
  ///
  /// In en, this message translates to:
  /// **'Text width'**
  String get readerSettingsTextWidth;

  /// Text width preset — about 55 characters per line
  ///
  /// In en, this message translates to:
  /// **'Narrow'**
  String get readerTextWidthNarrow;

  /// Text width preset — about 70 characters per line (default)
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get readerTextWidthNormal;

  /// Text width preset — about 95 characters per line
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get readerTextWidthWide;

  /// Text width preset — the whole window
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get readerTextWidthFull;

  /// Title of the chapters list sheet
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get readerChaptersTitle;

  /// Tooltip and screen-reader label of the reader bottom bar's previous-chapter button
  ///
  /// In en, this message translates to:
  /// **'Previous chapter'**
  String get readerPreviousChapter;

  /// Tooltip and screen-reader label of the reader bottom bar's next-chapter button
  ///
  /// In en, this message translates to:
  /// **'Next chapter'**
  String get readerNextChapter;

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

  /// Tooltip for the refresh action in the Reader top bar, which refetches the chapter from its source
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get readerRefresh;

  /// Tooltip on the disabled Reader refresh action, shown when the chapter is rendered from its downloaded file
  ///
  /// In en, this message translates to:
  /// **'Saved offline — remove the download to fetch it again'**
  String get readerRefreshUnavailableOffline;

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

  /// Headline of the inline ErrorState on History when the DB stream errors
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your history.'**
  String get historyLoadFailed;

  /// Swipe-to-remove reveal label behind a single History row
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get historyRemove;

  /// Snackbar after a bulk history removal
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry removed} other{{count} entries removed}}'**
  String historyRemovedCount(int count);

  /// Snackbar shown after swiping a single History entry away
  ///
  /// In en, this message translates to:
  /// **'Removed from history'**
  String get historyRemoved;

  /// Snackbar shown after a full swipe removed every history entry for a novel
  ///
  /// In en, this message translates to:
  /// **'Removed this novel from history'**
  String get historyRemovedAll;

  /// Title of the sheet offering the two removal scopes on a History row
  ///
  /// In en, this message translates to:
  /// **'Remove from history'**
  String get historyRemoveSheetTitle;

  /// Removes only the visible entry, so the row falls back to the chapter read before it
  ///
  /// In en, this message translates to:
  /// **'Remove this entry'**
  String get historyRemoveThisChapter;

  /// Removes every history entry for the novel
  ///
  /// In en, this message translates to:
  /// **'Remove all of this novel'**
  String get historyRemoveThisNovel;

  /// Tooltip of the ⋮ menu on a History row.
  ///
  /// In en, this message translates to:
  /// **'Remove options'**
  String get historyRowActions;

  /// Generic Undo action (e.g. undo removing a History entry)
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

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

  /// Section header for downloads the user set aside
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get downloadsSectionPaused;

  /// Tooltip: pause one download
  ///
  /// In en, this message translates to:
  /// **'Pause download'**
  String get chapterDownloadPause;

  /// Tooltip: resume one paused download
  ///
  /// In en, this message translates to:
  /// **'Resume download'**
  String get chapterDownloadResume;

  /// Tooltip on a chapter row whose download is paused
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get chapterDownloadPaused;

  /// Bulk pause tooltip
  ///
  /// In en, this message translates to:
  /// **'Pause all for this novel'**
  String get downloadsBulkPauseTooltip;

  /// Bulk resume tooltip
  ///
  /// In en, this message translates to:
  /// **'Resume all for this novel'**
  String get downloadsBulkResumeTooltip;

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

  /// Tooltip on the action that drops a cancelled or failed download from the Downloads list. Nothing is on disk for these, so it removes the entry only.
  ///
  /// In en, this message translates to:
  /// **'Remove from list'**
  String get downloadsRemoveEntry;

  /// Tooltip on the bulk action clearing a novel’s cancelled or failed download entries
  ///
  /// In en, this message translates to:
  /// **'Remove these from the list'**
  String get downloadsBulkRemoveEntries;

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
  /// **'This source is behind a Cloudflare check. Pass it once in your own browser, then copy its cf_clearance cookie into the field below — your browser’s User-Agent fills in by itself.'**
  String get cloudflareBody;

  /// Button that opens the Cloudflare solve sheet.
  ///
  /// In en, this message translates to:
  /// **'Verify in browser'**
  String get cloudflareSolve;

  /// No description provided for @cloudflareOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get cloudflareOpenInBrowser;

  /// No description provided for @cloudflareStep1.
  ///
  /// In en, this message translates to:
  /// **'1. Open the site in your browser and wait until the \"Just a moment…\" check is done.'**
  String get cloudflareStep1;

  /// No description provided for @cloudflareStep2.
  ///
  /// In en, this message translates to:
  /// **'2. Copy the cf_clearance cookie: press F12, open Application → Cookies, pick the site, and copy the value next to cf_clearance.'**
  String get cloudflareStep2;

  /// No description provided for @cloudflareStep3.
  ///
  /// In en, this message translates to:
  /// **'3. Your browser’s User-Agent fills in by itself when you open the site with the button above. You can also leave it empty to use the app’s own (Settings → Advanced).'**
  String get cloudflareStep3;

  /// No description provided for @cloudflareClearanceLabel.
  ///
  /// In en, this message translates to:
  /// **'cf_clearance cookie value'**
  String get cloudflareClearanceLabel;

  /// No description provided for @cloudflareUserAgentLabel.
  ///
  /// In en, this message translates to:
  /// **'Your browser’s User-Agent (optional)'**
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
  /// **'Paste the cf_clearance cookie first.'**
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

  /// Title of the Settings -> Backup screen and its row
  ///
  /// In en, this message translates to:
  /// **'Backup & restore'**
  String get settingsBackup;

  /// Subtitle of the Settings -> Backup row
  ///
  /// In en, this message translates to:
  /// **'Export your library, automatic backups'**
  String get settingsBackupSubtitle;

  /// Section header for the manual export/import actions
  ///
  /// In en, this message translates to:
  /// **'Back up and restore'**
  String get backupManualSection;

  /// Action that writes a backup file to a location the user picks
  ///
  /// In en, this message translates to:
  /// **'Export backup'**
  String get backupExportAction;

  /// Subtitle of the export row
  ///
  /// In en, this message translates to:
  /// **'Save a copy you can keep anywhere'**
  String get backupExportSubtitle;

  /// Title of the system save-file dialog
  ///
  /// In en, this message translates to:
  /// **'Save backup'**
  String get backupExportTitle;

  /// Snackbar after a successful export
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupExportDone;

  /// Snackbar when an export fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the backup.'**
  String get backupExportFailed;

  /// Action that imports a backup file
  ///
  /// In en, this message translates to:
  /// **'Restore from file'**
  String get backupRestoreAction;

  /// Subtitle of the restore row
  ///
  /// In en, this message translates to:
  /// **'Merge a backup into this device'**
  String get backupRestoreSubtitle;

  /// Title of the system open-file dialog
  ///
  /// In en, this message translates to:
  /// **'Choose a backup'**
  String get backupRestoreTitle;

  /// Confirm dialog title before restoring
  ///
  /// In en, this message translates to:
  /// **'Restore this backup?'**
  String get backupRestoreConfirmTitle;

  /// Confirm dialog body explaining that restore merges and never deletes
  ///
  /// In en, this message translates to:
  /// **'Your current library is kept. Anything from the backup that is missing here is added, and chapters you have already read stay read.'**
  String get backupRestoreConfirmBody;

  /// Snackbar summarising a restore
  ///
  /// In en, this message translates to:
  /// **'Restored {novels} novels and {chapters} chapters'**
  String backupRestoreDone(int novels, int chapters);

  /// Snackbar when a restore fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read that backup file.'**
  String get backupRestoreFailed;

  /// Dialog title listing plugins the restored library needs
  ///
  /// In en, this message translates to:
  /// **'Some sources aren\'t installed'**
  String get backupMissingPluginsTitle;

  /// Dialog body listing the missing plugin ids
  ///
  /// In en, this message translates to:
  /// **'Install these sources to read the novels that came with this backup:\n\n{plugins}'**
  String backupMissingPluginsBody(String plugins);

  /// Section header for the auto-backup frequency picker
  ///
  /// In en, this message translates to:
  /// **'Automatic backups'**
  String get backupAutoSection;

  /// Auto-backup frequency option - disabled
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get backupFrequencyOff;

  /// Auto-backup frequency option - once a day
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get backupFrequencyDaily;

  /// Auto-backup frequency option - once a week
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get backupFrequencyWeekly;

  /// Action that writes an automatic backup immediately
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get backupRunNow;

  /// Subtitle when no automatic backup has run
  ///
  /// In en, this message translates to:
  /// **'No automatic backup yet'**
  String get backupNeverRun;

  /// Subtitle showing when the last automatic backup ran
  ///
  /// In en, this message translates to:
  /// **'Last backup {when}'**
  String backupLastRun(String when);

  /// Snackbar after an automatic backup runs
  ///
  /// In en, this message translates to:
  /// **'Backup saved on this device'**
  String get backupSavedLocal;

  /// How many automatic backups are currently stored
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No saved copies} one{1 saved copy} other{{count} saved copies}}'**
  String backupStoredCopies(int count);

  /// Explains backup rotation
  ///
  /// In en, this message translates to:
  /// **'Older copies are removed automatically'**
  String get backupStoredCopiesSubtitle;

  /// Section header for the backup contents explainer
  ///
  /// In en, this message translates to:
  /// **'What\'s included'**
  String get backupContentsSection;

  /// Explains exactly what a backup contains and what it omits
  ///
  /// In en, this message translates to:
  /// **'Your library, reading progress, bookmarks, categories, history, sources list and settings.\n\nDownloaded chapters and covers are not included - they can be downloaded again, and including them would make backups enormous. Sign-in cookies are never backed up.'**
  String get backupContentsBody;

  /// Warns that app-internal automatic backups do not survive uninstall
  ///
  /// In en, this message translates to:
  /// **'Automatic backups are stored inside the app, so they are deleted if you uninstall it. Use Export backup to keep a copy somewhere safe.'**
  String get backupUninstallWarning;

  /// Generic acknowledge action
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// Snackbar after enabling a source
  ///
  /// In en, this message translates to:
  /// **'{name} enabled'**
  String browseExtensionEnabled(String name);

  /// Overflow action + confirm button that removes a source
  ///
  /// In en, this message translates to:
  /// **'Uninstall'**
  String get browseExtensionUninstall;

  /// Confirm dialog title before uninstalling a source
  ///
  /// In en, this message translates to:
  /// **'Uninstall {name}?'**
  String browseExtensionUninstallTitle(String name);

  /// Confirm dialog body explaining what uninstalling a source does
  ///
  /// In en, this message translates to:
  /// **'Novels you added from this source stay in your library, but you won\'t be able to read new chapters until you reinstall it.'**
  String get browseExtensionUninstallBody;

  /// Snackbar after uninstalling a source
  ///
  /// In en, this message translates to:
  /// **'{name} uninstalled'**
  String browseExtensionUninstalled(String name);

  /// Debug-only button that installs the bundled test plugin
  ///
  /// In en, this message translates to:
  /// **'Install test source (dev)'**
  String get browseDevInstall;

  /// Snackbar after the dev test source installs
  ///
  /// In en, this message translates to:
  /// **'Test source installed'**
  String get browseDevInstallDone;

  /// Snackbar when the dev test source fails to install
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t install the test source.'**
  String get browseDevInstallFailed;

  /// Generic retry action, used by the shared error state
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// Shown in the Extensions list when nothing is installed
  ///
  /// In en, this message translates to:
  /// **'No extensions installed yet.'**
  String get browseExtensionsEmpty;

  /// Inline error when a settings screen's stream fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load these settings.'**
  String get settingsLoadFailed;

  /// Inline error when the categories stream fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your categories.'**
  String get categoriesLoadFailed;

  /// Inline error when Migrate can't read the plugin list
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your sources.'**
  String get migrateLoadSourcesFailed;

  /// Inline error when Migrate can't read a source's library novels
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load novels from this source.'**
  String get migrateLoadNovelsFailed;

  /// Inline error when the plugin-repos stream fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your repositories.'**
  String get pluginReposLoadFailed;

  /// Inline error when the available-plugins aggregation fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load available extensions.'**
  String get availablePluginsLoadFailed;

  /// Row title showing where chapters and backups are kept
  ///
  /// In en, this message translates to:
  /// **'Storage folder'**
  String get downloadsLocationCurrent;

  /// Row title when no storage folder has been chosen yet
  ///
  /// In en, this message translates to:
  /// **'Choose a folder'**
  String get downloadsLocationNotSet;

  /// Snackbar after picking a storage folder
  ///
  /// In en, this message translates to:
  /// **'Storage folder updated'**
  String get downloadsLocationChanged;

  /// Snackbar when picking a storage folder fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t set that folder.'**
  String get downloadsLocationFailed;

  /// Action that re-attaches chapter files already in the storage folder
  ///
  /// In en, this message translates to:
  /// **'Find downloaded chapters'**
  String get downloadsRescanAction;

  /// Subtitle of the rescan row
  ///
  /// In en, this message translates to:
  /// **'Match files already in the folder to your library'**
  String get downloadsRescanSubtitle;

  /// Snackbar reporting how many chapter files were re-attached
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No new chapters found} one{Found 1 downloaded chapter} other{Found {count} downloaded chapters}}'**
  String downloadsRescanDone(int count);

  /// Snackbar when the rescan fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t scan the folder.'**
  String get downloadsRescanFailed;

  /// Inline error when the installed-sources query fails on Browse
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your sources.'**
  String get browseLoadSourcesFailed;

  /// Empty-state headline on Browse -> Sources
  ///
  /// In en, this message translates to:
  /// **'No sources installed'**
  String get browseSourcesEmptyTitle;

  /// Empty-state subtitle on Browse -> Sources
  ///
  /// In en, this message translates to:
  /// **'Install a source to discover and read novels.'**
  String get browseSourcesEmptyBody;

  /// Empty-state button that switches to the Extensions tab
  ///
  /// In en, this message translates to:
  /// **'Browse extensions'**
  String get browseSourcesEmptyCta;

  /// Section header above the installed-extensions list
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get browseInstalledSection;

  /// Tooltip on the Extensions search toggle
  ///
  /// In en, this message translates to:
  /// **'Search extensions'**
  String get browseSearchExtensions;

  /// Placeholder in the Extensions search field
  ///
  /// In en, this message translates to:
  /// **'Search installed extensions'**
  String get browseSearchExtensionsHint;

  /// Tooltip on the per-extension overflow menu
  ///
  /// In en, this message translates to:
  /// **'Manage extension'**
  String get browseManageExtension;

  /// Overflow action that hides a source without uninstalling it
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get browseExtensionDisable;

  /// Overflow action that re-enables a disabled source
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get browseExtensionEnable;

  /// Snackbar after disabling a source
  ///
  /// In en, this message translates to:
  /// **'{name} disabled'**
  String browseExtensionDisabled(String name);

  /// Title of the Settings -> Downloads screen and its row
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get settingsDownloads;

  /// Subtitle of the Settings -> Downloads row
  ///
  /// In en, this message translates to:
  /// **'Storage folder, find downloaded chapters'**
  String get settingsDownloadsSubtitle;

  /// Section header for the storage-folder picker
  ///
  /// In en, this message translates to:
  /// **'Storage folder'**
  String get downloadsLocationSection;

  /// Explains the storage folder and that files survive uninstall
  ///
  /// In en, this message translates to:
  /// **'Chapters are saved as readable text files in this folder, so you can open them anywhere. They stay there if you uninstall the app — use \"Find downloaded chapters\" to reconnect them afterwards.'**
  String get downloadsLocationNote;

  /// Explains where automatic backups are written and that a folder must be chosen
  ///
  /// In en, this message translates to:
  /// **'Backups are saved in your storage folder, alongside your chapters, so they survive uninstalling the app. On Android you need to choose that folder first.'**
  String get backupFolderNote;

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

  /// No description provided for @pluginErrorDisabled.
  ///
  /// In en, this message translates to:
  /// **'Source disabled. Re-enable it from Browse → Extensions.'**
  String get pluginErrorDisabled;

  /// Section header for reader behaviour toggles
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get readerSettingsReadingSection;

  /// No description provided for @readerSettingsKeepScreenOn.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on'**
  String get readerSettingsKeepScreenOn;

  /// No description provided for @readerSettingsKeepScreenOnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stays on while you read; sleeps after 10 minutes untouched'**
  String get readerSettingsKeepScreenOnSubtitle;

  /// Reader toggle — hide the system bars while reading
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get readerSettingsImmersive;

  /// Subtitle for the reader full-screen toggle
  ///
  /// In en, this message translates to:
  /// **'Hide the status and navigation bars too. Swipe from an edge to bring them back.'**
  String get readerSettingsImmersiveSubtitle;

  /// No description provided for @readerSettingsShowProgress.
  ///
  /// In en, this message translates to:
  /// **'Show progress'**
  String get readerSettingsShowProgress;

  /// No description provided for @readerSettingsShowProgressSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Percentage read, next to the chapter counter'**
  String get readerSettingsShowProgressSubtitle;

  /// Shown when a source fetch is refused because downloaded-only mode is enabled
  ///
  /// In en, this message translates to:
  /// **'Downloaded-only mode is on, so nothing was fetched. Turn it off in Settings to load this from the source.'**
  String get errorDownloadedOnlyMode;

  /// No description provided for @settingsGeneralSection.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get settingsGeneralSection;

  /// No description provided for @settingsIncognitoMode.
  ///
  /// In en, this message translates to:
  /// **'Incognito mode'**
  String get settingsIncognitoMode;

  /// No description provided for @settingsIncognitoModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Do not record history, read progress, or your place in a chapter'**
  String get settingsIncognitoModeSubtitle;

  /// No description provided for @settingsDownloadedOnlyMode.
  ///
  /// In en, this message translates to:
  /// **'Downloaded only'**
  String get settingsDownloadedOnlyMode;

  /// No description provided for @settingsDownloadedOnlySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hide novels with nothing saved, and never fetch from a source'**
  String get settingsDownloadedOnlySubtitle;

  /// No description provided for @settingsParallelDownloads.
  ///
  /// In en, this message translates to:
  /// **'Simultaneous sources'**
  String get settingsParallelDownloads;

  /// No description provided for @settingsParallelDownloadsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How many different sources download at once.'**
  String get settingsParallelDownloadsSubtitle;

  /// No description provided for @settingsParallelChapters.
  ///
  /// In en, this message translates to:
  /// **'Chapters at once'**
  String get settingsParallelChapters;

  /// No description provided for @settingsParallelChaptersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How many chapters download at once from the same source. Lower it if a source rate-limits you or asks for a Cloudflare check.'**
  String get settingsParallelChaptersSubtitle;

  /// No description provided for @settingsDownloadAhead.
  ///
  /// In en, this message translates to:
  /// **'Download ahead'**
  String get settingsDownloadAhead;

  /// No description provided for @settingsDownloadAheadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Queue the next chapters while you read. Off keeps downloads manual.'**
  String get settingsDownloadAheadSubtitle;

  /// No description provided for @settingsDownloadAheadOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsDownloadAheadOff;

  /// No description provided for @moreUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get moreUpcoming;

  /// No description provided for @moreUpcomingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'When your library expects its next chapters'**
  String get moreUpcomingSubtitle;

  /// No description provided for @upcomingTitle.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get upcomingTitle;

  /// No description provided for @upcomingEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled yet'**
  String get upcomingEmptyTitle;

  /// No description provided for @upcomingEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Refresh your library and Waraq will work out how often each novel updates.'**
  String get upcomingEmptyBody;

  /// No description provided for @upcomingBucketOverdue.
  ///
  /// In en, this message translates to:
  /// **'Expected already'**
  String get upcomingBucketOverdue;

  /// No description provided for @upcomingBucketToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get upcomingBucketToday;

  /// No description provided for @upcomingBucketTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get upcomingBucketTomorrow;

  /// No description provided for @upcomingBucketThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get upcomingBucketThisWeek;

  /// No description provided for @upcomingBucketLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get upcomingBucketLater;

  /// Estimated release cadence. {days} is a number.
  ///
  /// In en, this message translates to:
  /// **'About every {days} days'**
  String upcomingEveryNDays(Object days);

  /// No description provided for @upcomingEveryDay.
  ///
  /// In en, this message translates to:
  /// **'About every day'**
  String get upcomingEveryDay;

  /// No description provided for @upcomingEstimateNote.
  ///
  /// In en, this message translates to:
  /// **'Estimates come from each novel\'s own release history, so they get better as more chapters arrive.'**
  String get upcomingEstimateNote;

  /// No description provided for @aboutDebugInfo.
  ///
  /// In en, this message translates to:
  /// **'Debug info'**
  String get aboutDebugInfo;

  /// No description provided for @aboutDebugInfoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Copy your versions and installed sources for a bug report'**
  String get aboutDebugInfoSubtitle;

  /// No description provided for @aboutDebugInfoCopied.
  ///
  /// In en, this message translates to:
  /// **'Debug info copied'**
  String get aboutDebugInfoCopied;

  /// Note on the About screen: sources are third-party plugins, and the user is responsible for what they install
  ///
  /// In en, this message translates to:
  /// **'Sources are plugins written by other people. Waraq doesn\'t make, review or host them, and isn\'t affiliated with the sites they read from. Only install sources you trust — you\'re responsible for what you install.'**
  String get aboutPluginDisclaimer;

  /// No description provided for @settingsKeepReadChapters.
  ///
  /// In en, this message translates to:
  /// **'Delete read chapters'**
  String get settingsKeepReadChapters;

  /// No description provided for @settingsKeepReadChaptersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Free space by removing downloads you have finished. Bookmarked chapters are always kept.'**
  String get settingsKeepReadChaptersSubtitle;

  /// No description provided for @settingsKeepReadChaptersOff.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get settingsKeepReadChaptersOff;

  /// No description provided for @settingsKeepReadChaptersImmediate.
  ///
  /// In en, this message translates to:
  /// **'Once read'**
  String get settingsKeepReadChaptersImmediate;

  /// Keep the last N read chapters before deleting older ones. {count} is a number.
  ///
  /// In en, this message translates to:
  /// **'Keep last {count}'**
  String settingsKeepReadChaptersKeep(Object count);

  /// Marker shown where a chapter image would be, when images are turned off. A visible marker rather than nothing: an image that silently vanishes is indistinguishable from a chapter that lost its text.
  ///
  /// In en, this message translates to:
  /// **'Image hidden'**
  String get readerImageHidden;

  /// Button on a hidden-image placeholder in the reader that fetches and shows that one image, leaving the setting off
  ///
  /// In en, this message translates to:
  /// **'Show this image'**
  String get readerImageShowThis;

  /// Marker shown while a chapter image is being fetched
  ///
  /// In en, this message translates to:
  /// **'Loading image…'**
  String get readerImageLoading;

  /// Marker shown when a chapter image cannot be fetched or is refused by the URL guard
  ///
  /// In en, this message translates to:
  /// **'Image unavailable'**
  String get readerImageFailed;

  /// Download setting: save a chapter's images beside its text, in the storage folder, so they work offline
  ///
  /// In en, this message translates to:
  /// **'Include images in downloads'**
  String get settingsDownloadImages;

  /// Subtitle for the download-images setting
  ///
  /// In en, this message translates to:
  /// **'Saved beside the chapter; uses more storage on long novels'**
  String get settingsDownloadImagesSubtitle;

  /// Reader setting: draw pictures a chapter contains. Separate from the download setting because they cost different things — data now versus storage forever.
  ///
  /// In en, this message translates to:
  /// **'Show images in chapters'**
  String get settingsReaderShowImages;

  /// Subtitle for the show-images reader setting
  ///
  /// In en, this message translates to:
  /// **'Novels sometimes include maps or illustrations'**
  String get settingsReaderShowImagesSubtitle;

  /// Reader setting: show the time and battery level at the foot of the page in full screen
  ///
  /// In en, this message translates to:
  /// **'Clock and battery'**
  String get readerSettingsClockBattery;

  /// Subtitle for the clock-and-battery reader setting
  ///
  /// In en, this message translates to:
  /// **'In full screen, show the time and battery level'**
  String get readerSettingsClockBatterySubtitle;

  /// Reader setting: draw Arabic text without its short-vowel marks (harakat / tashkeel)
  ///
  /// In en, this message translates to:
  /// **'Hide harakat'**
  String get readerSettingsHideHarakat;

  /// Subtitle for the hide-harakat reader setting
  ///
  /// In en, this message translates to:
  /// **'Show Arabic text without diacritics'**
  String get readerSettingsHideHarakatSubtitle;

  /// Shown when Cloudflare REFUSES the request (rate limit / ban) rather than challenging it. Says explicitly that there is nothing to solve, because the challenge path offers a WebView and users try to find one.
  ///
  /// In en, this message translates to:
  /// **'This source has temporarily blocked you — too many requests. Wait a while before trying again; there is no captcha to solve for this one.'**
  String get errorCloudflareBlocked;

  /// Shown when stored plugin code no longer matches what was installed
  ///
  /// In en, this message translates to:
  /// **'This source\'s code has changed since you installed it, so it was not run. Reinstall it from Browse to approve the new version.'**
  String get errorUntrustedPlugin;

  /// No description provided for @settingsRevokePluginTrust.
  ///
  /// In en, this message translates to:
  /// **'Revoke source approvals'**
  String get settingsRevokePluginTrust;

  /// No description provided for @settingsRevokePluginTrustSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Every installed source must be reinstalled before it runs again'**
  String get settingsRevokePluginTrustSubtitle;

  /// No description provided for @settingsRevokePluginTrustDone.
  ///
  /// In en, this message translates to:
  /// **'Source approvals revoked'**
  String get settingsRevokePluginTrustDone;

  /// No description provided for @settingsSecuritySection.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsSecuritySection;

  /// No description provided for @moreStats.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get moreStats;

  /// No description provided for @moreStatsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What you have read and how much is saved'**
  String get moreStatsSubtitle;

  /// No description provided for @statsTitle.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statsTitle;

  /// No description provided for @statsLibrarySection.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get statsLibrarySection;

  /// No description provided for @statsReadingSection.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get statsReadingSection;

  /// No description provided for @statsStorageSection.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get statsStorageSection;

  /// No description provided for @statsNovels.
  ///
  /// In en, this message translates to:
  /// **'Novels'**
  String get statsNovels;

  /// No description provided for @statsSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get statsSources;

  /// No description provided for @statsChapters.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get statsChapters;

  /// No description provided for @statsChaptersRead.
  ///
  /// In en, this message translates to:
  /// **'Chapters read'**
  String get statsChaptersRead;

  /// No description provided for @statsCompleted.
  ///
  /// In en, this message translates to:
  /// **'Finished novels'**
  String get statsCompleted;

  /// No description provided for @statsTimeRead.
  ///
  /// In en, this message translates to:
  /// **'Time spent reading'**
  String get statsTimeRead;

  /// No description provided for @statsDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded chapters'**
  String get statsDownloaded;

  /// No description provided for @statsNoReadingTime.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get statsNoReadingTime;

  /// Duration. {hours} and {minutes} are numbers.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m'**
  String statsHoursMinutes(Object hours, Object minutes);

  /// Duration under an hour. {minutes} is a number.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m'**
  String statsMinutes(Object minutes);

  /// No description provided for @libraryFilterDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get libraryFilterDownloaded;

  /// No description provided for @libraryFilterStarted.
  ///
  /// In en, this message translates to:
  /// **'Started'**
  String get libraryFilterStarted;

  /// No description provided for @libraryFilterBookmarked.
  ///
  /// In en, this message translates to:
  /// **'Bookmarked'**
  String get libraryFilterBookmarked;

  /// No description provided for @libraryFilterTriHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to include, tap again to exclude'**
  String get libraryFilterTriHint;

  /// No description provided for @settingsSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsSecurity;

  /// No description provided for @settingsSecuritySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Lock the app and hide it from screenshots'**
  String get settingsSecuritySubtitle;

  /// No description provided for @settingsAppLock.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get settingsAppLock;

  /// No description provided for @settingsAppLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Require your fingerprint, face, or device PIN to open Waraq'**
  String get settingsAppLockSubtitle;

  /// No description provided for @settingsAppLockUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Set up a screen lock on your device first'**
  String get settingsAppLockUnavailable;

  /// No description provided for @settingsAppLockNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get settingsAppLockNever;

  /// No description provided for @settingsAppLockImmediately.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get settingsAppLockImmediately;

  /// No description provided for @settingsAppLockOneMinute.
  ///
  /// In en, this message translates to:
  /// **'After 1 minute'**
  String get settingsAppLockOneMinute;

  /// No description provided for @settingsAppLockFiveMinutes.
  ///
  /// In en, this message translates to:
  /// **'After 5 minutes'**
  String get settingsAppLockFiveMinutes;

  /// No description provided for @settingsSecureScreen.
  ///
  /// In en, this message translates to:
  /// **'Hide from screenshots'**
  String get settingsSecureScreen;

  /// No description provided for @settingsSecureScreenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Blocks screenshots, screen recording, and the app switcher preview'**
  String get settingsSecureScreenSubtitle;

  /// No description provided for @appLockPrompt.
  ///
  /// In en, this message translates to:
  /// **'Unlock Waraq'**
  String get appLockPrompt;

  /// No description provided for @appLockLocked.
  ///
  /// In en, this message translates to:
  /// **'Waraq is locked'**
  String get appLockLocked;

  /// No description provided for @appLockUnlockAction.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get appLockUnlockAction;

  /// No description provided for @statsStorageUsed.
  ///
  /// In en, this message translates to:
  /// **'Space used'**
  String get statsStorageUsed;

  /// Size in bytes. {bytes} is a number.
  ///
  /// In en, this message translates to:
  /// **'{bytes} B'**
  String statsBytes(Object bytes);

  /// Size in kilobytes. {size} is a formatted number.
  ///
  /// In en, this message translates to:
  /// **'{size} KB'**
  String statsKilobytes(Object size);

  /// Size in megabytes. {size} is a formatted number.
  ///
  /// In en, this message translates to:
  /// **'{size} MB'**
  String statsMegabytes(Object size);

  /// Size in gigabytes. {size} is a formatted number.
  ///
  /// In en, this message translates to:
  /// **'{size} GB'**
  String statsGigabytes(Object size);

  /// No description provided for @settingsHideInLibrary.
  ///
  /// In en, this message translates to:
  /// **'Hide novels already in your library'**
  String get settingsHideInLibrary;

  /// No description provided for @settingsHideInLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse and search results only show what you have not added yet'**
  String get settingsHideInLibrarySubtitle;

  /// No description provided for @globalSearchAllInLibrary.
  ///
  /// In en, this message translates to:
  /// **'All results are already in your library'**
  String get globalSearchAllInLibrary;

  /// Part of the reindex snackbar: how many download records were dropped because the file was gone. {count} is a number.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 chapter was no longer on disk} other{{count} chapters were no longer on disk}}'**
  String downloadsReindexRemoved(num count);

  /// No description provided for @downloadsReindexNothing.
  ///
  /// In en, this message translates to:
  /// **'Everything already matches'**
  String get downloadsReindexNothing;

  /// Part of the reindex snackbar: duplicate chapter files cleaned up. {count} is a number.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 duplicate file removed} other{{count} duplicate files removed}}'**
  String downloadsReindexDuplicates(num count);

  /// No description provided for @settingsAutoCheck.
  ///
  /// In en, this message translates to:
  /// **'Check downloads folder'**
  String get settingsAutoCheck;

  /// No description provided for @settingsAutoCheckSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notice chapters you added or deleted outside the app'**
  String get settingsAutoCheckSubtitle;

  /// No description provided for @settingsAutoCheckNever.
  ///
  /// In en, this message translates to:
  /// **'Only when I ask'**
  String get settingsAutoCheckNever;

  /// No description provided for @settingsAutoCheckLaunch.
  ///
  /// In en, this message translates to:
  /// **'Every launch'**
  String get settingsAutoCheckLaunch;

  /// No description provided for @settingsAutoCheckHourly.
  ///
  /// In en, this message translates to:
  /// **'Hourly'**
  String get settingsAutoCheckHourly;

  /// No description provided for @settingsAutoCheckDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get settingsAutoCheckDaily;

  /// No description provided for @settingsStorageSection.
  ///
  /// In en, this message translates to:
  /// **'Cache and cookies'**
  String get settingsStorageSection;

  /// No description provided for @settingsClearCookies.
  ///
  /// In en, this message translates to:
  /// **'Clear cookies'**
  String get settingsClearCookies;

  /// No description provided for @settingsClearCookiesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Signs you out of every source. Try this when a source starts failing for no clear reason.'**
  String get settingsClearCookiesSubtitle;

  /// No description provided for @settingsClearWebView.
  ///
  /// In en, this message translates to:
  /// **'Clear browser data'**
  String get settingsClearWebView;

  /// No description provided for @settingsClearWebViewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The in-app browser keeps its own cookies and cache, separate from the above'**
  String get settingsClearWebViewSubtitle;

  /// Settings row that drops every cache the app can rebuild by itself (currently cached images)
  ///
  /// In en, this message translates to:
  /// **'Clear cache'**
  String get settingsClearCache;

  /// Subtitle for the clear-cache row, naming what is dropped and what is kept
  ///
  /// In en, this message translates to:
  /// **'Frees space by dropping cached images. Downloads, library, history and sign-ins are kept.'**
  String get settingsClearCacheSubtitle;

  /// No description provided for @settingsCleared.
  ///
  /// In en, this message translates to:
  /// **'Cleared'**
  String get settingsCleared;

  /// No description provided for @settingsClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t clear that.'**
  String get settingsClearFailed;

  /// No description provided for @moreSectionLibrary.
  ///
  /// In en, this message translates to:
  /// **'Your reading'**
  String get moreSectionLibrary;

  /// No description provided for @moreSectionApp.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get moreSectionApp;

  /// No description provided for @moreSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Appearance, reader, downloads, security'**
  String get moreSettingsSubtitle;

  /// No description provided for @bannerDownloadedOnly.
  ///
  /// In en, this message translates to:
  /// **'Downloaded only'**
  String get bannerDownloadedOnly;

  /// No description provided for @bannerIncognito.
  ///
  /// In en, this message translates to:
  /// **'Incognito'**
  String get bannerIncognito;

  /// No description provided for @bannerReindexing.
  ///
  /// In en, this message translates to:
  /// **'Checking downloads folder…'**
  String get bannerReindexing;

  /// Part of the reindex snackbar: novels rebuilt from a chapters folder. {count} is a number.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 novel restored from files} other{{count} novels restored from files}}'**
  String downloadsReindexImported(num count);

  /// No description provided for @localSourceName.
  ///
  /// In en, this message translates to:
  /// **'My files'**
  String get localSourceName;

  /// No description provided for @settingsLocalScan.
  ///
  /// In en, this message translates to:
  /// **'Import my own novels'**
  String get settingsLocalScan;

  /// No description provided for @settingsLocalScanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Put a folder of .txt chapters in the local folder and it appears in your library'**
  String get settingsLocalScanSubtitle;

  /// Snackbar after scanning the local folder. {count} is a number.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No novels found in the local folder} one{Imported 1 novel} other{Imported {count} novels}}'**
  String settingsLocalScanDone(num count);

  /// No description provided for @browseOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get browseOnThisDevice;

  /// No description provided for @browseMyFiles.
  ///
  /// In en, this message translates to:
  /// **'My files'**
  String get browseMyFiles;

  /// No description provided for @browseMyFilesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Read your own chapters — no extension needed'**
  String get browseMyFilesEmpty;

  /// Subtitle on the My files row. Both placeholders are numbers.
  ///
  /// In en, this message translates to:
  /// **'{novels, plural, one{1 novel} other{{novels} novels}} · {chapters, plural, one{1 chapter} other{{chapters} chapters}}'**
  String browseMyFilesCount(num chapters, num novels);

  /// No description provided for @localSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'My files'**
  String get localSourceTitle;

  /// No description provided for @localSourceHowTo.
  ///
  /// In en, this message translates to:
  /// **'How to add novels'**
  String get localSourceHowTo;

  /// No description provided for @localSourceHowToBody.
  ///
  /// In en, this message translates to:
  /// **'In your storage folder, make a folder called local. Inside it, one folder per novel — its name becomes the title. Put the chapters in as .txt files; they read in name order, so number them.'**
  String get localSourceHowToBody;

  /// No description provided for @localSourceOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional: a cover.jpg for the artwork, and a details.json for author, description and genres.'**
  String get localSourceOptional;

  /// No description provided for @localSourceImport.
  ///
  /// In en, this message translates to:
  /// **'Check for new files'**
  String get localSourceImport;

  /// No description provided for @localSourceEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No novels yet'**
  String get localSourceEmptyTitle;

  /// Header above the list of installed extensions that have a newer version in a repo.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get extensionUpdatesSection;

  /// Button that updates every extension with a pending update.
  ///
  /// In en, this message translates to:
  /// **'Update all'**
  String get extensionUpdatesUpdateAll;

  /// Snackbar after Update all succeeds for every extension.
  ///
  /// In en, this message translates to:
  /// **'Updated {count} extensions.'**
  String extensionUpdatesDone(int count);

  /// Snackbar after Update all when at least one extension failed.
  ///
  /// In en, this message translates to:
  /// **'Updated {done} of {total} — some failed.'**
  String extensionUpdatesPartial(int done, int total);

  /// Empty state when the installed-extension search matches nothing.
  ///
  /// In en, this message translates to:
  /// **'No extensions match “{query}”.'**
  String browseExtensionsNoMatch(String query);

  /// Badge on a source that failed for every library novel on the last refresh.
  ///
  /// In en, this message translates to:
  /// **'Not responding'**
  String get sourceNotResponding;

  /// Explanatory text at the top of Browse > Migrate.
  ///
  /// In en, this message translates to:
  /// **'Moving a novel to another source keeps its place in your library — chapters you’ve read, bookmarks and categories all come across. Pick the source you’re moving away from.'**
  String get migrateLeadIn;

  /// Section header above the source list on Browse > Migrate.
  ///
  /// In en, this message translates to:
  /// **'Sources in your library'**
  String get migrateSourcesInLibrary;

  /// Sub-header above the nav container shape picker.
  ///
  /// In en, this message translates to:
  /// **'Navigation style'**
  String get settingsNavStyle;

  /// Nav style: full-width bar attached to the bottom edge.
  ///
  /// In en, this message translates to:
  /// **'Anchored'**
  String get navStyleAnchored;

  /// Explains the anchored nav style.
  ///
  /// In en, this message translates to:
  /// **'Full width, resting on the bottom edge'**
  String get navStyleAnchoredSubtitle;

  /// Nav style: inset floating pill.
  ///
  /// In en, this message translates to:
  /// **'Floating'**
  String get navStyleFloating;

  /// Explains the floating nav style.
  ///
  /// In en, this message translates to:
  /// **'A pill hovering above the page'**
  String get navStyleFloatingSubtitle;

  /// Sub-header above the nav label-density picker.
  ///
  /// In en, this message translates to:
  /// **'Navigation labels'**
  String get settingsNavLabels;

  /// Label mode: every destination named.
  ///
  /// In en, this message translates to:
  /// **'All tabs'**
  String get navLabelsAll;

  /// Label mode: only the current destination named.
  ///
  /// In en, this message translates to:
  /// **'Selected tab only'**
  String get navLabelsSelected;

  /// Nav label option: the active destination becomes a pill holding its icon and name on one line, the rest are glyphs. Placement is folded into this list rather than offered as a separate setting because naming every tab AND placing labels beside icons cannot fit five tabs on a phone.
  ///
  /// In en, this message translates to:
  /// **'Beside the icon, active tab only'**
  String get navLabelsBeside;

  /// Label mode: icons only.
  ///
  /// In en, this message translates to:
  /// **'No labels'**
  String get navLabelsNone;

  /// Sub-header above the show/hide tab switches.
  ///
  /// In en, this message translates to:
  /// **'Navigation tabs'**
  String get settingsNavTabs;

  /// Switch that shows or hides the Updates tab.
  ///
  /// In en, this message translates to:
  /// **'Show Updates'**
  String get settingsNavShowUpdates;

  /// Switch that shows or hides the History tab.
  ///
  /// In en, this message translates to:
  /// **'Show History'**
  String get settingsNavShowHistory;

  /// Reassurance that hiding a tab does not lose the screen.
  ///
  /// In en, this message translates to:
  /// **'Hidden tabs stay reachable from More.'**
  String get settingsNavTabsHint;

  /// Tooltip on the app-bar icon that opens extension repositories.
  ///
  /// In en, this message translates to:
  /// **'Extension repositories'**
  String get browseManageRepos;

  /// Settings row that opens extension repositories.
  ///
  /// In en, this message translates to:
  /// **'Extension repositories'**
  String get settingsExtensionRepos;

  /// Subtitle for the extension repositories settings row.
  ///
  /// In en, this message translates to:
  /// **'Where extensions are installed from'**
  String get settingsExtensionReposSubtitle;

  /// Heading on the first-run setup screen.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Waraq'**
  String get onboardingWelcomeTitle;

  /// Subtitle on the first-run setup screen.
  ///
  /// In en, this message translates to:
  /// **'A reader for web novels, with sources you choose. Four short steps and you\'re reading.'**
  String get onboardingWelcomeBody;

  /// Advances to the next setup step.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// Returns to the previous setup step.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get onboardingBack;

  /// Completes first-run setup and opens the app.
  ///
  /// In en, this message translates to:
  /// **'Start reading'**
  String get onboardingFinish;

  /// Progress readout, e.g. Step 2 of 4.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String onboardingStepOf(int current, int total);

  /// Heading of the language step.
  ///
  /// In en, this message translates to:
  /// **'Choose your language'**
  String get onboardingLanguageTitle;

  /// Explains what the language choice affects.
  ///
  /// In en, this message translates to:
  /// **'This changes the app, not the novels you read. Arabic lays the whole interface out right-to-left.'**
  String get onboardingLanguageBody;

  /// Heading of the theme step.
  ///
  /// In en, this message translates to:
  /// **'Pick a look'**
  String get onboardingThemeTitle;

  /// Explains that the theme can be changed later.
  ///
  /// In en, this message translates to:
  /// **'You can change this any time in Settings, along with separate colours for the reader itself.'**
  String get onboardingThemeBody;

  /// Heading of the storage step.
  ///
  /// In en, this message translates to:
  /// **'Choose where files go'**
  String get onboardingStorageTitle;

  /// Explains the folder grant on Android.
  ///
  /// In en, this message translates to:
  /// **'Downloaded chapters, backups and any novels you add yourself live in a folder you pick. Android asks you to grant access to it — Waraq cannot read or write anywhere else.'**
  String get onboardingStorageBodyAndroid;

  /// Explains the default folder off Android.
  ///
  /// In en, this message translates to:
  /// **'Downloaded chapters, backups and novels you add yourself live here. You can move this later in Settings.'**
  String get onboardingStorageBodyDesktop;

  /// Opens the system folder picker.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get onboardingStorageChoose;

  /// Opens the folder picker when one is already set.
  ///
  /// In en, this message translates to:
  /// **'Change folder'**
  String get onboardingStorageChange;

  /// Confirmation that a folder is now set.
  ///
  /// In en, this message translates to:
  /// **'Folder set'**
  String get onboardingStorageChosen;

  /// Proceeds without choosing a folder.
  ///
  /// In en, this message translates to:
  /// **'Set this up later'**
  String get onboardingStorageSkip;

  /// Names what stops working if the folder step is skipped.
  ///
  /// In en, this message translates to:
  /// **'Downloads, backups and your own files stay unavailable until you choose a folder.'**
  String get onboardingStorageSkipNote;

  /// Error when no folder picker is available.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the folder picker on this device.'**
  String get onboardingStorageFailed;

  /// Heading of the sources step.
  ///
  /// In en, this message translates to:
  /// **'Add a source'**
  String get onboardingSourcesTitle;

  /// Explains that sources come from repositories.
  ///
  /// In en, this message translates to:
  /// **'Waraq ships with no sources. Extensions come from repositories — a link to a list someone maintains. Add one now, or restore a backup that already has yours.'**
  String get onboardingSourcesBody;

  /// Opens the add-repository dialog.
  ///
  /// In en, this message translates to:
  /// **'Add a repository'**
  String get onboardingSourcesAddRepo;

  /// Opens backup restore.
  ///
  /// In en, this message translates to:
  /// **'Restore a backup'**
  String get onboardingSourcesRestore;

  /// Reassurance that the sources step is optional.
  ///
  /// In en, this message translates to:
  /// **'You can do either of these later from Browse or Settings.'**
  String get onboardingSourcesLater;

  /// Settings row that replays first-run setup.
  ///
  /// In en, this message translates to:
  /// **'Run first-time setup again'**
  String get settingsRunSetupAgain;

  /// Subtitle for the replay-setup row.
  ///
  /// In en, this message translates to:
  /// **'Language, theme, folder and sources'**
  String get settingsRunSetupAgainSubtitle;

  /// Heading of the Android setup step that asks to allow installing Waraq's own updates.
  ///
  /// In en, this message translates to:
  /// **'Updates from inside Waraq'**
  String get onboardingAppUpdatesTitle;

  /// Explains the install permission.
  ///
  /// In en, this message translates to:
  /// **'To install its own new versions, Waraq needs Android\'s permission to install apps. Allow it once here.'**
  String get onboardingAppUpdatesBody;

  /// Heading of the card listing how app updates work.
  ///
  /// In en, this message translates to:
  /// **'How updates work'**
  String get onboardingAppUpdatesWhatFor;

  /// How app updates arrive.
  ///
  /// In en, this message translates to:
  /// **'New versions download inside Waraq, from its GitHub releases'**
  String get onboardingAppUpdatesDownload;

  /// Why app updates are safe.
  ///
  /// In en, this message translates to:
  /// **'Only versions signed by Waraq\'s developer are installed'**
  String get onboardingAppUpdatesSigned;

  /// Opens Android's Install unknown apps page for Waraq.
  ///
  /// In en, this message translates to:
  /// **'Allow installs'**
  String get onboardingAppUpdatesAllow;

  /// Shown once the install permission is allowed.
  ///
  /// In en, this message translates to:
  /// **'Waraq can install its updates'**
  String get onboardingAppUpdatesGranted;

  /// Shown after returning from Android's page without allowing.
  ///
  /// In en, this message translates to:
  /// **'Not allowed yet. Waraq will ask again when an update is ready.'**
  String get onboardingAppUpdatesDenied;

  /// Shown when this install can't update itself.
  ///
  /// In en, this message translates to:
  /// **'This copy of Waraq can\'t install its own updates; it will open the download page instead.'**
  String get onboardingAppUpdatesUnavailable;

  /// Heading of the notifications setup step.
  ///
  /// In en, this message translates to:
  /// **'Stay notified'**
  String get onboardingNotificationsTitle;

  /// Explains what notifications are used for.
  ///
  /// In en, this message translates to:
  /// **'Waraq can tell you when new chapters arrive for novels in your library, and when downloads finish. Nothing else.'**
  String get onboardingNotificationsBody;

  /// Requests the OS notification permission.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications'**
  String get onboardingNotificationsAllow;

  /// Shown once the permission is granted.
  ///
  /// In en, this message translates to:
  /// **'Notifications allowed'**
  String get onboardingNotificationsGranted;

  /// Shown when the permission was declined.
  ///
  /// In en, this message translates to:
  /// **'Not allowed — you can turn these on later in Android settings.'**
  String get onboardingNotificationsDenied;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'What you\'ll get'**
  String get onboardingNotificationsWhatFor;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'New chapters in your library'**
  String get onboardingNotificationsNewChapters;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Update and download progress'**
  String get onboardingNotificationsProgress;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'No thanks'**
  String get onboardingNotificationsSkip;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Updates & notifications'**
  String get settingsNotifications;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Library updates, new chapters, background checks'**
  String get settingsNotificationsSubtitle;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Notifications are turned off for Waraq in Android settings.'**
  String get settingsNotificationsBlocked;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'New chapters'**
  String get settingsNotifyNewChapters;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'When a library novel gains chapters'**
  String get settingsNotifyNewChaptersSubtitle;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get settingsNotifyDownloads;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'When downloads finish or fail'**
  String get settingsNotifyDownloadsSubtitle;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Check library automatically'**
  String get settingsAutoUpdate;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'How often Waraq looks for new chapters'**
  String get settingsAutoUpdateSubtitle;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get autoUpdateNever;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Every 12 hours'**
  String get autoUpdateEvery12h;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get autoUpdateDaily;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Every 2 days'**
  String get autoUpdateEvery2Days;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get autoUpdateWeekly;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Only when'**
  String get settingsAutoUpdateRestrictions;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'On Wi-Fi'**
  String get settingsAutoUpdateWifi;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Never check over mobile data'**
  String get settingsAutoUpdateWifiSubtitle;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Charging'**
  String get settingsAutoUpdateCharging;

  /// Notifications and background-update setting.
  ///
  /// In en, this message translates to:
  /// **'Wait until the device is plugged in'**
  String get settingsAutoUpdateChargingSubtitle;

  /// Explains that the OS controls background timing.
  ///
  /// In en, this message translates to:
  /// **'Android decides exactly when a background check runs, so it may be later than the interval you pick.'**
  String get settingsAutoUpdateNote;

  /// Settings row that removes non-library novels.
  ///
  /// In en, this message translates to:
  /// **'Clean up database'**
  String get settingsCleanupDatabase;

  /// Explains what the cleanup removes.
  ///
  /// In en, this message translates to:
  /// **'Remove novels you only browsed'**
  String get settingsCleanupDatabaseSubtitle;

  /// Shown when there is nothing to remove.
  ///
  /// In en, this message translates to:
  /// **'Nothing to clean up.'**
  String get settingsCleanupNothing;

  /// Confirmation before a destructive cleanup.
  ///
  /// In en, this message translates to:
  /// **'Remove {novels} novels and {chapters} saved chapters? Anything you\'ve read, downloaded or have history for is kept.'**
  String settingsCleanupConfirm(int novels, int chapters);

  /// Result snackbar after a cleanup.
  ///
  /// In en, this message translates to:
  /// **'Removed {novels} novels.'**
  String settingsCleanupDone(int novels);

  /// Android notification channel name, shown in system settings
  ///
  /// In en, this message translates to:
  /// **'New chapters'**
  String get notificationChannelNewChapters;

  /// Android notification channel description, shown in system settings
  ///
  /// In en, this message translates to:
  /// **'Chapters found for novels in your library.'**
  String get notificationChannelNewChaptersDescription;

  /// Android notification channel name for the library-check progress bar
  ///
  /// In en, this message translates to:
  /// **'Checking for updates'**
  String get notificationChannelProgress;

  /// Android notification channel description for the library-check progress bar
  ///
  /// In en, this message translates to:
  /// **'The progress bar shown while your library is checked.'**
  String get notificationChannelProgressDescription;

  /// Android notification channel name for download results
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get notificationChannelDownloads;

  /// Android notification channel description for download results
  ///
  /// In en, this message translates to:
  /// **'Download completion and failures.'**
  String get notificationChannelDownloadsDescription;

  /// Title of the notification that summarises a library check's new chapters
  ///
  /// In en, this message translates to:
  /// **'New chapters'**
  String get notificationNewChaptersTitle;

  /// Last line of a novel's new-chapters notification when more chapters were found than are listed
  ///
  /// In en, this message translates to:
  /// **'+ {count} more'**
  String notificationMoreChapters(int count);

  /// Chapter count inside notificationNewChaptersSummary
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 chapter} other{{count} chapters}}'**
  String notificationChapterCount(int count);

  /// Novel count inside notificationNewChaptersSummary
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 novel} other{{count} novels}}'**
  String notificationNovelCount(int count);

  /// Body of the new-chapters summary notification, e.g. '12 chapters in 3 novels'
  ///
  /// In en, this message translates to:
  /// **'{chapters} in {novels}'**
  String notificationNewChaptersSummary(String chapters, String novels);

  /// Title of the notification posted when a library check could not reach some sources
  ///
  /// In en, this message translates to:
  /// **'Some sources didn\'t respond'**
  String get notificationSweepFailedTitle;

  /// Body of the notification posted when a library check could not reach some sources
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 novel could not be checked} other{{count} novels could not be checked}}'**
  String notificationSweepFailedBody(int count);

  /// Title of the in-place download progress notification
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get notificationDownloading;

  /// Title of the notification posted when a download run finishes cleanly
  ///
  /// In en, this message translates to:
  /// **'Downloads finished'**
  String get notificationDownloadsFinished;

  /// Title of the notification posted when a download run finishes with failures
  ///
  /// In en, this message translates to:
  /// **'Downloads finished with errors'**
  String get notificationDownloadsFinishedWithErrors;

  /// Body of the notification posted when a download run finishes cleanly
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 chapter downloaded} other{{count} chapters downloaded}}'**
  String notificationDownloadsDoneBody(int count);

  /// Body of the notification posted when a download run finishes with failures
  ///
  /// In en, this message translates to:
  /// **'{completed} downloaded, {failed} failed'**
  String notificationDownloadsPartialBody(int completed, int failed);

  /// Title of the progress notification while a library update the user started runs. {done} novels finished of {total}.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates ({done}/{total})'**
  String libraryUpdateProgressTitle(int done, int total);

  /// In-app line under the Updates app bar while an update runs.
  ///
  /// In en, this message translates to:
  /// **'Checking {done} of {total}'**
  String libraryUpdateProgress(int done, int total);

  /// In-app line while an update is starting and does not know its size yet.
  ///
  /// In en, this message translates to:
  /// **'Getting ready…'**
  String get libraryUpdateStarting;

  /// Snackbar when the user starts a library update.
  ///
  /// In en, this message translates to:
  /// **'Checking your library for new chapters'**
  String get libraryUpdateStarted;

  /// Snackbar when the user pulls to refresh one library category.
  ///
  /// In en, this message translates to:
  /// **'Checking this category for new chapters'**
  String get libraryUpdateCategoryStarted;

  /// Snackbar when the user starts an update while one is running (here or in the background).
  ///
  /// In en, this message translates to:
  /// **'An update is already running'**
  String get libraryUpdateAlreadyRunning;

  /// Snackbar when the user starts an update with downloaded-only mode on.
  ///
  /// In en, this message translates to:
  /// **'Downloaded-only mode is on, so the library can\'t be checked.'**
  String get libraryUpdateDownloadedOnly;

  /// Snackbar when an update could not start at all.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t start the update.'**
  String get libraryUpdateStartFailed;

  /// Tooltip of the stop button shown while an update runs.
  ///
  /// In en, this message translates to:
  /// **'Stop checking'**
  String get libraryUpdateCancel;

  /// In-app line after the user asked a running update to stop.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get libraryUpdateCancelling;

  /// Action on the Updates banner that opens the update errors screen.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get updatesViewErrors;

  /// Title of the screen listing novels the last library update could not check.
  ///
  /// In en, this message translates to:
  /// **'Update errors'**
  String get updateErrorsTitle;

  /// Button on the update errors screen that re-checks just the failed novels.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get updateErrorsCheckAgain;

  /// Empty state title of the update errors screen.
  ///
  /// In en, this message translates to:
  /// **'No errors'**
  String get updateErrorsEmptyTitle;

  /// Empty state body of the update errors screen.
  ///
  /// In en, this message translates to:
  /// **'The last update checked every novel it tried.'**
  String get updateErrorsEmptyBody;

  /// Error state of the update errors screen.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the errors.'**
  String get updateErrorsLoadFailed;

  /// Group heading: novels that failed for lack of a connection.
  ///
  /// In en, this message translates to:
  /// **'No internet connection'**
  String get updateErrorKindConnection;

  /// Group heading: novels whose site asked for a Cloudflare check. Short: it is shown upper-cased as a section heading.
  ///
  /// In en, this message translates to:
  /// **'Security check needed'**
  String get updateErrorKindCloudflareChallenge;

  /// Group heading: novels whose site refused outright. Short: it is shown upper-cased as a section heading.
  ///
  /// In en, this message translates to:
  /// **'Blocked by the site'**
  String get updateErrorKindCloudflareBlocked;

  /// Group heading: novels whose source is no longer installed.
  ///
  /// In en, this message translates to:
  /// **'Source not installed'**
  String get updateErrorKindSourceMissing;

  /// Group heading: novels whose source the user disabled.
  ///
  /// In en, this message translates to:
  /// **'Source disabled'**
  String get updateErrorKindSourceDisabled;

  /// Group heading: the source's stored code no longer matches what was installed.
  ///
  /// In en, this message translates to:
  /// **'Source needs reinstalling'**
  String get updateErrorKindSourceUntrusted;

  /// Group heading: novels whose source timed out. Short: it is shown upper-cased as a section heading.
  ///
  /// In en, this message translates to:
  /// **'Timed out'**
  String get updateErrorKindTimeout;

  /// Group heading: novels whose source returned its own error (its message is shown under each). Short: it is shown upper-cased as a section heading.
  ///
  /// In en, this message translates to:
  /// **'Source error'**
  String get updateErrorKindSource;

  /// Group heading: any other failure. Short: it is shown upper-cased as a section heading.
  ///
  /// In en, this message translates to:
  /// **'Other errors'**
  String get updateErrorKindOther;

  /// Settings section for what any library update (manual or automatic) checks.
  ///
  /// In en, this message translates to:
  /// **'Library update'**
  String get settingsLibraryUpdate;

  /// Note under the library-update settings.
  ///
  /// In en, this message translates to:
  /// **'These apply to every update, whether you start it or it runs on schedule.'**
  String get settingsSmartUpdateNote;

  /// Smart update rule.
  ///
  /// In en, this message translates to:
  /// **'Skip novels with unread chapters'**
  String get settingsSmartSkipUnread;

  /// Smart update rule.
  ///
  /// In en, this message translates to:
  /// **'Skip novels you haven\'t started'**
  String get settingsSmartSkipNotStarted;

  /// Smart update rule.
  ///
  /// In en, this message translates to:
  /// **'Skip completed novels'**
  String get settingsSmartSkipCompleted;

  /// Smart update rule title.
  ///
  /// In en, this message translates to:
  /// **'Predict the next release'**
  String get settingsSmartSkipNotDue;

  /// Smart update rule subtitle.
  ///
  /// In en, this message translates to:
  /// **'Skip novels not expected to have a new chapter yet'**
  String get settingsSmartSkipNotDueSubtitle;

  /// Subtitle of a categories row when nothing is included or excluded.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get categoryScopeAll;

  /// Subtitle of a categories row; counts of included and excluded categories.
  ///
  /// In en, this message translates to:
  /// **'Included: {included} · Excluded: {excluded}'**
  String categoryScopeSummary(int included, int excluded);

  /// Title of the include/exclude sheet for library updates.
  ///
  /// In en, this message translates to:
  /// **'Categories to update'**
  String get categoryScopeUpdateTitle;

  /// Title of the include/exclude sheet for downloading new chapters.
  ///
  /// In en, this message translates to:
  /// **'Categories to download'**
  String get categoryScopeDownloadTitle;

  /// Explanation at the top of the include/exclude category sheet.
  ///
  /// In en, this message translates to:
  /// **'Tap to include, again to exclude. A novel in an excluded category is left out even if it is also in an included one. Include nothing to cover every category.'**
  String get categoryScopeHint;

  /// The pseudo-category for library novels that are in no category.
  ///
  /// In en, this message translates to:
  /// **'Uncategorized'**
  String get categoryUncategorized;

  /// Downloads setting: queue chapters a library update finds.
  ///
  /// In en, this message translates to:
  /// **'Download new chapters'**
  String get settingsDownloadNewChapters;

  /// Subtitle of the download-new-chapters switch.
  ///
  /// In en, this message translates to:
  /// **'Chapters a library update finds are downloaded too'**
  String get settingsDownloadNewChaptersSubtitle;

  /// Section heading for the notification switches on the Updates & notifications screen.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotificationsSection;

  /// Hint under the security-check group of the update errors screen.
  ///
  /// In en, this message translates to:
  /// **'Open the novel and pass the check in the app\'s browser, then check again.'**
  String get updateErrorHintCloudflareChallenge;

  /// Hint under the source-not-installed group.
  ///
  /// In en, this message translates to:
  /// **'Install it again from Browse › Extensions.'**
  String get updateErrorHintSourceMissing;

  /// Hint under the source-disabled group.
  ///
  /// In en, this message translates to:
  /// **'Turn it back on in Browse › Extensions.'**
  String get updateErrorHintSourceDisabled;

  /// Hint under the source-needs-reinstalling group.
  ///
  /// In en, this message translates to:
  /// **'Reinstall it from Browse › Extensions.'**
  String get updateErrorHintSourceUntrusted;

  /// Tooltip of the Updates refresh button when no update is running.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get updatesCheckNow;

  /// Snackbar when a chapter action on Updates (mark read, bookmark, download) fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t do that — try again.'**
  String get updatesActionFailed;

  /// Screen-reader value of a tri-state row that is included.
  ///
  /// In en, this message translates to:
  /// **'Included'**
  String get triStateIncluded;

  /// Screen-reader value of a tri-state row that is excluded.
  ///
  /// In en, this message translates to:
  /// **'Excluded'**
  String get triStateExcluded;

  /// Screen-reader value of a tri-state row that is neither included nor excluded.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get triStateIgnored;

  /// Snackbar when a library update the user started stopped part-way because of an error (not one novel failing).
  ///
  /// In en, this message translates to:
  /// **'The update stopped because of an error.'**
  String get libraryUpdateCrashed;

  /// Snackbar when a library update had nothing to check because smart update skipped every novel (e.g. they all have unread chapters).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Nothing to check: smart update skipped 1 novel} other{Nothing to check: smart update skipped {count} novels}}'**
  String libraryUpdateAllSkipped(int count);

  /// Button on the Updates failures banner: hides it until a different novel fails.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get updatesDismissErrors;

  /// Subtitle on the migrate target list for the novels' own source, used when a site moved its pages.
  ///
  /// In en, this message translates to:
  /// **'Same source: find these novels again at their new address'**
  String get migrateSameSource;

  /// Filter chip on global search: list only sources that found something.
  ///
  /// In en, this message translates to:
  /// **'Has results'**
  String get globalSearchHasResults;

  /// Filter chip on global search: search sources in every language.
  ///
  /// In en, this message translates to:
  /// **'All languages'**
  String get globalSearchAllLanguages;

  /// Shown when every source finished and none found anything (with the Has results filter on).
  ///
  /// In en, this message translates to:
  /// **'No source found “{query}”'**
  String globalSearchNothingFound(String query);

  /// Tooltip and screen-reader label on a global-search source header; opens that source searched for the same query.
  ///
  /// In en, this message translates to:
  /// **'Search in {source}'**
  String globalSearchOpenSource(String source);

  /// Toast after removing an extension repository; offers Undo.
  ///
  /// In en, this message translates to:
  /// **'Repository removed'**
  String get pluginReposRemoved;

  /// Error toast when removing a repository fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t remove the repository'**
  String get pluginReposRemoveFailed;

  /// Error toast when Undo of a repository removal fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t put the repository back'**
  String get pluginReposRestoreFailed;

  /// Error toast when Undo of revoking plugin trust fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t restore the source approvals'**
  String get settingsRevokePluginTrustUndoFailed;

  /// Closes a sheet whose changes already applied (a live filter).
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// Toast after clearing all reading history; offers Undo.
  ///
  /// In en, this message translates to:
  /// **'History cleared'**
  String get historyCleared;

  /// Error toast when clearing history fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t clear your history'**
  String get historyClearFailed;

  /// Error toast when Undo of clearing history fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t bring your history back'**
  String get historyRestoreFailed;

  /// Error toast when revoking plugin trust fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t revoke the source approvals'**
  String get settingsRevokePluginTrustFailed;

  /// A connection was reset, refused, closed or timed out while the device is online (not "no internet").
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach this source. Check your connection, or try again later.'**
  String get errorSourceUnreachable;

  /// Migration summary: the novel could not be loaded from the target source.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open this novel on the new source.'**
  String get migrateFailedLoadTarget;

  /// Migration summary: moving the reading state failed and was rolled back.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t move this novel. Nothing was changed.'**
  String get migrateFailedApply;

  /// Compact "how long ago" for under a minute (list rows).
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get timeShortNow;

  /// Compact minutes ago, e.g. "5m". Arabic uses the short د.
  ///
  /// In en, this message translates to:
  /// **'{n}m'**
  String timeShortMinutes(int n);

  /// Compact hours ago, e.g. "3h". Arabic uses the short س.
  ///
  /// In en, this message translates to:
  /// **'{n}h'**
  String timeShortHours(int n);

  /// Compact days ago, e.g. "2d". Arabic uses the short ي.
  ///
  /// In en, this message translates to:
  /// **'{n}d'**
  String timeShortDays(int n);

  /// A compact time made into a phrase, e.g. "Synced 5m ago".
  ///
  /// In en, this message translates to:
  /// **'{time} ago'**
  String timeAgo(String time);

  /// Reader bottom bar: which chapter of how many, e.g. "5 / 30".
  ///
  /// In en, this message translates to:
  /// **'{current} / {total}'**
  String readerChapterCounter(int current, int total);

  /// Reader bottom bar: the chapter counter plus how far into it, e.g. "5 / 30 · 42%".
  ///
  /// In en, this message translates to:
  /// **'{counter} · {percent}%'**
  String readerCounterWithProgress(String counter, int percent);

  /// Undo toast after removing novels from the library in selection mode.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Removed 1 novel from your library} other{Removed {count} novels from your library}}'**
  String libraryRemovedCount(int count);

  /// Error toast when removing novels from the library fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t remove those novels'**
  String get libraryRemoveFailed;

  /// Error toast when Undo of a library removal fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t put those novels back'**
  String get libraryRestoreFailed;

  /// Hint in the empty User-Agent field on the Cloudflare paste screen.
  ///
  /// In en, this message translates to:
  /// **'Mozilla/5.0 (… your browser …)'**
  String get cloudflareUserAgentHint;

  /// Body of the inline Cloudflare error state (no paste fields on this screen).
  ///
  /// In en, this message translates to:
  /// **'This source asks for a quick check in a browser first. Do it once, and the app can open it.'**
  String get cloudflareErrorBody;

  /// Copyright line on the About screen.
  ///
  /// In en, this message translates to:
  /// **'© 2026 Kiritex'**
  String get aboutCopyrightHolder;

  /// Header above the list of novels found in the local folder.
  ///
  /// In en, this message translates to:
  /// **'Your novels'**
  String get localSourceNovelsSection;

  /// Header above the reader colour presets in reader settings.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get readerSettingsThemeSection;

  /// Title of the storage status card before a folder is picked (not the button label).
  ///
  /// In en, this message translates to:
  /// **'No folder chosen yet'**
  String get onboardingStorageNone;

  /// Button on the empty History screen that opens the Library.
  ///
  /// In en, this message translates to:
  /// **'Go to Library'**
  String get historyEmptyAction;

  /// Repo menu: stop listing this repository's extensions without removing it.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get pluginReposTurnOff;

  /// Repo menu: list this repository's extensions again.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get pluginReposTurnOn;

  /// Subtitle of a repository that is turned off.
  ///
  /// In en, this message translates to:
  /// **'Off · its extensions are hidden'**
  String get pluginReposOff;

  /// Toast when turning a repository on/off fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t change the repository'**
  String get pluginReposToggleFailed;

  /// Shown above the disabled Next button on the storage step.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder, or set it up later, to go on.'**
  String get onboardingStorageNextHint;

  /// Screen-reader label of the small check before a read chapter's title.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get chapterReadMark;

  /// Tooltip of the reader top bar overflow menu on phones.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get readerMoreActions;

  /// Selection-mode title: how many items are picked (any list).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 selected} other{{count} selected}}'**
  String selectionCount(int count);

  /// Tooltip of the close button in selection mode.
  ///
  /// In en, this message translates to:
  /// **'Exit selection'**
  String get selectionExit;

  /// Selection-mode action: pick every item.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectionSelectAll;

  /// Selection-mode action when everything is picked: clear it.
  ///
  /// In en, this message translates to:
  /// **'Select none'**
  String get selectionSelectNone;

  /// Selection-mode overflow: pick the unpicked items instead.
  ///
  /// In en, this message translates to:
  /// **'Invert selection'**
  String get selectionInvert;

  /// Selection bar / overflow: further actions.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get selectionMore;

  /// History selection bar: remove the picked entries only.
  ///
  /// In en, this message translates to:
  /// **'Remove entries'**
  String get historyRemoveEntries;

  /// History selection bar: remove every entry of the picked novels.
  ///
  /// In en, this message translates to:
  /// **'Remove novels’ history'**
  String get historyRemoveNovels;

  /// Download queue: section of novels with chapters still downloading, waiting or paused.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get downloadsSectionActive;

  /// Download queue row: chapters of this batch downloaded out of the batch.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total, plural, one{{total} chapter} other{{total} chapters}}'**
  String downloadsProgress(int done, int total);

  /// Download queue row: queued behind other work.
  ///
  /// In en, this message translates to:
  /// **'Waiting · {done} of {total}'**
  String downloadsWaitingProgress(int done, int total);

  /// Download queue row: every remaining chapter is paused.
  ///
  /// In en, this message translates to:
  /// **'Paused · {done} of {total}'**
  String downloadsPausedProgress(int done, int total);

  /// Toast when pausing/resuming/cancelling a novel's downloads fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t change the download'**
  String get downloadsActionFailed;

  /// Undo toast after cancelling a novel's remaining downloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads cancelled'**
  String get downloadsNovelCancelled;

  /// Toast when removing a History entry or a novel's history fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t remove it from your history'**
  String get historyRemoveFailed;

  /// Toast when turning a failing source off fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t disable the source'**
  String get pluginErrorDisableFailed;

  /// Sheet title when adding a novel whose name is already in the library.
  ///
  /// In en, this message translates to:
  /// **'Already in your library'**
  String get duplicateNovelTitle;

  /// Sheet body: the same-named library novel and its source.
  ///
  /// In en, this message translates to:
  /// **'“{title}” from {source} is in your library. Bring its reading progress here?'**
  String duplicateNovelBody(String title, String source);

  /// Merge: progress, history and categories move here; the other copy leaves the library.
  ///
  /// In en, this message translates to:
  /// **'Move progress here'**
  String get duplicateNovelMove;

  /// Copy: progress and history copied here; the other copy stays in the library.
  ///
  /// In en, this message translates to:
  /// **'Copy progress, keep both'**
  String get duplicateNovelCopy;

  /// Add without touching the other copy.
  ///
  /// In en, this message translates to:
  /// **'Add anyway'**
  String get duplicateNovelAddAnyway;

  /// Toast after moving a same-named novel's progress here.
  ///
  /// In en, this message translates to:
  /// **'Progress moved from {source}'**
  String duplicateNovelMoved(String source);

  /// Toast after copying a same-named novel's progress here.
  ///
  /// In en, this message translates to:
  /// **'Progress copied from {source}'**
  String duplicateNovelCopied(String source);

  /// A novel's pack in the Updates feed: how many new chapters it holds.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 new chapter} other{{count} new chapters}}'**
  String updatesPackCount(int count);

  /// Tooltip: download every chapter of a pack that is not downloaded yet.
  ///
  /// In en, this message translates to:
  /// **'Download these chapters'**
  String get updatesPackDownload;

  /// Theme mode segment: follow the device. One short word.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeModeSystemShort;

  /// Colour theme name (the default).
  ///
  /// In en, this message translates to:
  /// **'Indigo'**
  String get colorThemeIndigo;

  /// Colour theme name: blue-grey.
  ///
  /// In en, this message translates to:
  /// **'Midnight'**
  String get colorThemeMidnight;

  /// Colour theme name.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get colorThemeTeal;

  /// Colour theme name.
  ///
  /// In en, this message translates to:
  /// **'Rose'**
  String get colorThemeRose;

  /// Colour theme name.
  ///
  /// In en, this message translates to:
  /// **'Amber'**
  String get colorThemeAmber;

  /// Colour theme name: greys only.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get colorThemeMono;

  /// Switch: black pages when the app is dark.
  ///
  /// In en, this message translates to:
  /// **'Pure black'**
  String get themePureBlack;

  /// No description provided for @themePureBlackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Black pages in dark mode, for OLED screens'**
  String get themePureBlackSubtitle;

  /// Toast in the in-app browser when a page tries to open a new window (usually an ad).
  ///
  /// In en, this message translates to:
  /// **'Blocked a pop-up from this site'**
  String get webViewBlockedPopup;

  /// Toast in the in-app browser when a page tries to download a file (installers, archives).
  ///
  /// In en, this message translates to:
  /// **'Blocked a download from this site'**
  String get webViewBlockedDownload;

  /// Helper under the User-Agent field when it was read from the browser the site was opened in.
  ///
  /// In en, this message translates to:
  /// **'Filled in from your browser'**
  String get cloudflareUserAgentFromBrowser;

  /// Button on the in-app Cloudflare screen (desktop): switch to passing the check in the user's own browser.
  ///
  /// In en, this message translates to:
  /// **'Solve in your browser'**
  String get cloudflareSolveInBrowser;

  /// Shown on the in-app Cloudflare screen when Cloudflare refuses the embedded browser outright.
  ///
  /// In en, this message translates to:
  /// **'This site blocks the in-app browser — pass the check in your own browser instead.'**
  String get cloudflareWebViewBlocked;

  /// Helper under the optional User-Agent field on the manual Cloudflare screen.
  ///
  /// In en, this message translates to:
  /// **'Left empty, the app’s own User-Agent is used (Settings → Advanced). The cookie works only if it matches the browser that got it.'**
  String get cloudflareUserAgentEmptyHelper;

  /// In-app Cloudflare screen: the site loads in the embedded browser with no challenge (no clearance issued) while the app is still challenged.
  ///
  /// In en, this message translates to:
  /// **'This site opens here without any check, yet it still refuses the app’s own requests — so there is nothing to pass. The app can’t read this source on this device yet.'**
  String get cloudflareWebViewNoCheck;

  /// Toast when the pasted cf_clearance value cannot be stored as a cookie.
  ///
  /// In en, this message translates to:
  /// **'That doesn’t look like a cookie value — copy just the value next to cf_clearance.'**
  String get cloudflareBadCookie;

  /// In-app Cloudflare screen: the clearance was applied twice and the app was refused both times.
  ///
  /// In en, this message translates to:
  /// **'This site lets the browser in but still refuses the app’s own requests, even with a fresh pass.'**
  String get cloudflareWebViewRefused;

  /// Toast when saving the cookies from the in-app sign-in browser fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save your sign-in. Try Done again.'**
  String get webViewSaveFailed;

  /// Toast: the in-app browser data was still in use; it is deleted at the next start.
  ///
  /// In en, this message translates to:
  /// **'Cleared — the last of it goes the next time you open Waraq.'**
  String get settingsClearedAtNextStart;

  /// Status under the in-app Cloudflare hint after it has waited a while: what the last look saw. Joined with the pass part by " · ".
  ///
  /// In en, this message translates to:
  /// **'Still checking: page still loading'**
  String get cloudflareCheckLoading;

  /// No description provided for @cloudflareCheckChallenge.
  ///
  /// In en, this message translates to:
  /// **'Still checking: the Cloudflare check is showing'**
  String get cloudflareCheckChallenge;

  /// No description provided for @cloudflareCheckSite.
  ///
  /// In en, this message translates to:
  /// **'Still checking: the site is showing'**
  String get cloudflareCheckSite;

  /// No description provided for @cloudflareCheckPass.
  ///
  /// In en, this message translates to:
  /// **'pass found'**
  String get cloudflareCheckPass;

  /// No description provided for @cloudflareCheckNoPass.
  ///
  /// In en, this message translates to:
  /// **'no pass yet'**
  String get cloudflareCheckNoPass;

  /// Status line when the last look failed; the technical detail goes to the log, not the screen.
  ///
  /// In en, this message translates to:
  /// **'Still checking: couldn’t read the page or its cookies'**
  String get cloudflareCheckError;

  /// How much space something takes, e.g. "46 MB in use".
  ///
  /// In en, this message translates to:
  /// **'{size} in use'**
  String settingsInUse(String size);

  /// The name of the app's license, shown on About. Source-available: the code can be read, but it is not open source.
  ///
  /// In en, this message translates to:
  /// **'Waraq Source-Available License'**
  String get aboutLicenseName;

  /// About row that opens the licenses of the libraries and code the app uses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get aboutOpenSourceLicenses;

  /// No description provided for @aboutOpenSourceLicensesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The libraries and code Waraq uses'**
  String get aboutOpenSourceLicensesSubtitle;

  /// Shown in place of the in-app browser when it could not start (Windows profile folder locked or unwritable).
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t start the in-app browser.'**
  String get webViewStartFailed;

  /// Toast when assigning the selected library novels to a category fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t move them to that category'**
  String get libraryMoveToCategoryFailed;

  /// Tooltip / screen-reader label of a stepper's minus button.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get commonDecrease;

  /// Tooltip / screen-reader label of a stepper's plus button.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get commonIncrease;

  /// Section on About for new versions of Waraq itself (not new chapters).
  ///
  /// In en, this message translates to:
  /// **'App updates'**
  String get appUpdateTitle;

  /// Button that looks for a new version of Waraq now.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get appUpdateCheckNow;

  /// While looking for a new version.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get appUpdateChecking;

  /// After a check found nothing newer.
  ///
  /// In en, this message translates to:
  /// **'Waraq is up to date'**
  String get appUpdateUpToDate;

  /// A newer version was found; {version} like 0.2.0.
  ///
  /// In en, this message translates to:
  /// **'Waraq {version} is available'**
  String appUpdateAvailable(String version);

  /// Action that downloads and installs the new version.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get appUpdateUpdate;

  /// Hide the offer until the next check.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get appUpdateLater;

  /// Never offer this version again.
  ///
  /// In en, this message translates to:
  /// **'Skip this version'**
  String get appUpdateSkip;

  /// Opens the release page with its notes.
  ///
  /// In en, this message translates to:
  /// **'What’s new'**
  String get appUpdateWhatsNew;

  /// Download progress; {percent} 0-100.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {percent}%'**
  String appUpdateDownloading(int percent);

  /// Switch: look for a new version once a day.
  ///
  /// In en, this message translates to:
  /// **'Check for updates automatically'**
  String get appUpdateAutoCheck;

  /// Under the automatic-check switch.
  ///
  /// In en, this message translates to:
  /// **'Once a day, from GitHub'**
  String get appUpdateAutoCheckSubtitle;

  /// Opens the list of releases on GitHub.
  ///
  /// In en, this message translates to:
  /// **'All releases'**
  String get appUpdateReleases;

  /// Check or download failed for lack of a connection.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach GitHub. Check your connection.'**
  String get appUpdateProblemOffline;

  /// Signature, size or checksum check failed.
  ///
  /// In en, this message translates to:
  /// **'The download didn’t match its signature, so it wasn’t installed.'**
  String get appUpdateProblemUnverified;

  /// A release no trusted key verifies.
  ///
  /// In en, this message translates to:
  /// **'A newer version exists but couldn’t be verified, so it isn’t offered.'**
  String get appUpdateProblemCantVerify;

  /// An update was started but the app is still the old version.
  ///
  /// In en, this message translates to:
  /// **'The last update didn’t install. Try again, or get it from the releases page.'**
  String get appUpdateProblemNotInstalled;

  /// Any other failure.
  ///
  /// In en, this message translates to:
  /// **'The update didn’t work. Try again later.'**
  String get appUpdateProblemOther;

  /// No trusted release key in the build.
  ///
  /// In en, this message translates to:
  /// **'Updates aren’t set up in this build.'**
  String get appUpdateProblemOff;

  /// Android: the install-unknown-apps permission is off.
  ///
  /// In en, this message translates to:
  /// **'Allow Waraq to install apps, then tap Update again.'**
  String get appUpdateNeedsPermission;

  /// Opens Android’s install-unknown-apps setting for Waraq.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get appUpdateOpenSettings;

  /// Android notification channel name for update notices.
  ///
  /// In en, this message translates to:
  /// **'App updates'**
  String get appUpdateChannel;

  /// Android notice when the install box is waiting.
  ///
  /// In en, this message translates to:
  /// **'Waraq update ready'**
  String get appUpdateReadyTitle;

  /// Under the ready notice.
  ///
  /// In en, this message translates to:
  /// **'Tap to install'**
  String get appUpdateReadyText;

  /// Android notice after the update installed.
  ///
  /// In en, this message translates to:
  /// **'Waraq was updated'**
  String get appUpdateUpdatedTitle;

  /// Toast action that opens About to see the update on offer.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get appUpdateView;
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
