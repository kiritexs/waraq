// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'ورق';

  @override
  String get tabLibrary => 'المكتبة';

  @override
  String get tabUpdates => 'التحديثات';

  @override
  String get tabHistory => 'السجل';

  @override
  String get tabBrowse => 'تصفح';

  @override
  String get tabMore => 'المزيد';

  @override
  String get browseTabSources => 'المصادر';

  @override
  String get browseTabExtensions => 'الإضافات';

  @override
  String get browseTabMigrate => 'نقل';

  @override
  String get sourceDetailPopular => 'الشائع';

  @override
  String get sourceDetailLatest => 'الأحدث';

  @override
  String get novelTitleCopied => 'تم نسخ العنوان';

  @override
  String get migrateEmpty => 'لا توجد مصادر بها روايات في المكتبة بعد.';

  @override
  String get migrateSelectSource => 'اختر المصدر الذي تريد نقل رواياته.';

  @override
  String migrateSourceCount(int count) {
    return '$count في المكتبة';
  }

  @override
  String get migrateNoLibraryHere => 'لا روايات من هذا المصدر في مكتبتك.';

  @override
  String migrateSelectedCount(int count) {
    return '$count محدد';
  }

  @override
  String get migrateSelectAll => 'الكل';

  @override
  String get migrateClearSelection => 'لا شيء';

  @override
  String get migrateToButton => 'نقل إلى…';

  @override
  String get migratePickTargetTitle => 'نقل إلى أي مصدر؟';

  @override
  String get migrateNoTargets => 'ثبّت مصدراً آخر للنقل إليه.';

  @override
  String migrateMatchingProgress(int current, int total) {
    return 'جارٍ إيجاد التطابقات… $current/$total';
  }

  @override
  String get migrateNoMatch => 'لا تطابق';

  @override
  String get migratePickMatchTitle => 'اختر تطابقاً';

  @override
  String migrateStartButton(int count) {
    return 'نقل $count';
  }

  @override
  String migrateRunningProgress(int current, int total) {
    return 'جارٍ النقل… $current/$total';
  }

  @override
  String get migrateSummaryHeading => 'اكتمل النقل';

  @override
  String migrateSummaryMigrated(int count) {
    return '$count تم نقلها';
  }

  @override
  String migrateSummarySkipped(int count) {
    return '$count تم تخطّيها';
  }

  @override
  String migrateSummaryFailed(int count) {
    return '$count فشلت';
  }

  @override
  String get migrateDone => 'تم';

  @override
  String get globalSearchHint => 'ابحث في كل المصادر…';

  @override
  String get globalSearchPrompt => 'ابحث في كل المصادر المثبّتة.';

  @override
  String get globalSearchNoSources =>
      'لا توجد مصادر مثبّتة. أضِف واحداً من الإضافات.';

  @override
  String get globalSearchSourceError => 'تعذّر التحميل';

  @override
  String get globalSearchSourceEmpty => 'لا نتائج';

  @override
  String get commonClear => 'مسح';

  @override
  String get pressBackAgainToExit => 'اضغط رجوع مرة أخرى للخروج';

  @override
  String get sourceDetailSearch => 'بحث';

  @override
  String get sourceWebViewOpen => 'فتح في المتصفّح المدمج';

  @override
  String get sourceWebViewSignedIn => 'تم تسجيل الدخول — حُفظت الجلسة';

  @override
  String get sourceWebViewUnavailable => 'تعذّر فتح موقع هذا المصدر';

  @override
  String get webViewDone => 'تم';

  @override
  String get webViewSignInHint =>
      'سجّل الدخول إلى الموقع ثم اضغط \"تم\". سيُحفظ تسجيل دخولك لهذا المصدر.';

  @override
  String get sourceDetailFilter => 'تصفية';

  @override
  String get sourceDetailFilterEmpty => 'هذا المصدر لا يحتوي على عوامل تصفية.';

  @override
  String get sourceDetailFilterPhaseHint =>
      'تصفّح تبويب الرائج أو الأحدث بدلاً من ذلك.';

  @override
  String get sourceDetailFilterButton => 'عوامل التصفية';

  @override
  String get sourceDetailFilterApply => 'تطبيق';

  @override
  String get sourceDetailSearchHint => 'ابحث في هذا المصدر…';

  @override
  String get sourceDetailSearchEmpty => 'اكتب للبحث في هذا المصدر.';

  @override
  String get sourceDetailEmptyResults => 'لا توجد روايات.';

  @override
  String get sourceDetailLoadFailed => 'تعذر تحميل الروايات.';

  @override
  String get sourceDetailRetry => 'إعادة المحاولة';

  @override
  String get sourceDetailRefreshFailed => 'تعذر التحديث — عرض النتائج السابقة.';

  @override
  String get sourceDetailLoadMoreFailed => 'تعذر تحميل المزيد.';

  @override
  String get sourceDetailSlowSource => 'هذا المصدر بطيء — ما زال يحمل…';

  @override
  String get sourceDetailPluginErrorTitle => 'هذا المصدر أعاد بيانات غير صحيحة';

  @override
  String get sourceDetailPluginErrorMessage =>
      'هذا المصدر لا يستجيب بشكل صحيح. يمكنك تعطيله الآن.';

  @override
  String get sourceDetailDisablePlugin => 'تعطيل المصدر';

  @override
  String get sourceDetailDismiss => 'تجاهل';

  @override
  String get novelDetailsAddToLibrary => 'أضف إلى المكتبة';

  @override
  String get novelDetailsInLibrary => 'في المكتبة';

  @override
  String get novelDetailsDescription => 'الوصف';

  @override
  String get novelDetailsChapters => 'الفصول';

  @override
  String get novelDetailsContinue => 'متابعة';

  @override
  String get novelDetailsStartReading => 'ابدأ القراءة';

  @override
  String get chapterOptionsTitle => 'الفصول';

  @override
  String get chapterOptionsTooltip => 'تصفية وترتيب وعرض';

  @override
  String get chapterOptionsFilter => 'تصفية';

  @override
  String get chapterOptionsSort => 'ترتيب';

  @override
  String get chapterOptionsDisplay => 'عرض';

  @override
  String get chapterFilterUnread => 'غير مقروء';

  @override
  String get chapterFilterDownloaded => 'مُنزَّل';

  @override
  String get chapterFilterBookmarked => 'مُعلَّم';

  @override
  String get chapterSortBySource => 'حسب المصدر';

  @override
  String get chapterSortByNumber => 'حسب رقم الفصل';

  @override
  String get chapterDisplaySourceTitle => 'عنوان المصدر';

  @override
  String get chapterDisplayChapterNumber => 'رقم الفصل';

  @override
  String chapterNumberLabel(String number) {
    return 'الفصل $number';
  }

  @override
  String get chapterSearchTooltip => 'بحث في الفصول';

  @override
  String get chapterSearchHint => 'ابحث بالاسم أو الرقم';

  @override
  String get chapterSearchNoResults => 'لا توجد فصول مطابقة لبحثك';

  @override
  String get novelDetailsExpand => 'اقرأ المزيد';

  @override
  String get novelDetailsCollapse => 'عرض أقل';

  @override
  String get novelDetailsLoadFailed => 'تعذر تحميل هذه الرواية.';

  @override
  String get novelDetailsRefreshFailed =>
      'تعذر التحديث — عرض البيانات السابقة.';

  @override
  String get novelDetailsNoChapters => 'لا توجد فصول بعد.';

  @override
  String get novelDetailsReaderComing => 'القارئ قادم في المرحلة 3';

  @override
  String get novelStatusOngoing => 'مستمرة';

  @override
  String get novelStatusCompleted => 'مكتملة';

  @override
  String get novelStatusHiatus => 'متوقفة';

  @override
  String get novelStatusUnknown => 'غير معروف';

  @override
  String get novelStatusLicensed => 'مرخّصة';

  @override
  String get novelStatusPublishingFinished => 'انتهى النشر';

  @override
  String get novelStatusCancelled => 'ملغاة';

  @override
  String get chapterActionMarkRead => 'وضع علامة كمقروء';

  @override
  String get chapterActionMarkUnread => 'وضع علامة كغير مقروء';

  @override
  String get chapterActionBookmark => 'إضافة إشارة مرجعية';

  @override
  String get chapterActionUnbookmark => 'إزالة الإشارة المرجعية';

  @override
  String get chapterActionMarkPreviousRead => 'تمييز السابقة كمقروءة';

  @override
  String get chapterActionDownload => 'تنزيل';

  @override
  String get chapterDownloadQueued => 'إلغاء التنزيل';

  @override
  String get chapterDownloadDownloading => 'إلغاء التنزيل';

  @override
  String get chapterDownloadRemove => 'حذف التنزيل';

  @override
  String get chapterDownloadRemoveConfirmTitle => 'حذف الفصل المُنزَّل؟';

  @override
  String get chapterDownloadRemoveConfirmBody =>
      'سيتم حذف الملف المُنزَّل. يمكنك إعادة تنزيله لاحقًا إذا احتجت.';

  @override
  String get chapterDownloadRetry => 'إعادة محاولة التنزيل';

  @override
  String get chapterDownloadNextTooltip => 'تنزيل غير المقروء التالي';

  @override
  String get chapterDownloadNextTitle => 'تنزيل غير المقروء التالي';

  @override
  String chapterDownloadNextCount(int count) {
    return 'التالية $count';
  }

  @override
  String get chapterDownloadNextCustom => 'مخصص…';

  @override
  String get chapterDownloadNextCustomTitle => 'كم عدد الفصول؟';

  @override
  String get chapterDownloadNextCustomHint => 'عدد الفصول';

  @override
  String get chapterDownloadNextConfirm => 'تنزيل';

  @override
  String get chapterDownloadNextNone => 'لا توجد فصول غير مقروءة لتنزيلها';

  @override
  String chapterDownloadNextQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'جارٍ تنزيل $count فصل',
      many: 'جارٍ تنزيل $count فصلًا',
      few: 'جارٍ تنزيل $count فصول',
      two: 'جارٍ تنزيل فصلين',
      one: 'جارٍ تنزيل فصل واحد',
      zero: 'لا شيء للتنزيل',
    );
    return '$_temp0';
  }

  @override
  String get commonCancel => 'إلغاء';

  @override
  String get chapterSwipeMarkRead => 'وضع علامة كمقروء';

  @override
  String get chapterSwipeBookmark => 'إشارة مرجعية';

  @override
  String get pluginReposSectionTitle => 'مستودعات الإضافات';

  @override
  String get pluginReposExplainer =>
      'أضف رابط GitHub raw يشير إلى index.min.json لسحب الإضافات القابلة للتثبيت.';

  @override
  String get pluginReposAddAction => 'إضافة رابط مستودع';

  @override
  String get pluginReposAddDialogTitle => 'إضافة مستودع إضافات';

  @override
  String get pluginReposAddDialogHint =>
      'https://raw.githubusercontent.com/.../index.min.json';

  @override
  String get pluginReposAddFailed => 'تعذر قراءة البيان في هذا الرابط.';

  @override
  String get pluginReposCancel => 'إلغاء';

  @override
  String get pluginReposSyncNow => 'مزامنة الآن';

  @override
  String get pluginReposSyncing => 'جارٍ المزامنة…';

  @override
  String get pluginReposSyncFailed =>
      'فشلت المزامنة — تم الإبقاء على البيان المخزن.';

  @override
  String get pluginReposLastSyncedNever => 'لم تتم المزامنة بعد';

  @override
  String get pluginReposLastSyncedJust => 'تمت المزامنة الآن';

  @override
  String get pluginReposRemove => 'إزالة المستودع';

  @override
  String get pluginReposEmpty => 'لا توجد مستودعات إضافات بعد.';

  @override
  String get availablePluginsSection => 'المتاحة';

  @override
  String get availablePluginsEmptyForFilter =>
      'لا توجد إضافات باللغات التي اخترتها. غيّر التصفية لعرض البقية.';

  @override
  String get availablePluginsEmpty =>
      'لا توجد إضافات جديدة للتثبيت — أضف مستودعًا لترى الإضافات هنا.';

  @override
  String get availablePluginsInstall => 'تثبيت';

  @override
  String get onboardingRestoreTitle => 'هل استخدمت ورق من قبل؟';

  @override
  String get onboardingRestoreBody =>
      'إن كانت لديك نسخة احتياطية من جهاز آخر، استعدها الآن لتعود معها مكتبتك وسجلّك وإعداداتك.';

  @override
  String get onboardingRestoreFresh => 'البدء من جديد';

  @override
  String get onboardingRestoreFreshSubtitle => 'إعداد كل شيء من الصفر';

  @override
  String get onboardingRestoreFromBackup => 'استعادة نسخة احتياطية';

  @override
  String get onboardingRestoreFromBackupSubtitle =>
      'اختر ملف نسخة احتياطية بصيغة ‎.waraq';

  @override
  String get onboardingRestoreAlreadyDone =>
      'تمت استعادة النسخة الاحتياطية بالفعل — تابع لإكمال الإعداد.';

  @override
  String get onboardingRestoreStorageNote =>
      'سيُطلب منك تحديد مجلد التنزيلات على أي حال — فالنسخة الاحتياطية لا تحمل مجلدًا لأنها تشير إلى مجلد على الجهاز الذي أُنشئت عليه.';

  @override
  String get pluginReposEdit => 'تعديل الرابط';

  @override
  String get pluginReposEditDialogTitle => 'تعديل رابط المستودع';

  @override
  String get pluginReposSaveAction => 'حفظ';

  @override
  String get pluginReposDuplicateUrl => 'يوجد مستودع آخر يستخدم هذا الرابط.';

  @override
  String get browseFilterLanguages => 'تصفية حسب اللغة';

  @override
  String get browseFilterLanguagesAll => 'إظهار الكل';

  @override
  String get availablePluginsInstalling => 'جارٍ التثبيت…';

  @override
  String get availablePluginsInstallFailed =>
      'فشل التثبيت — تعذّر تنزيل الإضافة.';

  @override
  String get availablePluginsInstallChecksum =>
      'فشل التثبيت — الملف المُنزَّل لا يطابق المجموع الاختباري المنشور في هذا المستودع. غالبًا أن بيان المستودع قديم.';

  @override
  String availablePluginsInstallBlocked(String reason) {
    return 'فشل التثبيت — $reason';
  }

  @override
  String get availablePluginsAlreadyInstalled => 'مثبتة';

  @override
  String get availablePluginsUpdate => 'تحديث';

  @override
  String get pluginSettingsTitle => 'إعدادات المصدر';

  @override
  String get pluginSettingsSave => 'حفظ';

  @override
  String get pluginSettingsCancel => 'إلغاء';

  @override
  String get pluginSettingsResetDefaults => 'استرجاع الإعدادات الافتراضية';

  @override
  String get pluginSettingsMenuItem => 'الإعدادات';

  @override
  String get pluginSettingsSaveFailed => 'تعذر حفظ الإعدادات — حاول مرة أخرى.';

  @override
  String get moreSettings => 'الإعدادات';

  @override
  String get moreAbout => 'حول التطبيق';

  @override
  String get moreAboutTagline => 'الإصدار، الترخيص، الكود المصدري';

  @override
  String get aboutLicense => 'الترخيص';

  @override
  String get aboutSourceCode => 'الكود المصدري';

  @override
  String get aboutCopyright => 'حقوق النشر';

  @override
  String get aboutCopiedToClipboard => 'تم نسخ الرابط';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get settingsAppearance => 'المظهر';

  @override
  String get settingsAppearanceSubtitle => 'السمة، الألوان، اللغة';

  @override
  String get settingsContent => 'المحتوى';

  @override
  String get settingsContentSubtitle =>
      'تصفية المحتوى للبالغين، اللغة الافتراضية';

  @override
  String get settingsAdvanced => 'متقدّم';

  @override
  String get settingsAdvancedSubtitle => 'User-Agent، الشبكة';

  @override
  String get settingsUserAgentTitle => 'User-Agent الافتراضي';

  @override
  String get settingsUserAgentDescription =>
      'يُرسَل مع كل طلب للمصادر. بعض المواقع (مثل المحمية بـCloudflare) لا تستجيب إلا لـUser-Agent متصفّح حقيقي — الصق User-Agent متصفّحك هنا إذا استمر فشل أحد المصادر. اتركه على الافتراضي ما لم تحتج لتغييره.';

  @override
  String get settingsUserAgentSave => 'حفظ';

  @override
  String get settingsUserAgentReset => 'إعادة للافتراضي';

  @override
  String get settingsUserAgentSaved => 'تم حفظ User-Agent';

  @override
  String get settingsShowNsfwSources => 'إظهار المصادر +18';

  @override
  String get settingsShowNsfwSourcesSubtitle =>
      'عند الإيقاف، تُخفى المصادر +18 من قوائم المصادر والمتاحة. الروايات في مكتبتك تبقى ظاهرة.';

  @override
  String get themeModeSystem => 'افتراضي النظام';

  @override
  String get themeModeSystemSubtitle => 'اتباع إعداد الإضاءة في الجهاز';

  @override
  String get themeModeLight => 'فاتح';

  @override
  String get themeModeDark => 'داكن';

  @override
  String get settingsAppearanceThemeSection => 'السمة';

  @override
  String get settingsAppearanceLanguageSection => 'اللغة';

  @override
  String get settingsAppearanceReaderSection => 'القارئ';

  @override
  String get readerThemeFollowApp => 'تابع سمة التطبيق';

  @override
  String get readerThemeFollowAppSubtitle => 'استخدم نفس ألوان بقية التطبيق';

  @override
  String get readerThemeLight => 'فاتح';

  @override
  String get readerThemeSepia => 'سيبيا';

  @override
  String get readerThemeDark => 'داكن';

  @override
  String get readerThemeAmoled => 'AMOLED أسود';

  @override
  String get readerSettingsTitle => 'إعدادات القارئ';

  @override
  String get readerSettingsFontSize => 'حجم الخط';

  @override
  String get readerSettingsLineHeight => 'ارتفاع السطر';

  @override
  String get readerSettingsTypographySection => 'الطباعة';

  @override
  String get settingsReader => 'القارئ';

  @override
  String get settingsReaderSubtitle =>
      'المظهر وحجم النص والتباعد والتخطيط وغيرها';

  @override
  String get readerSettingsLayoutSection => 'التخطيط';

  @override
  String get readerSettingsParagraphSpacing => 'تباعد الفقرات';

  @override
  String get readerSettingsTextAlign => 'محاذاة النص';

  @override
  String get readerTextAlignStart => 'بداية';

  @override
  String get readerTextAlignJustify => 'ضبط';

  @override
  String get readerSettingsMargin => 'الهوامش';

  @override
  String get readerMarginNarrow => 'ضيقة';

  @override
  String get readerMarginNormal => 'عادية';

  @override
  String get readerMarginWide => 'واسعة';

  @override
  String get readerSettingsTextWidth => 'عرض النص';

  @override
  String get readerTextWidthNarrow => 'ضيق';

  @override
  String get readerTextWidthNormal => 'عادي';

  @override
  String get readerTextWidthWide => 'واسع';

  @override
  String get readerTextWidthFull => 'كامل';

  @override
  String get readerChaptersTitle => 'الفصول';

  @override
  String get readerPreviousChapter => 'الفصل السابق';

  @override
  String get readerNextChapter => 'الفصل التالي';

  @override
  String get localeSystem => 'افتراضي النظام';

  @override
  String get localeSystemSubtitle => 'اتباع لغة الجهاز';

  @override
  String get libraryEmptyTitle => 'مكتبتك فارغة';

  @override
  String get libraryEmptySubtitle => 'أضف رواية من قسم التصفح لبدء مجموعتك.';

  @override
  String get libraryBrowseSources => 'تصفح المصادر';

  @override
  String get libraryLoadFailed => 'تعذر تحميل المكتبة.';

  @override
  String get librarySearch => 'بحث في المكتبة';

  @override
  String get librarySearchHint => 'ابحث في مكتبتك';

  @override
  String get librarySearchClose => 'إغلاق البحث';

  @override
  String librarySearchNoResults(String query) {
    return 'لا توجد روايات تطابق \"$query\".';
  }

  @override
  String get librarySort => 'الترتيب';

  @override
  String get librarySortTitle => 'العنوان';

  @override
  String get librarySortDateAdded => 'تاريخ الإضافة';

  @override
  String get librarySortLastRead => 'آخر قراءة';

  @override
  String get libraryViewModeSwitchToList => 'عرض القائمة';

  @override
  String get libraryViewModeSwitchToGrid => 'عرض الشبكة';

  @override
  String get libraryFilterTitle => 'تصفية المكتبة';

  @override
  String get libraryFilterReadStatus => 'حالة القراءة';

  @override
  String get libraryFilterReadAll => 'الكل';

  @override
  String get libraryFilterReadHasUnread => 'غير مقروء';

  @override
  String get libraryFilterReadAllRead => 'مقروء بالكامل';

  @override
  String get libraryFilterStatus => 'الحالة';

  @override
  String get libraryFilterLanguage => 'اللغة';

  @override
  String get libraryFilterSource => 'المصدر';

  @override
  String get libraryFilterReset => 'إعادة تعيين المرشحات';

  @override
  String get libraryFilterNoResults => 'لا توجد روايات تطابق المرشحات الحالية.';

  @override
  String get libraryContinueReading => 'متابعة القراءة';

  @override
  String get libraryCategoryAll => 'الكل';

  @override
  String get librarySelectionRemove => 'إزالة من المكتبة';

  @override
  String get librarySelectionMoveToCategory => 'نقل إلى فئة';

  @override
  String get categoriesTitle => 'الفئات';

  @override
  String get categoriesAdd => 'إضافة فئة';

  @override
  String get categoriesRename => 'إعادة تسمية الفئة';

  @override
  String get categoriesNameHint => 'اسم الفئة';

  @override
  String get categoriesDelete => 'حذف';

  @override
  String categoriesDeleteTitle(String name) {
    return 'حذف \"$name\"؟';
  }

  @override
  String get categoriesDeleteBody =>
      'الروايات في هذه الفئة تبقى في مكتبتك — تفقد الوسم فقط.';

  @override
  String get categoriesEmptyTitle => 'لا فئات بعد';

  @override
  String get categoriesEmptyBody =>
      'أضف فئة لتنظيم مكتبتك — يُقرأ، خطة للقراءة، منتهٍ، إلخ.';

  @override
  String get readerLoadFailed => 'تعذر تحميل هذا الفصل.';

  @override
  String get readerRefreshFailed => 'تعذر التحديث — عرض النص السابق.';

  @override
  String get readerNoContent => 'هذا الفصل فارغ.';

  @override
  String get readerOpenNovel => 'صفحة الرواية';

  @override
  String get readerRefresh => 'تحديث';

  @override
  String get readerRefreshUnavailableOffline =>
      'محفوظ للقراءة دون اتصال — احذف التنزيل لجلبه من جديد';

  @override
  String get readerRetry => 'إعادة المحاولة';

  @override
  String get historyEmptyTitle => 'لا يوجد سجل قراءة بعد';

  @override
  String get historyEmptySubtitle =>
      'افتح فصلًا من مكتبتك وسيتم تتبعه تلقائيًا في تبويب السجل.';

  @override
  String get historyClearAll => 'مسح السجل';

  @override
  String get historyLoadFailed => 'تعذر تحميل السجل.';

  @override
  String get historyRemove => 'إزالة';

  @override
  String historyRemovedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تمت إزالة $count مدخل',
      many: 'تمت إزالة $count مدخلًا',
      few: 'تمت إزالة $count مداخل',
      two: 'تمت إزالة مدخلين',
      one: 'تمت إزالة مدخل واحد',
    );
    return '$_temp0';
  }

  @override
  String get historyRemoved => 'تمت الإزالة من السجل';

  @override
  String get historyRemovedAll => 'تم حذف هذه الرواية من السجل';

  @override
  String get historyRemoveSheetTitle => 'إزالة من السجل';

  @override
  String get historyRemoveThisChapter => 'إزالة هذا الإدخال';

  @override
  String get historyRemoveThisNovel => 'إزالة كل سجل هذه الرواية';

  @override
  String get historyRowActions => 'خيارات الإزالة';

  @override
  String get commonUndo => 'تراجع';

  @override
  String get historyGroupToday => 'اليوم';

  @override
  String get historyGroupYesterday => 'أمس';

  @override
  String get updatesEmptyTitle => 'لا توجد فصول جديدة';

  @override
  String get updatesEmptySubtitle =>
      'اسحب للتحديث — سنبحث عن فصول جديدة في مكتبتك.';

  @override
  String get updatesRefreshing => 'جارٍ التحقق من التحديثات…';

  @override
  String get updatesLoadFailed => 'تعذر تحميل التحديثات.';

  @override
  String updatesRefreshedAgo(String ago) {
    return 'آخر تحديث $ago';
  }

  @override
  String get updatesRefreshedJustNow => 'للتو';

  @override
  String get updatesRefreshedNever =>
      'اسحب للأسفل أو اضغط على تحديث للتحقق من المصادر';

  @override
  String get updatesNewBadge => 'جديد';

  @override
  String get moreDownloads => 'التنزيلات';

  @override
  String get moreDownloadsSubtitle => 'إدارة تنزيلات الفصول';

  @override
  String get downloadsQueueTitle => 'التنزيلات';

  @override
  String get downloadsLoadFailed => 'تعذر تحميل التنزيلات.';

  @override
  String get downloadsEmptyTitle => 'لا توجد تنزيلات بعد';

  @override
  String get downloadsEmptyBody =>
      'ستظهر هنا الفصول التي تنزّلها للقراءة دون اتصال.';

  @override
  String get downloadsSectionDownloading => 'جارٍ التنزيل';

  @override
  String get downloadsSectionQueued => 'في الانتظار';

  @override
  String get downloadsSectionFailed => 'فشل';

  @override
  String get downloadsSectionCancelled => 'ملغاة';

  @override
  String get downloadsSectionPaused => 'موقوفة مؤقتاً';

  @override
  String get chapterDownloadPause => 'إيقاف التنزيل مؤقتاً';

  @override
  String get chapterDownloadResume => 'استئناف التنزيل';

  @override
  String get chapterDownloadPaused => 'موقوف مؤقتاً';

  @override
  String get downloadsBulkPauseTooltip => 'إيقاف الكل مؤقتاً لهذه الرواية';

  @override
  String get downloadsBulkResumeTooltip => 'استئناف الكل لهذه الرواية';

  @override
  String get downloadsSectionDone => 'اكتملت';

  @override
  String get downloadsClearCompleted => 'مسح المكتمل';

  @override
  String get downloadsClearCompletedConfirmTitle => 'مسح التنزيلات المكتملة؟';

  @override
  String get downloadsClearCompletedConfirmBody =>
      'ستُحذف جميع الملفات المُنزَّلة المكتملة. يمكنك إعادة التنزيل لاحقًا.';

  @override
  String downloadsChapterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فصل',
      many: '$count فصلًا',
      few: '$count فصول',
      two: 'فصلان',
      one: 'فصل واحد',
      zero: 'لا فصول',
    );
    return '$_temp0';
  }

  @override
  String get downloadsBulkDeleteTooltip => 'حذف كل التنزيلات لهذه الرواية';

  @override
  String get downloadsBulkCancelTooltip => 'إلغاء الكل لهذه الرواية';

  @override
  String get downloadsBulkRetryTooltip => 'إعادة المحاولة للكل في هذه الرواية';

  @override
  String get downloadsRemoveEntry => 'إزالة من القائمة';

  @override
  String get downloadsBulkRemoveEntries => 'إزالة هذه من القائمة';

  @override
  String get downloadsBulkDeleteConfirmTitle => 'حذف كل التنزيلات؟';

  @override
  String downloadsBulkDeleteConfirmBody(String novelTitle) {
    return 'ستُحذف جميع الفصول المُنزَّلة لـ\"$novelTitle\". يمكنك إعادة تنزيلها لاحقًا.';
  }

  @override
  String get routeNotFound => 'الصفحة غير موجودة';

  @override
  String get routeNotFoundGoHome => 'الذهاب إلى المكتبة';

  @override
  String get errorNoConnection =>
      'لا يوجد اتصال بالإنترنت. تحقّق من اتصالك وحاول مرة أخرى.';

  @override
  String get networkRetrying => 'إعادة المحاولة…';

  @override
  String get cloudflareTitle => 'محمي بواسطة Cloudflare';

  @override
  String get cloudflareBody =>
      'هذا المصدر محمي بفحص Cloudflare. اجتزه مرة واحدة في متصفّحك، ثم انسخ كوكي cf_clearance منه إلى الحقل أدناه — يُملأ User-Agent لمتصفّحك تلقائيًا.';

  @override
  String get cloudflareSolve => 'التحقّق في المتصفّح';

  @override
  String get cloudflareOpenInBrowser => 'فتح في المتصفّح';

  @override
  String get cloudflareStep1 =>
      '١. افتح الموقع في متصفّحك وانتظر حتى ينتهي فحص \"Just a moment…\".';

  @override
  String get cloudflareStep2 =>
      '٢. انسخ كوكي cf_clearance: اضغط F12، وافتح Application ← Cookies، واختر الموقع، وانسخ القيمة المجاورة لـ cf_clearance.';

  @override
  String get cloudflareStep3 =>
      '٣. يُملأ User-Agent لمتصفّحك تلقائيًا عند فتح الموقع بالزر أعلاه، ويمكنك تركه فارغًا ليُستخدم User-Agent التطبيق (الإعدادات ← متقدّم).';

  @override
  String get cloudflareClearanceLabel => 'قيمة كوكي cf_clearance';

  @override
  String get cloudflareUserAgentLabel => 'User-Agent لمتصفّحك (اختياري)';

  @override
  String get cloudflareTest => 'اختبار الاتصال';

  @override
  String get cloudflareApply => 'حفظ وإعادة المحاولة';

  @override
  String get cloudflareTestSuccess => 'بيانات التحقّق تعمل — تم تجاوز الفحص.';

  @override
  String get cloudflareTestStillChallenged =>
      'ما زال الفحص قائمًا — تأكّد من تطابق الكوكي وUser-Agent مع المتصفّح الذي تجاوزت الفحص فيه.';

  @override
  String get cloudflareTestNetworkError =>
      'تعذّر الوصول إلى المصدر للاختبار. تحقّق من اتصالك.';

  @override
  String get cloudflareMissingFields => 'الصق قيمة cf_clearance أولًا.';

  @override
  String get cloudflareCouldNotOpen => 'تعذّر فتح متصفّح على هذا الجهاز.';

  @override
  String get cloudflareWebViewHint =>
      'أكمل الفحص بالأسفل — ستُغلق هذه النافذة تلقائيًا بمجرّد تجاوزه.';

  @override
  String get cloudflareApplying => 'جارٍ التطبيق…';

  @override
  String get settingsBackup => 'النسخ الاحتياطي والاستعادة';

  @override
  String get settingsBackupSubtitle => 'تصدير مكتبتك، النسخ التلقائي';

  @override
  String get backupManualSection => 'النسخ والاستعادة';

  @override
  String get backupExportAction => 'تصدير نسخة احتياطية';

  @override
  String get backupExportSubtitle => 'احفظ نسخة يمكنك الاحتفاظ بها في أي مكان';

  @override
  String get backupExportTitle => 'حفظ النسخة الاحتياطية';

  @override
  String get backupExportDone => 'تم حفظ النسخة الاحتياطية';

  @override
  String get backupExportFailed => 'تعذر حفظ النسخة الاحتياطية.';

  @override
  String get backupRestoreAction => 'استعادة من ملف';

  @override
  String get backupRestoreSubtitle => 'دمج نسخة احتياطية في هذا الجهاز';

  @override
  String get backupRestoreTitle => 'اختر نسخة احتياطية';

  @override
  String get backupRestoreConfirmTitle => 'استعادة هذه النسخة؟';

  @override
  String get backupRestoreConfirmBody =>
      'ستبقى مكتبتك الحالية كما هي. سيُضاف ما هو موجود في النسخة وغير موجود هنا، والفصول التي قرأتها ستظل مقروءة.';

  @override
  String backupRestoreDone(int novels, int chapters) {
    return 'تمت استعادة $novels رواية و$chapters فصلاً';
  }

  @override
  String get backupRestoreFailed => 'تعذرت قراءة ملف النسخة الاحتياطية.';

  @override
  String get backupMissingPluginsTitle => 'بعض المصادر غير مثبّتة';

  @override
  String backupMissingPluginsBody(String plugins) {
    return 'ثبّت هذه المصادر لقراءة الروايات التي جاءت مع هذه النسخة:\n\n$plugins';
  }

  @override
  String get backupAutoSection => 'النسخ الاحتياطي التلقائي';

  @override
  String get backupFrequencyOff => 'إيقاف';

  @override
  String get backupFrequencyDaily => 'يوميًا';

  @override
  String get backupFrequencyWeekly => 'أسبوعيًا';

  @override
  String get backupRunNow => 'انسخ الآن';

  @override
  String get backupNeverRun => 'لا توجد نسخة تلقائية بعد';

  @override
  String backupLastRun(String when) {
    return 'آخر نسخة $when';
  }

  @override
  String get backupSavedLocal => 'تم حفظ النسخة على هذا الجهاز';

  @override
  String backupStoredCopies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count نسخة محفوظة',
      many: '$count نسخة محفوظة',
      few: '$count نسخ محفوظة',
      two: 'نسختان محفوظتان',
      one: 'نسخة محفوظة واحدة',
      zero: 'لا نسخ محفوظة',
    );
    return '$_temp0';
  }

  @override
  String get backupStoredCopiesSubtitle => 'تُحذف النسخ القديمة تلقائيًا';

  @override
  String get backupContentsSection => 'ما الذي يُنسخ';

  @override
  String get backupContentsBody =>
      'مكتبتك وتقدّم القراءة والإشارات المرجعية والفئات والسجل وقائمة المصادر والإعدادات.\n\nالفصول المنزّلة والأغلفة غير مضمّنة — يمكن تنزيلها مجددًا، وتضمينها سيجعل النسخ ضخمة. لا تُنسخ ملفات تعريف الارتباط الخاصة بتسجيل الدخول أبدًا.';

  @override
  String get backupUninstallWarning =>
      'تُحفظ النسخ التلقائية داخل التطبيق، لذا ستُحذف إذا أزلت التطبيق. استخدم تصدير نسخة احتياطية للاحتفاظ بنسخة في مكان آمن.';

  @override
  String get commonOk => 'حسنًا';

  @override
  String browseExtensionEnabled(String name) {
    return 'تم تفعيل $name';
  }

  @override
  String get browseExtensionUninstall => 'إزالة';

  @override
  String browseExtensionUninstallTitle(String name) {
    return 'إزالة $name؟';
  }

  @override
  String get browseExtensionUninstallBody =>
      'الروايات التي أضفتها من هذا المصدر ستبقى في مكتبتك، لكن لن تتمكّن من قراءة فصول جديدة حتى تعيد تثبيته.';

  @override
  String browseExtensionUninstalled(String name) {
    return 'تمت إزالة $name';
  }

  @override
  String get browseDevInstall => 'تثبيت مصدر تجريبي (مطوّر)';

  @override
  String get browseDevInstallDone => 'تم تثبيت المصدر التجريبي';

  @override
  String get browseDevInstallFailed => 'تعذر تثبيت المصدر التجريبي.';

  @override
  String get commonRetry => 'إعادة المحاولة';

  @override
  String get browseExtensionsEmpty => 'لا توجد إضافات مثبّتة بعد.';

  @override
  String get settingsLoadFailed => 'تعذر تحميل هذه الإعدادات.';

  @override
  String get categoriesLoadFailed => 'تعذر تحميل الفئات.';

  @override
  String get migrateLoadSourcesFailed => 'تعذر تحميل مصادرك.';

  @override
  String get migrateLoadNovelsFailed => 'تعذر تحميل الروايات من هذا المصدر.';

  @override
  String get pluginReposLoadFailed => 'تعذر تحميل المستودعات.';

  @override
  String get availablePluginsLoadFailed => 'تعذر تحميل الإضافات المتاحة.';

  @override
  String get downloadsLocationCurrent => 'مجلد التخزين';

  @override
  String get downloadsLocationNotSet => 'اختر مجلدًا';

  @override
  String get downloadsLocationChanged => 'تم تحديث مجلد التخزين';

  @override
  String get downloadsLocationFailed => 'تعذر تعيين هذا المجلد.';

  @override
  String get downloadsRescanAction => 'البحث عن الفصول المنزّلة';

  @override
  String get downloadsRescanSubtitle =>
      'مطابقة الملفات الموجودة في المجلد مع مكتبتك';

  @override
  String downloadsRescanDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم العثور على $count فصل',
      many: 'تم العثور على $count فصلاً',
      few: 'تم العثور على $count فصول',
      two: 'تم العثور على فصلين',
      one: 'تم العثور على فصل واحد',
      zero: 'لم يتم العثور على فصول جديدة',
    );
    return '$_temp0';
  }

  @override
  String get downloadsRescanFailed => 'تعذر فحص المجلد.';

  @override
  String get browseLoadSourcesFailed => 'تعذر تحميل مصادرك.';

  @override
  String get browseSourcesEmptyTitle => 'لا توجد مصادر مثبّتة';

  @override
  String get browseSourcesEmptyBody =>
      'ثبّت مصدرًا لاستكشاف الروايات وقراءتها.';

  @override
  String get browseSourcesEmptyCta => 'تصفّح الإضافات';

  @override
  String get browseInstalledSection => 'المثبّتة';

  @override
  String get browseSearchExtensions => 'بحث في الإضافات';

  @override
  String get browseSearchExtensionsHint => 'ابحث في الإضافات المثبّتة';

  @override
  String get browseManageExtension => 'إدارة الإضافة';

  @override
  String get browseExtensionDisable => 'تعطيل';

  @override
  String get browseExtensionEnable => 'تفعيل';

  @override
  String browseExtensionDisabled(String name) {
    return 'تم تعطيل $name';
  }

  @override
  String get settingsDownloads => 'التنزيلات';

  @override
  String get settingsDownloadsSubtitle => 'موقع التخزين، تصدير الفصول';

  @override
  String get downloadsLocationSection => 'موقع التخزين';

  @override
  String get downloadsLocationNote =>
      'تُحفظ الفصول كملفات نصية في هذا المجلد، لذا يمكنك فتحها في أي مكان. وستبقى هناك إذا أزلت التطبيق.';

  @override
  String get backupFolderNote =>
      'تُحفظ النسخ الاحتياطية في مجلد التخزين بجانب فصولك، لذا تبقى بعد إزالة التطبيق. على أندرويد عليك اختيار ذلك المجلد أولاً.';

  @override
  String get pluginErrorBannerBody =>
      'هذا المصدر لا يستجيب بشكل صحيح — قد يكون معطّلًا أو قديمًا.';

  @override
  String get pluginErrorDisable => 'تعطيل المصدر';

  @override
  String get pluginErrorDisabled =>
      'تم تعطيل المصدر. يمكنك تفعيله من تصفّح ← الإضافات.';

  @override
  String get readerSettingsReadingSection => 'القراءة';

  @override
  String get readerSettingsKeepScreenOn => 'إبقاء الشاشة مضاءة';

  @override
  String get readerSettingsKeepScreenOnSubtitle =>
      'تبقى مضاءة أثناء القراءة، وتنطفئ بعد ١٠ دقائق دون لمس';

  @override
  String get readerSettingsImmersive => 'ملء الشاشة';

  @override
  String get readerSettingsImmersiveSubtitle =>
      'إخفاء شريط الحالة وشريط التنقل أيضًا. اسحب من الحافة لإظهارهما.';

  @override
  String get readerSettingsShowProgress => 'إظهار التقدم';

  @override
  String get readerSettingsShowProgressSubtitle =>
      'نسبة ما قرأته بجانب عدّاد الفصول';

  @override
  String get errorDownloadedOnlyMode =>
      'وضع المحتوى المنزَّل فقط مُفعَّل، لذا لم يتم جلب أي شيء. عطِّله من الإعدادات لتحميل هذا من المصدر.';

  @override
  String get settingsGeneralSection => 'عام';

  @override
  String get settingsIncognitoMode => 'وضع التصفح المتخفي';

  @override
  String get settingsIncognitoModeSubtitle =>
      'عدم تسجيل السجل أو تقدّم القراءة أو موضعك في الفصل';

  @override
  String get settingsDownloadedOnlyMode => 'المنزَّل فقط';

  @override
  String get settingsDownloadedOnlySubtitle =>
      'إخفاء الروايات التي لا يوجد منها شيء محفوظ، وعدم الجلب من المصدر أبدًا';

  @override
  String get settingsParallelDownloads => 'المصادر المتزامنة';

  @override
  String get settingsParallelDownloadsSubtitle =>
      'عدد المصادر المختلفة التي تُنزَّل في وقت واحد.';

  @override
  String get settingsParallelChapters => 'الفصول المتزامنة';

  @override
  String get settingsParallelChaptersSubtitle =>
      'عدد الفصول التي تُنزَّل في وقت واحد من المصدر نفسه. قلّلها إذا كان المصدر يحدّ من الطلبات أو يطلب تحقق Cloudflare.';

  @override
  String get settingsDownloadAhead => 'التنزيل المسبق';

  @override
  String get settingsDownloadAheadSubtitle =>
      'وضع الفصول التالية في قائمة التنزيل أثناء القراءة. الإيقاف يبقي التنزيل يدويًا.';

  @override
  String get settingsDownloadAheadOff => 'مغلق';

  @override
  String get moreUpcoming => 'القادم';

  @override
  String get moreUpcomingSubtitle => 'متى تتوقع مكتبتك فصولها التالية';

  @override
  String get upcomingTitle => 'القادم';

  @override
  String get upcomingEmptyTitle => 'لا يوجد شيء مجدول بعد';

  @override
  String get upcomingEmptyBody =>
      'حدِّث مكتبتك وسيحسب ورق عدد مرات تحديث كل رواية.';

  @override
  String get upcomingBucketOverdue => 'كان متوقعًا';

  @override
  String get upcomingBucketToday => 'اليوم';

  @override
  String get upcomingBucketTomorrow => 'غدًا';

  @override
  String get upcomingBucketThisWeek => 'هذا الأسبوع';

  @override
  String get upcomingBucketLater => 'لاحقًا';

  @override
  String upcomingEveryNDays(Object days) {
    return 'كل $days يوم تقريبًا';
  }

  @override
  String get upcomingEveryDay => 'كل يوم تقريبًا';

  @override
  String get upcomingEstimateNote =>
      'تُحسب التقديرات من تاريخ إصدار كل رواية، لذا تتحسن كلما وصلت فصول أكثر.';

  @override
  String get aboutDebugInfo => 'معلومات التشخيص';

  @override
  String get aboutDebugInfoSubtitle =>
      'انسخ الإصدارات والمصادر المثبتة لتقرير خطأ';

  @override
  String get aboutDebugInfoCopied => 'تم نسخ معلومات التشخيص';

  @override
  String get aboutPluginDisclaimer =>
      'المصادر إضافات يكتبها أشخاص آخرون. لا يصنعها ورق ولا يراجعها ولا يستضيفها، ولا صلة له بالمواقع التي تقرأ منها. لا تثبّت إلا مصادر تثق بها، فأنت المسؤول عمّا تثبّته.';

  @override
  String get settingsKeepReadChapters => 'حذف الفصول المقروءة';

  @override
  String get settingsKeepReadChaptersSubtitle =>
      'وفِّر مساحة بحذف التنزيلات التي أنهيتها. تُحفظ الفصول المعلَّمة دائمًا.';

  @override
  String get settingsKeepReadChaptersOff => 'أبدًا';

  @override
  String get settingsKeepReadChaptersImmediate => 'بمجرد قراءته';

  @override
  String settingsKeepReadChaptersKeep(Object count) {
    return 'إبقاء آخر $count';
  }

  @override
  String get readerImageHidden => 'صورة مخفية';

  @override
  String get readerImageShowThis => 'إظهار هذه الصورة';

  @override
  String get readerImageLoading => 'جارٍ تحميل الصورة…';

  @override
  String get readerImageFailed => 'الصورة غير متاحة';

  @override
  String get settingsDownloadImages => 'تضمين الصور في التنزيلات';

  @override
  String get settingsDownloadImagesSubtitle =>
      'تُحفظ بجانب الفصل؛ تستهلك مساحة أكبر في الروايات الطويلة';

  @override
  String get settingsReaderShowImages => 'إظهار الصور داخل الفصول';

  @override
  String get settingsReaderShowImagesSubtitle =>
      'تحتوي الروايات أحيانًا على خرائط أو رسوم توضيحية';

  @override
  String get readerSettingsClockBattery => 'الساعة والبطارية';

  @override
  String get readerSettingsClockBatterySubtitle =>
      'في وضع ملء الشاشة، اعرض الوقت ومستوى البطارية';

  @override
  String get readerSettingsHideHarakat => 'إخفاء الحركات';

  @override
  String get readerSettingsHideHarakatSubtitle => 'عرض النص العربي بلا تشكيل';

  @override
  String get errorCloudflareBlocked =>
      'حظرك هذا المصدر مؤقتًا — طلبات كثيرة جدًا. انتظر قليلًا قبل المحاولة مرة أخرى؛ لا يوجد اختبار تحقّق لحلّه في هذه الحالة.';

  @override
  String get errorUntrustedPlugin =>
      'تغيَّر كود هذا المصدر منذ تثبيته، لذا لم يُشغَّل. أعد تثبيته من التصفح للموافقة على الإصدار الجديد.';

  @override
  String get settingsRevokePluginTrust => 'إلغاء موافقات المصادر';

  @override
  String get settingsRevokePluginTrustSubtitle =>
      'يجب إعادة تثبيت كل مصدر مثبَّت قبل تشغيله مجددًا';

  @override
  String get settingsRevokePluginTrustDone => 'تم إلغاء موافقات المصادر';

  @override
  String get settingsSecuritySection => 'الأمان';

  @override
  String get moreStats => 'الإحصائيات';

  @override
  String get moreStatsSubtitle => 'ما قرأته ومقدار ما هو محفوظ';

  @override
  String get statsTitle => 'الإحصائيات';

  @override
  String get statsLibrarySection => 'المكتبة';

  @override
  String get statsReadingSection => 'القراءة';

  @override
  String get statsStorageSection => 'التخزين';

  @override
  String get statsNovels => 'الروايات';

  @override
  String get statsSources => 'المصادر';

  @override
  String get statsChapters => 'الفصول';

  @override
  String get statsChaptersRead => 'فصول مقروءة';

  @override
  String get statsCompleted => 'روايات مكتملة';

  @override
  String get statsTimeRead => 'وقت القراءة';

  @override
  String get statsDownloaded => 'فصول منزَّلة';

  @override
  String get statsNoReadingTime => 'ليس بعد';

  @override
  String statsHoursMinutes(Object hours, Object minutes) {
    return '$hoursس $minutesد';
  }

  @override
  String statsMinutes(Object minutes) {
    return '$minutesد';
  }

  @override
  String get libraryFilterDownloaded => 'منزَّلة';

  @override
  String get libraryFilterStarted => 'بدأتها';

  @override
  String get libraryFilterBookmarked => 'معلَّمة';

  @override
  String get libraryFilterTriHint => 'اضغط للتضمين، واضغط مجددًا للاستبعاد';

  @override
  String get settingsSecurity => 'الأمان';

  @override
  String get settingsSecuritySubtitle => 'قفل التطبيق وإخفاؤه من لقطات الشاشة';

  @override
  String get settingsAppLock => 'قفل التطبيق';

  @override
  String get settingsAppLockSubtitle =>
      'طلب بصمتك أو وجهك أو رمز الجهاز لفتح ورق';

  @override
  String get settingsAppLockUnavailable => 'أعد ضبط قفل الشاشة على جهازك أولًا';

  @override
  String get settingsAppLockNever => 'أبدًا';

  @override
  String get settingsAppLockImmediately => 'فورًا';

  @override
  String get settingsAppLockOneMinute => 'بعد دقيقة';

  @override
  String get settingsAppLockFiveMinutes => 'بعد 5 دقائق';

  @override
  String get settingsSecureScreen => 'إخفاء من لقطات الشاشة';

  @override
  String get settingsSecureScreenSubtitle =>
      'يمنع لقطات الشاشة وتسجيلها ومعاينة مبدّل التطبيقات';

  @override
  String get appLockPrompt => 'افتح ورق';

  @override
  String get appLockLocked => 'ورق مقفل';

  @override
  String get appLockUnlockAction => 'فتح';

  @override
  String get statsStorageUsed => 'المساحة المستخدمة';

  @override
  String statsBytes(Object bytes) {
    return '$bytes بايت';
  }

  @override
  String statsKilobytes(Object size) {
    return '$size ك.ب';
  }

  @override
  String statsMegabytes(Object size) {
    return '$size م.ب';
  }

  @override
  String statsGigabytes(Object size) {
    return '$size ج.ب';
  }

  @override
  String get settingsHideInLibrary => 'إخفاء الروايات الموجودة في مكتبتك';

  @override
  String get settingsHideInLibrarySubtitle =>
      'تعرض نتائج التصفح والبحث ما لم تُضفه بعد فقط';

  @override
  String get globalSearchAllInLibrary => 'كل النتائج موجودة في مكتبتك بالفعل';

  @override
  String downloadsReindexRemoved(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فصل لم تعد موجودة على القرص',
      many: '$count فصلًا لم تعد موجودة على القرص',
      few: '$count فصول لم تعد موجودة على القرص',
      two: 'فصلان لم يعودا موجودين على القرص',
      one: 'فصل واحد لم يعد موجودًا على القرص',
      zero: 'لا فصول مفقودة',
    );
    return '$_temp0';
  }

  @override
  String get downloadsReindexNothing => 'كل شيء متطابق بالفعل';

  @override
  String downloadsReindexDuplicates(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم حذف $count ملف مكرر',
      many: 'تم حذف $count ملفًا مكررًا',
      few: 'تم حذف $count ملفات مكررة',
      two: 'تم حذف ملفين مكررين',
      one: 'تم حذف ملف مكرر واحد',
      zero: 'لا ملفات مكررة',
    );
    return '$_temp0';
  }

  @override
  String get settingsAutoCheck => 'فحص مجلد التنزيلات';

  @override
  String get settingsAutoCheckSubtitle =>
      'اكتشاف الفصول التي أضفتها أو حذفتها خارج التطبيق';

  @override
  String get settingsAutoCheckNever => 'عند الطلب فقط';

  @override
  String get settingsAutoCheckLaunch => 'عند كل تشغيل';

  @override
  String get settingsAutoCheckHourly => 'كل ساعة';

  @override
  String get settingsAutoCheckDaily => 'يوميًا';

  @override
  String get settingsStorageSection => 'الذاكرة المؤقتة والكوكيز';

  @override
  String get settingsClearCookies => 'مسح الكوكيز';

  @override
  String get settingsClearCookiesSubtitle =>
      'يسجّل خروجك من كل المصادر. جرّب هذا عندما يبدأ مصدر بالفشل دون سبب واضح.';

  @override
  String get settingsClearWebView => 'مسح بيانات المتصفح';

  @override
  String get settingsClearWebViewSubtitle =>
      'يحتفظ المتصفح داخل التطبيق بكوكيز وذاكرة مؤقتة خاصة به منفصلة عمّا سبق';

  @override
  String get settingsClearCache => 'مسح الذاكرة المؤقتة';

  @override
  String get settingsClearCacheSubtitle =>
      'يفرّغ مساحة بحذف الصور المخزّنة مؤقتاً. التنزيلات والمكتبة والسجل وتسجيلات الدخول تبقى كما هي.';

  @override
  String get settingsCleared => 'تم المسح';

  @override
  String get settingsClearFailed => 'تعذّر المسح.';

  @override
  String get moreSectionLibrary => 'قراءتك';

  @override
  String get moreSectionApp => 'التطبيق';

  @override
  String get moreSettingsSubtitle => 'المظهر والقارئ والتنزيلات والأمان';

  @override
  String get bannerDownloadedOnly => 'المنزَّل فقط';

  @override
  String get bannerIncognito => 'التصفح المتخفي';

  @override
  String get bannerReindexing => 'جارٍ فحص مجلد التنزيلات…';

  @override
  String downloadsReindexImported(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تمت استعادة $count رواية من الملفات',
      many: 'تمت استعادة $count رواية من الملفات',
      few: 'تمت استعادة $count روايات من الملفات',
      two: 'تمت استعادة روايتين من الملفات',
      one: 'تمت استعادة رواية واحدة من الملفات',
      zero: 'لا روايات مستعادة',
    );
    return '$_temp0';
  }

  @override
  String get localSourceName => 'ملفاتي';

  @override
  String get settingsLocalScan => 'استيراد رواياتي';

  @override
  String get settingsLocalScanSubtitle =>
      'ضع مجلدًا من فصول .txt في مجلد local ليظهر في مكتبتك';

  @override
  String settingsLocalScanDone(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم استيراد $count رواية',
      many: 'تم استيراد $count رواية',
      few: 'تم استيراد $count روايات',
      two: 'تم استيراد روايتين',
      one: 'تم استيراد رواية واحدة',
      zero: 'لم يتم العثور على روايات في مجلد local',
    );
    return '$_temp0';
  }

  @override
  String get browseOnThisDevice => 'على هذا الجهاز';

  @override
  String get browseMyFiles => 'ملفاتي';

  @override
  String get browseMyFilesEmpty => 'اقرأ فصولك الخاصة — دون الحاجة لإضافة';

  @override
  String browseMyFilesCount(num chapters, num novels) {
    String _temp0 = intl.Intl.pluralLogic(
      novels,
      locale: localeName,
      other: '$novels رواية',
      many: '$novels رواية',
      few: '$novels روايات',
      two: 'روايتان',
      one: 'رواية واحدة',
      zero: 'لا روايات',
    );
    String _temp1 = intl.Intl.pluralLogic(
      chapters,
      locale: localeName,
      other: '$chapters فصل',
      many: '$chapters فصلًا',
      few: '$chapters فصول',
      two: 'فصلان',
      one: 'فصل واحد',
      zero: 'لا فصول',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get localSourceTitle => 'ملفاتي';

  @override
  String get localSourceHowTo => 'كيفية إضافة الروايات';

  @override
  String get localSourceHowToBody =>
      'في مجلد التخزين، أنشئ مجلدًا باسم local. بداخله مجلد لكل رواية — واسمه يصبح العنوان. ضع الفصول كملفات ‎.txt‎؛ تُقرأ حسب ترتيب الاسم، لذا رقّمها.';

  @override
  String get localSourceOptional =>
      'اختياري: ملف cover.jpg للغلاف، وملف details.json للمؤلف والوصف والتصنيفات.';

  @override
  String get localSourceImport => 'البحث عن ملفات جديدة';

  @override
  String get localSourceEmptyTitle => 'لا توجد روايات بعد';

  @override
  String get extensionUpdatesSection => 'تحديث متوفر';

  @override
  String get extensionUpdatesUpdateAll => 'تحديث الكل';

  @override
  String extensionUpdatesDone(int count) {
    return 'تم تحديث $count إضافة.';
  }

  @override
  String extensionUpdatesPartial(int done, int total) {
    return 'تم تحديث $done من $total — فشل البعض.';
  }

  @override
  String browseExtensionsNoMatch(String query) {
    return 'لا توجد إضافات تطابق “$query”.';
  }

  @override
  String get sourceNotResponding => 'لا يستجيب';

  @override
  String get migrateLeadIn =>
      'نقل رواية إلى مصدر آخر يحافظ على مكانها في مكتبتك — الفصول المقروءة والعلامات والتصنيفات تنتقل معها. اختر المصدر الذي تنتقل منه.';

  @override
  String get migrateSourcesInLibrary => 'المصادر في مكتبتك';

  @override
  String get settingsNavStyle => 'شكل التنقل';

  @override
  String get navStyleAnchored => 'مثبّت';

  @override
  String get navStyleAnchoredSubtitle =>
      'بعرض الشاشة، مستقر على الحافة السفلية';

  @override
  String get navStyleFloating => 'عائم';

  @override
  String get navStyleFloatingSubtitle => 'شريط عائم فوق الصفحة';

  @override
  String get settingsNavLabels => 'تسميات التنقل';

  @override
  String get navLabelsAll => 'كل التبويبات';

  @override
  String get navLabelsSelected => 'التبويب المحدد فقط';

  @override
  String get navLabelsBeside => 'بجانب الأيقونة، للتبويب النشط فقط';

  @override
  String get navLabelsNone => 'بدون تسميات';

  @override
  String get settingsNavTabs => 'تبويبات التنقل';

  @override
  String get settingsNavShowUpdates => 'إظهار التحديثات';

  @override
  String get settingsNavShowHistory => 'إظهار السجل';

  @override
  String get settingsNavTabsHint => 'التبويبات المخفية تبقى متاحة من المزيد.';

  @override
  String get browseManageRepos => 'مستودعات الإضافات';

  @override
  String get settingsExtensionRepos => 'مستودعات الإضافات';

  @override
  String get settingsExtensionReposSubtitle => 'من أين تُثبَّت الإضافات';

  @override
  String get onboardingWelcomeTitle => 'مرحبًا بك في ورق';

  @override
  String get onboardingWelcomeBody =>
      'قارئ للروايات الإلكترونية، بمصادر تختارها أنت. أربع خطوات قصيرة وتبدأ القراءة.';

  @override
  String get onboardingNext => 'التالي';

  @override
  String get onboardingBack => 'رجوع';

  @override
  String get onboardingFinish => 'ابدأ القراءة';

  @override
  String onboardingStepOf(int current, int total) {
    return 'الخطوة $current من $total';
  }

  @override
  String get onboardingLanguageTitle => 'اختر لغتك';

  @override
  String get onboardingLanguageBody =>
      'هذا يغيّر التطبيق لا الروايات التي تقرأها. العربية تعرض الواجهة كاملة من اليمين إلى اليسار.';

  @override
  String get onboardingThemeTitle => 'اختر المظهر';

  @override
  String get onboardingThemeBody =>
      'يمكنك تغييره في أي وقت من الإعدادات، مع ألوان منفصلة للقارئ نفسه.';

  @override
  String get onboardingStorageTitle => 'اختر مكان الملفات';

  @override
  String get onboardingStorageBodyAndroid =>
      'الفصول المنزّلة والنسخ الاحتياطية والروايات التي تضيفها بنفسك تُحفظ في مجلد تختاره. يطلب أندرويد منك منح الإذن للوصول إليه — لا يستطيع ورق القراءة أو الكتابة في أي مكان آخر.';

  @override
  String get onboardingStorageBodyDesktop =>
      'الفصول المنزّلة والنسخ الاحتياطية والروايات التي تضيفها بنفسك تُحفظ هنا. يمكنك نقلها لاحقًا من الإعدادات.';

  @override
  String get onboardingStorageChoose => 'اختر مجلدًا';

  @override
  String get onboardingStorageChange => 'تغيير المجلد';

  @override
  String get onboardingStorageChosen => 'تم تحديد المجلد';

  @override
  String get onboardingStorageSkip => 'أعدّه لاحقًا';

  @override
  String get onboardingStorageSkipNote =>
      'التنزيل والنسخ الاحتياطي وملفاتك الخاصة تبقى غير متاحة حتى تختار مجلدًا.';

  @override
  String get onboardingStorageFailed =>
      'تعذّر فتح منتقي المجلدات على هذا الجهاز.';

  @override
  String get onboardingSourcesTitle => 'أضف مصدرًا';

  @override
  String get onboardingSourcesBody =>
      'يأتي ورق بلا مصادر. تأتي الإضافات من مستودعات — رابط لقائمة يتولّاها شخص ما. أضف واحدًا الآن، أو استعد نسخة احتياطية تحتوي مصادرك.';

  @override
  String get onboardingSourcesAddRepo => 'أضف مستودعًا';

  @override
  String get onboardingSourcesRestore => 'استعادة نسخة احتياطية';

  @override
  String get onboardingSourcesLater =>
      'يمكنك فعل أيٍّ من هذين لاحقًا من التصفح أو الإعدادات.';

  @override
  String get settingsRunSetupAgain => 'إعادة تشغيل الإعداد الأولي';

  @override
  String get settingsRunSetupAgainSubtitle => 'اللغة والمظهر والمجلد والمصادر';

  @override
  String get onboardingAppUpdatesTitle => 'التحديثات من داخل ورق';

  @override
  String get onboardingAppUpdatesBody =>
      'ليثبّت ورق إصداراته الجديدة بنفسه، يحتاج إذن أندرويد بتثبيت التطبيقات. اسمح به مرة واحدة هنا.';

  @override
  String get onboardingAppUpdatesWhatFor => 'كيف تعمل التحديثات';

  @override
  String get onboardingAppUpdatesDownload =>
      'تُنزَّل الإصدارات الجديدة داخل ورق، من إصداراته على GitHub';

  @override
  String get onboardingAppUpdatesSigned =>
      'لا يُثبَّت إلا إصدار وقّعه مطوّر ورق';

  @override
  String get onboardingAppUpdatesAllow => 'السماح بالتثبيت';

  @override
  String get onboardingAppUpdatesGranted => 'يستطيع ورق تثبيت تحديثاته';

  @override
  String get onboardingAppUpdatesDenied =>
      'لم يُسمح بعد. سيطلب ورق الإذن مرة أخرى حين يتوفر تحديث.';

  @override
  String get onboardingAppUpdatesUnavailable =>
      'لا تستطيع هذه النسخة من ورق تثبيت تحديثاتها بنفسها؛ ستفتح صفحة التنزيل بدلًا من ذلك.';

  @override
  String get onboardingNotificationsTitle => 'ابقَ على اطلاع';

  @override
  String get onboardingNotificationsBody =>
      'يستطيع ورق إخبارك عند وصول فصول جديدة لروايات مكتبتك، وعند انتهاء التنزيلات. لا شيء غير ذلك.';

  @override
  String get onboardingNotificationsAllow => 'السماح بالإشعارات';

  @override
  String get onboardingNotificationsGranted => 'تم السماح بالإشعارات';

  @override
  String get onboardingNotificationsDenied =>
      'لم يُسمح — يمكنك تفعيلها لاحقًا من إعدادات أندرويد.';

  @override
  String get onboardingNotificationsWhatFor => 'ما الذي ستصلك به';

  @override
  String get onboardingNotificationsNewChapters => 'فصول جديدة في مكتبتك';

  @override
  String get onboardingNotificationsProgress => 'تقدّم التحديث والتنزيل';

  @override
  String get onboardingNotificationsSkip => 'لا، شكرًا';

  @override
  String get settingsNotifications => 'التحديثات والإشعارات';

  @override
  String get settingsNotificationsSubtitle =>
      'تحديث المكتبة والفصول الجديدة والفحص في الخلفية';

  @override
  String get settingsNotificationsBlocked =>
      'الإشعارات معطّلة لتطبيق ورق من إعدادات أندرويد.';

  @override
  String get settingsNotifyNewChapters => 'الفصول الجديدة';

  @override
  String get settingsNotifyNewChaptersSubtitle =>
      'عند إضافة فصول لرواية في مكتبتك';

  @override
  String get settingsNotifyDownloads => 'التنزيلات';

  @override
  String get settingsNotifyDownloadsSubtitle => 'عند انتهاء التنزيلات أو فشلها';

  @override
  String get settingsAutoUpdate => 'فحص المكتبة تلقائيًا';

  @override
  String get settingsAutoUpdateSubtitle => 'كم مرة يبحث ورق عن فصول جديدة';

  @override
  String get autoUpdateNever => 'أبدًا';

  @override
  String get autoUpdateEvery12h => 'كل ١٢ ساعة';

  @override
  String get autoUpdateDaily => 'يوميًا';

  @override
  String get autoUpdateEvery2Days => 'كل يومين';

  @override
  String get autoUpdateWeekly => 'أسبوعيًا';

  @override
  String get settingsAutoUpdateRestrictions => 'فقط عندما';

  @override
  String get settingsAutoUpdateWifi => 'متصل بـ Wi-Fi';

  @override
  String get settingsAutoUpdateWifiSubtitle =>
      'لا تفحص أبدًا عبر بيانات الجوال';

  @override
  String get settingsAutoUpdateCharging => 'قيد الشحن';

  @override
  String get settingsAutoUpdateChargingSubtitle =>
      'انتظر حتى يُوصَّل الجهاز بالشاحن';

  @override
  String get settingsAutoUpdateNote =>
      'أندرويد هو من يقرّر توقيت الفحص في الخلفية بالضبط، لذا قد يتأخر عن المدة التي تختارها.';

  @override
  String get settingsCleanupDatabase => 'تنظيف قاعدة البيانات';

  @override
  String get settingsCleanupDatabaseSubtitle =>
      'إزالة الروايات التي تصفّحتها فقط';

  @override
  String get settingsCleanupNothing => 'لا شيء للتنظيف.';

  @override
  String settingsCleanupConfirm(int novels, int chapters) {
    return 'إزالة $novels رواية و$chapters فصلًا محفوظًا؟ كل ما قرأته أو نزّلته أو له سجل يبقى كما هو.';
  }

  @override
  String settingsCleanupDone(int novels) {
    return 'تمت إزالة $novels رواية.';
  }

  @override
  String get notificationChannelNewChapters => 'فصول جديدة';

  @override
  String get notificationChannelNewChaptersDescription =>
      'فصول جديدة عُثر عليها لروايات في مكتبتك.';

  @override
  String get notificationChannelProgress => 'التحقق من التحديثات';

  @override
  String get notificationChannelProgressDescription =>
      'شريط التقدّم الذي يظهر أثناء فحص مكتبتك.';

  @override
  String get notificationChannelDownloads => 'التنزيلات';

  @override
  String get notificationChannelDownloadsDescription =>
      'اكتمال التنزيلات وإخفاقها.';

  @override
  String get notificationNewChaptersTitle => 'فصول جديدة';

  @override
  String notificationMoreChapters(int count) {
    return '+ $count أخرى';
  }

  @override
  String notificationChapterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فصل',
      many: '$count فصلًا',
      few: '$count فصول',
      two: 'فصلان',
      one: 'فصل واحد',
      zero: 'لا فصول',
    );
    return '$_temp0';
  }

  @override
  String notificationNovelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count رواية',
      many: '$count رواية',
      few: '$count روايات',
      two: 'روايتان',
      one: 'رواية واحدة',
      zero: 'لا روايات',
    );
    return '$_temp0';
  }

  @override
  String notificationNewChaptersSummary(String chapters, String novels) {
    return '$chapters في $novels';
  }

  @override
  String get notificationSweepFailedTitle => 'لم تستجب بعض المصادر';

  @override
  String notificationSweepFailedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تعذّر فحص $count رواية',
      many: 'تعذّر فحص $count رواية',
      few: 'تعذّر فحص $count روايات',
      two: 'تعذّر فحص روايتين',
      one: 'تعذّر فحص رواية واحدة',
      zero: 'لم يتعذّر فحص أي رواية',
    );
    return '$_temp0';
  }

  @override
  String get notificationDownloading => 'جارٍ التنزيل';

  @override
  String get notificationDownloadsFinished => 'اكتملت التنزيلات';

  @override
  String get notificationDownloadsFinishedWithErrors =>
      'اكتملت التنزيلات مع أخطاء';

  @override
  String notificationDownloadsDoneBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'نُزِّل $count فصل',
      many: 'نُزِّل $count فصلًا',
      few: 'نُزِّلت $count فصول',
      two: 'نُزِّل فصلان',
      one: 'نُزِّل فصل واحد',
      zero: 'لم يُنزَّل أي فصل',
    );
    return '$_temp0';
  }

  @override
  String notificationDownloadsPartialBody(int completed, int failed) {
    return 'نُزِّل $completed، وفشل $failed';
  }

  @override
  String libraryUpdateProgressTitle(int done, int total) {
    return 'جارٍ التحقق من التحديثات ($done/$total)';
  }

  @override
  String libraryUpdateProgress(int done, int total) {
    return 'جارٍ التحقق: $done من $total';
  }

  @override
  String get libraryUpdateStarting => 'جارٍ التحضير…';

  @override
  String get libraryUpdateStarted => 'جارٍ البحث عن فصول جديدة في مكتبتك';

  @override
  String get libraryUpdateCategoryStarted =>
      'جارٍ البحث عن فصول جديدة في هذه الفئة';

  @override
  String get libraryUpdateAlreadyRunning => 'هناك تحديث قيد التشغيل بالفعل';

  @override
  String get libraryUpdateDownloadedOnly =>
      'وضع «المنزَّل فقط» مفعّل، لذا لا يمكن التحقق من المكتبة.';

  @override
  String get libraryUpdateStartFailed => 'تعذّر بدء التحديث.';

  @override
  String get libraryUpdateCancel => 'إيقاف التحقق';

  @override
  String get libraryUpdateCancelling => 'جارٍ الإيقاف…';

  @override
  String get updatesViewErrors => 'عرض';

  @override
  String get updateErrorsTitle => 'أخطاء التحديث';

  @override
  String get updateErrorsCheckAgain => 'التحقق مجددًا';

  @override
  String get updateErrorsEmptyTitle => 'لا توجد أخطاء';

  @override
  String get updateErrorsEmptyBody => 'فُحصت كل الروايات في آخر تحديث.';

  @override
  String get updateErrorsLoadFailed => 'تعذّر تحميل الأخطاء.';

  @override
  String get updateErrorKindConnection => 'لا يوجد اتصال بالإنترنت';

  @override
  String get updateErrorKindCloudflareChallenge => 'مطلوب فحص أمني';

  @override
  String get updateErrorKindCloudflareBlocked => 'محظور من الموقع';

  @override
  String get updateErrorKindSourceMissing => 'المصدر غير مثبّت';

  @override
  String get updateErrorKindSourceDisabled => 'المصدر معطّل';

  @override
  String get updateErrorKindSourceUntrusted => 'يجب إعادة تثبيت المصدر';

  @override
  String get updateErrorKindTimeout => 'انتهت المهلة';

  @override
  String get updateErrorKindSource => 'خطأ من المصدر';

  @override
  String get updateErrorKindOther => 'أخطاء أخرى';

  @override
  String get settingsLibraryUpdate => 'تحديث المكتبة';

  @override
  String get settingsSmartUpdateNote =>
      'تنطبق على كل تحديث، سواء بدأته بنفسك أو جرى تلقائيًا.';

  @override
  String get settingsSmartSkipUnread =>
      'تخطّي الروايات ذات الفصول غير المقروءة';

  @override
  String get settingsSmartSkipNotStarted => 'تخطّي الروايات التي لم تبدأها';

  @override
  String get settingsSmartSkipCompleted => 'تخطّي الروايات المكتملة';

  @override
  String get settingsSmartSkipNotDue => 'توقّع موعد الفصل التالي';

  @override
  String get settingsSmartSkipNotDueSubtitle =>
      'تخطّي الروايات التي لا يُتوقَّع لها فصل جديد بعد';

  @override
  String get categoryScopeAll => 'كل الفئات';

  @override
  String categoryScopeSummary(int included, int excluded) {
    return 'مضمّنة: $included · مستبعدة: $excluded';
  }

  @override
  String get categoryScopeUpdateTitle => 'الفئات التي تُحدَّث';

  @override
  String get categoryScopeDownloadTitle => 'الفئات التي تُنزَّل';

  @override
  String get categoryScopeHint =>
      'اضغط للتضمين، ثم مرة أخرى للاستبعاد. تُستثنى الرواية الموجودة في فئة مستبعدة حتى لو كانت أيضًا في فئة مضمّنة. إن لم تضمّن أي فئة فستُشمل كلها.';

  @override
  String get categoryUncategorized => 'بلا فئة';

  @override
  String get settingsDownloadNewChapters => 'تنزيل الفصول الجديدة';

  @override
  String get settingsDownloadNewChaptersSubtitle =>
      'تُنزَّل أيضًا الفصول التي يعثر عليها تحديث المكتبة';

  @override
  String get settingsNotificationsSection => 'الإشعارات';

  @override
  String get updateErrorHintCloudflareChallenge =>
      'افتح الرواية واجتز الفحص في متصفح التطبيق، ثم تحقّق مجددًا.';

  @override
  String get updateErrorHintSourceMissing => 'ثبّته مجددًا من تصفح › الإضافات.';

  @override
  String get updateErrorHintSourceDisabled =>
      'فعّله مجددًا من تصفح › الإضافات.';

  @override
  String get updateErrorHintSourceUntrusted => 'أعد تثبيته من تصفح › الإضافات.';

  @override
  String get updatesCheckNow => 'التحقق من التحديثات';

  @override
  String get updatesActionFailed => 'تعذّر تنفيذ ذلك — حاول مجددًا.';

  @override
  String get triStateIncluded => 'مُضمَّن';

  @override
  String get triStateExcluded => 'مُستبعَد';

  @override
  String get triStateIgnored => 'غير محدَّد';

  @override
  String get libraryUpdateCrashed => 'توقّف التحديث بسبب خطأ.';

  @override
  String libraryUpdateAllSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'لا شيء للتحقق منه: تخطّى التحديث الذكي $count رواية',
      many: 'لا شيء للتحقق منه: تخطّى التحديث الذكي $count رواية',
      few: 'لا شيء للتحقق منه: تخطّى التحديث الذكي $count روايات',
      two: 'لا شيء للتحقق منه: تخطّى التحديث الذكي روايتين',
      one: 'لا شيء للتحقق منه: تخطّى التحديث الذكي رواية واحدة',
      zero: 'لا شيء للتحقق منه',
    );
    return '$_temp0';
  }

  @override
  String get updatesDismissErrors => 'تجاهل';

  @override
  String get migrateSameSource =>
      'المصدر نفسه: ابحث عن هذه الروايات مجدداً في عنوانها الجديد';

  @override
  String get globalSearchHasResults => 'فيها نتائج';

  @override
  String get globalSearchAllLanguages => 'كل اللغات';

  @override
  String globalSearchNothingFound(String query) {
    return 'لم يعثر أي مصدر على «$query»';
  }

  @override
  String globalSearchOpenSource(String source) {
    return 'ابحث في $source';
  }

  @override
  String get pluginReposRemoved => 'أُزيل المستودع';

  @override
  String get pluginReposRemoveFailed => 'تعذّرت إزالة المستودع';

  @override
  String get pluginReposRestoreFailed => 'تعذّرت إعادة المستودع';

  @override
  String get settingsRevokePluginTrustUndoFailed =>
      'تعذّرت استعادة موافقات المصادر';

  @override
  String get commonDone => 'تم';

  @override
  String get historyCleared => 'مُسح السجل';

  @override
  String get historyClearFailed => 'تعذّر مسح السجل';

  @override
  String get historyRestoreFailed => 'تعذّرت استعادة السجل';

  @override
  String get settingsRevokePluginTrustFailed => 'تعذّر إلغاء موافقات المصادر';

  @override
  String get errorSourceUnreachable =>
      'تعذّر الوصول إلى هذا المصدر. تحقّق من اتصالك أو حاول لاحقاً.';

  @override
  String get migrateFailedLoadTarget =>
      'تعذّر فتح هذه الرواية في المصدر الجديد.';

  @override
  String get migrateFailedApply => 'تعذّر نقل هذه الرواية، ولم يتغيّر شيء.';

  @override
  String get timeShortNow => 'الآن';

  @override
  String timeShortMinutes(int n) {
    return '$n د';
  }

  @override
  String timeShortHours(int n) {
    return '$n س';
  }

  @override
  String timeShortDays(int n) {
    return '$n ي';
  }

  @override
  String timeAgo(String time) {
    return 'منذ $time';
  }

  @override
  String readerChapterCounter(int current, int total) {
    return '$current من $total';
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
      other: 'أُزيلت $count رواية من مكتبتك',
      many: 'أُزيلت $count رواية من مكتبتك',
      few: 'أُزيلت $count روايات من مكتبتك',
      two: 'أُزيلت روايتان من مكتبتك',
      one: 'أُزيلت رواية واحدة من مكتبتك',
      zero: 'لم تُزل أي رواية',
    );
    return '$_temp0';
  }

  @override
  String get libraryRemoveFailed => 'تعذّرت إزالة هذه الروايات';

  @override
  String get libraryRestoreFailed => 'تعذّرت إعادة هذه الروايات';

  @override
  String get cloudflareUserAgentHint => 'Mozilla/5.0 (… متصفّحك …)';

  @override
  String get cloudflareErrorBody =>
      'يطلب هذا المصدر فحصًا سريعًا في متصفّح أولًا. أتمّه مرة واحدة ليتمكّن التطبيق من فتحه.';

  @override
  String get aboutCopyrightHolder => '© 2026 Kiritex';

  @override
  String get localSourceNovelsSection => 'رواياتك';

  @override
  String get readerSettingsThemeSection => 'السمة';

  @override
  String get onboardingStorageNone => 'لم يتم اختيار مجلد بعد';

  @override
  String get historyEmptyAction => 'اذهب إلى المكتبة';

  @override
  String get pluginReposTurnOff => 'إيقاف';

  @override
  String get pluginReposTurnOn => 'تشغيل';

  @override
  String get pluginReposOff => 'متوقف · إضافاته مخفية';

  @override
  String get pluginReposToggleFailed => 'تعذّر تغيير المستودع';

  @override
  String get onboardingStorageNextHint =>
      'اختر مجلدًا، أو أعدّه لاحقًا، للمتابعة.';

  @override
  String get chapterReadMark => 'مقروء';

  @override
  String get readerMoreActions => 'إجراءات أخرى';

  @override
  String selectionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString محدد',
      many: '$countString محددًا',
      few: '$countString محددة',
      two: 'محددان',
      one: 'محدد واحد',
      zero: 'لم يُحدَّد شيء',
    );
    return '$_temp0';
  }

  @override
  String get selectionExit => 'إنهاء التحديد';

  @override
  String get selectionSelectAll => 'تحديد الكل';

  @override
  String get selectionSelectNone => 'إلغاء التحديد';

  @override
  String get selectionInvert => 'عكس التحديد';

  @override
  String get selectionMore => 'المزيد';

  @override
  String get historyRemoveEntries => 'إزالة الإدخالات';

  @override
  String get historyRemoveNovels => 'إزالة سجل الروايات';

  @override
  String get downloadsSectionActive => 'قيد التنزيل';

  @override
  String downloadsProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'الفصول: $doneString من $totalString';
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

    return 'في الانتظار · $doneString من $totalString';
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

    return 'متوقف مؤقتًا · $doneString من $totalString';
  }

  @override
  String get downloadsActionFailed => 'تعذّر تغيير التنزيل';

  @override
  String get downloadsNovelCancelled => 'أُلغيت التنزيلات';

  @override
  String get historyRemoveFailed => 'تعذّرت الإزالة من السجل';

  @override
  String get pluginErrorDisableFailed => 'تعذّر إيقاف المصدر';

  @override
  String get duplicateNovelTitle => 'موجودة في مكتبتك';

  @override
  String duplicateNovelBody(String title, String source) {
    return '«$title» من $source موجودة في مكتبتك. هل تنقل تقدّم قراءتها إلى هنا؟';
  }

  @override
  String get duplicateNovelMove => 'انقل التقدّم إلى هنا';

  @override
  String get duplicateNovelCopy => 'انسخ التقدّم واحتفظ بالاثنتين';

  @override
  String get duplicateNovelAddAnyway => 'أضِفها على أي حال';

  @override
  String duplicateNovelMoved(String source) {
    return 'نُقل التقدّم من $source';
  }

  @override
  String duplicateNovelCopied(String source) {
    return 'نُسخ التقدّم من $source';
  }

  @override
  String updatesPackCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString فصل جديد',
      many: '$countString فصلًا جديدًا',
      few: '$countString فصول جديدة',
      two: 'فصلان جديدان',
      one: 'فصل جديد',
    );
    return '$_temp0';
  }

  @override
  String get updatesPackDownload => 'نزّل هذه الفصول';

  @override
  String get themeModeSystemShort => 'النظام';

  @override
  String get colorThemeIndigo => 'نيلي';

  @override
  String get colorThemeMidnight => 'ليلي';

  @override
  String get colorThemeTeal => 'تركوازي';

  @override
  String get colorThemeRose => 'وردي';

  @override
  String get colorThemeAmber => 'كهرماني';

  @override
  String get colorThemeMono => 'أحادي';

  @override
  String get themePureBlack => 'أسود صافٍ';

  @override
  String get themePureBlackSubtitle =>
      'صفحات سوداء في الوضع الداكن، لشاشات OLED';

  @override
  String get webViewBlockedPopup => 'حُجبت نافذة منبثقة من هذا الموقع';

  @override
  String get webViewBlockedDownload => 'حُجب تنزيل ملف من هذا الموقع';

  @override
  String get cloudflareUserAgentFromBrowser => 'مُلئ من متصفحك';

  @override
  String get cloudflareSolveInBrowser => 'حُلّه في متصفحك';

  @override
  String get cloudflareWebViewBlocked =>
      'هذا الموقع يحجب المتصفح المدمج — اجتز التحقق في متصفحك بدلًا من ذلك.';

  @override
  String get cloudflareUserAgentEmptyHelper =>
      'إن تُرك فارغًا يُستخدم User-Agent التطبيق (الإعدادات ← متقدّم). لا يعمل الكوكي إلا إن طابق المتصفّح الذي حصل عليه.';

  @override
  String get cloudflareWebViewNoCheck =>
      'يُفتح هذا الموقع هنا دون أي تحقق، لكنه ما يزال يرفض طلبات التطبيق نفسه — فلا يوجد ما يُجتاز. لا يستطيع التطبيق قراءة هذا المصدر على هذا الجهاز بعد.';

  @override
  String get cloudflareBadCookie =>
      'لا يبدو هذا قيمة كوكي — انسخ القيمة المجاورة لـ cf_clearance فقط.';

  @override
  String get cloudflareWebViewRefused =>
      'يسمح هذا الموقع للمتصفّح بالدخول لكنه ما يزال يرفض طلبات التطبيق نفسه، حتى بعد اجتياز جديد.';

  @override
  String get webViewSaveFailed => 'تعذّر حفظ تسجيل دخولك. جرّب «تم» مرة أخرى.';

  @override
  String get settingsClearedAtNextStart =>
      'تم المسح — ويُحذف ما تبقّى عند فتح ورق في المرة القادمة.';

  @override
  String get cloudflareCheckLoading => 'ما زلنا نتحقّق: الصفحة لم تكتمل';

  @override
  String get cloudflareCheckChallenge => 'ما زلنا نتحقّق: فحص Cloudflare ظاهر';

  @override
  String get cloudflareCheckSite => 'ما زلنا نتحقّق: الموقع ظاهر';

  @override
  String get cloudflareCheckPass => 'وُجد التصريح';

  @override
  String get cloudflareCheckNoPass => 'لا تصريح بعد';

  @override
  String get cloudflareCheckError =>
      'ما زلنا نتحقّق: تعذّرت قراءة الصفحة أو ملفاتها';

  @override
  String settingsInUse(String size) {
    return 'المستخدَم: $size';
  }

  @override
  String get aboutLicenseName => 'ترخيص ورق: المصدر متاح';

  @override
  String get aboutOpenSourceLicenses => 'تراخيص المصادر المفتوحة';

  @override
  String get aboutOpenSourceLicensesSubtitle =>
      'المكتبات والشيفرات التي يستخدمها ورق';

  @override
  String get webViewStartFailed => 'تعذّر تشغيل المتصفح الداخلي.';

  @override
  String get libraryMoveToCategoryFailed => 'تعذّر نقلها إلى هذا التصنيف';

  @override
  String get commonDecrease => 'أقل';

  @override
  String get commonIncrease => 'أكثر';

  @override
  String get appUpdateTitle => 'تحديثات التطبيق';

  @override
  String get appUpdateCheckNow => 'البحث عن تحديث';

  @override
  String get appUpdateChecking => 'جارٍ البحث…';

  @override
  String get appUpdateUpToDate => 'ورق محدَّث';

  @override
  String appUpdateAvailable(String version) {
    return 'يتوفر ورق $version';
  }

  @override
  String get appUpdateUpdate => 'تحديث';

  @override
  String get appUpdateLater => 'لاحقًا';

  @override
  String get appUpdateSkip => 'تخطَّ هذا الإصدار';

  @override
  String get appUpdateWhatsNew => 'ما الجديد';

  @override
  String appUpdateDownloading(int percent) {
    return 'جارٍ التنزيل… $percent٪';
  }

  @override
  String get appUpdateAutoCheck => 'البحث عن التحديثات تلقائيًا';

  @override
  String get appUpdateAutoCheckSubtitle => 'مرة يوميًا، من GitHub';

  @override
  String get appUpdateReleases => 'كل الإصدارات';

  @override
  String get appUpdateProblemOffline =>
      'تعذّر الوصول إلى GitHub. تحقّق من اتصالك.';

  @override
  String get appUpdateProblemUnverified =>
      'لم يطابق الملف المنزَّل توقيعه، فلم يُثبَّت.';

  @override
  String get appUpdateProblemCantVerify =>
      'يوجد إصدار أحدث لكن تعذّر التحقق منه، فلا يُعرض.';

  @override
  String get appUpdateProblemNotInstalled =>
      'لم يُثبَّت التحديث الأخير. حاول مجددًا، أو نزّله من صفحة الإصدارات.';

  @override
  String get appUpdateProblemOther => 'لم ينجح التحديث. حاول لاحقًا.';

  @override
  String get appUpdateProblemOff => 'التحديثات غير مُعدّة في هذه النسخة.';

  @override
  String get appUpdateNeedsPermission =>
      'اسمح لورق بتثبيت التطبيقات، ثم اضغط تحديث مرة أخرى.';

  @override
  String get appUpdateOpenSettings => 'فتح الإعدادات';

  @override
  String get appUpdateChannel => 'تحديثات التطبيق';

  @override
  String get appUpdateReadyTitle => 'تحديث ورق جاهز';

  @override
  String get appUpdateReadyText => 'اضغط للتثبيت';

  @override
  String get appUpdateUpdatedTitle => 'تم تحديث ورق';

  @override
  String get appUpdateView => 'عرض';
}
