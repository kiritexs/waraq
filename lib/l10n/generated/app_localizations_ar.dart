// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'Novel';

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
  String get sourceDetailSearch => 'بحث';

  @override
  String get sourceDetailFilter => 'تصفية';

  @override
  String get sourceDetailFilterEmpty => 'هذا المصدر لا يحتوي على عوامل تصفية.';

  @override
  String get sourceDetailFilterPhaseHint =>
      'عوامل التصفية الخاصة بالمصادر ستصل في المرحلة 5 مع نظام إعدادات الإضافات (ARCHITECTURE.md §22).';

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
      'فشلت الإضافة أو أعادت نتيجة غير متوقعة. يمكنك تعطيلها الآن.';

  @override
  String get sourceDetailDisablePlugin => 'تعطيل الإضافة';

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
  String chapterSelectionTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'محدد $countString',
      one: 'محدد 1',
    );
    return '$_temp0';
  }

  @override
  String get chapterSelectionSelectAll => 'تحديد الكل';

  @override
  String get chapterSelectionInvert => 'عكس التحديد';

  @override
  String get chapterSelectionExit => 'إنهاء التحديد';

  @override
  String get chapterActionDownload => 'تنزيل';

  @override
  String get chapterActionDownloadComing => 'ميزة التنزيل قادمة في المرحلة 6';

  @override
  String get chapterSwipeMarkRead => 'وضع علامة كمقروء';

  @override
  String get chapterSwipeBookmark => 'إشارة مرجعية';

  @override
  String get libraryEmptyTitle => 'مكتبتك فارغة';

  @override
  String get libraryEmptySubtitle => 'أضف رواية من قسم التصفح لبدء مجموعتك.';

  @override
  String get libraryBrowseSources => 'تصفح المصادر';

  @override
  String get libraryLoadFailed => 'تعذر تحميل المكتبة.';

  @override
  String get readerLoadFailed => 'تعذر تحميل هذا الفصل.';

  @override
  String get readerRefreshFailed => 'تعذر التحديث — عرض النص السابق.';

  @override
  String get readerNoContent => 'هذا الفصل فارغ.';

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
  String get historyClearConfirmTitle => 'مسح سجل القراءة؟';

  @override
  String get historyClearConfirmBody =>
      'سيؤدي هذا إلى حذف جميع الإدخالات من سجل القراءة. مكتبتك وحالة قراءة الفصول لن تتأثر.';

  @override
  String get historyGroupToday => 'اليوم';

  @override
  String get historyGroupYesterday => 'أمس';

  @override
  String get historyGroupThisWeek => 'خلال هذا الأسبوع';

  @override
  String get historyGroupEarlier => 'سابقًا';

  @override
  String get updatesEmptyTitle => 'لا توجد فصول جديدة';

  @override
  String get updatesEmptySubtitle =>
      'اسحب للتحديث — سنبحث عن فصول جديدة في مكتبتك.';

  @override
  String get updatesRefreshing => 'جارٍ التحقق من التحديثات…';

  @override
  String get updatesRefreshFailed => 'لم تستجب بعض المصادر.';

  @override
  String get updatesLoadFailed => 'تعذر تحميل التحديثات.';
}
