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

  /// AppBar action label (and tooltip) on Source Detail — opens the in-place search input
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get sourceDetailSearch;

  /// Source Detail inner tab — applies per-source filters to Popular/Latest results
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get sourceDetailFilter;

  /// Empty state shown on the Filter tab for plugins that don't declare any filter schema
  ///
  /// In en, this message translates to:
  /// **'This source has no filters yet.'**
  String get sourceDetailFilterEmpty;

  /// Secondary hint on the Filter tab pointing at the future implementation
  ///
  /// In en, this message translates to:
  /// **'Per-source filters land in Phase 5 alongside the plugin settings system (ARCHITECTURE.md §22).'**
  String get sourceDetailFilterPhaseHint;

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
