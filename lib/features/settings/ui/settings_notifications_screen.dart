// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Settings → Notifications.
//
// Two things live here that are easy to confuse and must not be:
//
//   The OS PERMISSION — whether Android will show anything at all. The
//   app can ask for it once; after that only the system settings screen
//   can change it, so when it is denied this page says so plainly
//   instead of offering switches that would do nothing.
//
//   The per-category PREFERENCES — which of the things we are allowed
//   to post we actually want. "Allowed but not wanted" is a real state,
//   and routing it through the OS for a single category is worse than a
//   switch here.
//
// Background checking sits on this page rather than under Downloads
// because its entire visible output is a notification: someone looking
// for "why did my phone tell me about a new chapter" looks here.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/settings/update_preferences.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_info_note.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';
import '../../library/data/category_service.dart';
import '../../library/ui/category_scope_sheet.dart';
import '../../updates/data/update_scheduler.dart';

/// Live OS permission state. A FutureProvider rather than a stream
/// because the OS gives no change feed — it is re-read when the screen
/// is opened and after an ask.
final notificationsPermittedProvider = FutureProvider<bool>(
  (ref) => ref.watch(notificationServiceProvider).isPermitted(),
);

class SettingsNotificationsScreen extends ConsumerWidget {
  const SettingsNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.read(appSettingsServiceProvider);
    final permitted =
        ref.watch(notificationsPermittedProvider).valueOrNull ?? true;
    final newChapters =
        ref.watch(notifyNewChaptersProvider).valueOrNull ?? true;
    final downloads = ref.watch(notifyDownloadsProvider).valueOrNull ?? true;
    final interval =
        ref.watch(autoUpdateIntervalProvider).valueOrNull ??
        AutoUpdateInterval.never;
    final restrictions = ref.watch(updateRestrictionsProvider);
    final rules =
        ref.watch(smartUpdateRulesProvider).valueOrNull ??
        SmartUpdateRule.defaults;
    final updateScope =
        ref.watch(libraryUpdateCategoriesProvider).valueOrNull ??
        const CategoryScope();
    final categories =
        ref.watch(categoriesProvider).valueOrNull ?? const <CategoryEntity>[];

    Future<void> reschedule({
      AutoUpdateInterval? nextInterval,
      UpdateRestrictions? nextRestrictions,
    }) async {
      // Persist first, then hand the scheduler the values that are now
      // stored — reading them back would race the settings stream.
      final i = nextInterval ?? interval;
      final r = nextRestrictions ?? restrictions;
      if (nextInterval != null) await settings.setAutoUpdateInterval(i);
      if (nextRestrictions != null) {
        await settings.setUpdateWifiOnly(r.wifiOnly);
        await settings.setUpdateChargingOnly(r.chargingOnly);
      }
      await ref.read(updateSchedulerProvider).apply(i, r);
    }

    return Scaffold(
      appBar: AppBar(title: Text(t.settingsNotifications)),
      body: ContentGutter(
        maxWidth: ContentWidths.settings,
        builder: (context, gutter) => ListView(
          padding: (EdgeInsets.only(
            bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          )).add(EdgeInsets.symmetric(horizontal: gutter)),
          children: [
            if (!permitted)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  0,
                ),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: scheme.tertiary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.notifications_off_outlined,
                        size: 18,
                        color: scheme.tertiary,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          t.settingsNotificationsBlocked,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.tertiary, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            AppSectionHeader(t.settingsNotificationsSection),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: AppPanel(
                children: [
                  AppListRow(
                    title: t.settingsNotifyNewChapters,
                    subtitle: t.settingsNotifyNewChaptersSubtitle,
                    leadingIcon: Icons.auto_stories_outlined,
                    trailing: AdaptiveSwitch(
                      value: newChapters && permitted,
                      // Disabled rather than hidden when the OS says no:
                      // hiding it would leave the user wondering where the
                      // setting went, and the banner above already
                      // explains why it is inert.
                      onChanged: permitted
                          ? settings.setNotifyNewChapters
                          : null,
                    ),
                  ),
                  AppListRow(
                    title: t.settingsNotifyDownloads,
                    subtitle: t.settingsNotifyDownloadsSubtitle,
                    leadingIcon: Icons.download_outlined,
                    trailing: AdaptiveSwitch(
                      value: downloads && permitted,
                      onChanged: permitted ? settings.setNotifyDownloads : null,
                    ),
                  ),
                ],
              ),
            ),

            if (backgroundUpdatesSupported) ...[
              AppSectionHeader(t.settingsAutoUpdate),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: AppPanel(
                  children: [
                    for (final option in AutoUpdateInterval.values)
                      AppListRow(
                        title: _intervalLabel(t, option),
                        leadingIcon: option == AutoUpdateInterval.never
                            ? Icons.block
                            : Icons.schedule,
                        trailing: interval == option
                            ? Icon(Icons.check, size: 18, color: scheme.primary)
                            : null,
                        onTap: () => reschedule(nextInterval: option),
                      ),
                  ],
                ),
              ),

              // The restriction switches only exist while something is
              // scheduled — conditions on a job that never runs are a
              // control with nothing behind it.
              if (interval.isEnabled) ...[
                AppSectionHeader(t.settingsAutoUpdateRestrictions),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: AppPanel(
                    children: [
                      AppListRow(
                        title: t.settingsAutoUpdateWifi,
                        subtitle: t.settingsAutoUpdateWifiSubtitle,
                        leadingIcon: Icons.wifi,
                        trailing: AdaptiveSwitch(
                          value: restrictions.wifiOnly,
                          onChanged: (v) => reschedule(
                            nextRestrictions: restrictions.copyWith(
                              wifiOnly: v,
                            ),
                          ),
                        ),
                      ),
                      AppListRow(
                        title: t.settingsAutoUpdateCharging,
                        subtitle: t.settingsAutoUpdateChargingSubtitle,
                        leadingIcon: Icons.battery_charging_full,
                        trailing: AdaptiveSwitch(
                          value: restrictions.chargingOnly,
                          onChanged: (v) => reschedule(
                            nextRestrictions: restrictions.copyWith(
                              chargingOnly: v,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Said plainly rather than implied: WorkManager batches, and a
              // user who picks "daily" and gets it at a different hour each
              // day should know that is the platform, not a bug.
              _Note(t.settingsAutoUpdateNote),
            ],

            // What ANY update checks — manual ones too, so not under the
            // schedule (and shown where there is no schedule at all).
            AppSectionHeader(t.settingsLibraryUpdate),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: AppPanel(
                children: [
                  for (final (rule, title, subtitle, icon) in [
                    (
                      SmartUpdateRule.skipUnread,
                      t.settingsSmartSkipUnread,
                      null,
                      Icons.mark_email_unread_outlined,
                    ),
                    (
                      SmartUpdateRule.skipNotStarted,
                      t.settingsSmartSkipNotStarted,
                      null,
                      Icons.not_started_outlined,
                    ),
                    (
                      SmartUpdateRule.skipCompleted,
                      t.settingsSmartSkipCompleted,
                      null,
                      Icons.done_all,
                    ),
                    (
                      SmartUpdateRule.skipNotDue,
                      t.settingsSmartSkipNotDue,
                      t.settingsSmartSkipNotDueSubtitle,
                      Icons.event_repeat_outlined,
                    ),
                  ])
                    AppListRow(
                      title: title,
                      subtitle: subtitle,
                      leadingIcon: icon,
                      trailing: AdaptiveSwitch(
                        value: rules.contains(rule),
                        // From the STORED set, not the one on screen: two
                        // quick taps would otherwise undo each other.
                        onChanged: (on) => settings.updateSmartUpdateRules(
                          (stored) => on
                              ? {...stored, rule}
                              : ({...stored}..remove(rule)),
                        ),
                      ),
                    ),
                  AppListRow(
                    title: t.categoriesTitle,
                    subtitle: describeCategoryScope(t, updateScope, categories),
                    leadingIcon: Icons.label_outline,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showCategoryScopeSheet(
                      context,
                      title: t.categoryScopeUpdateTitle,
                      scope: libraryUpdateCategoriesProvider,
                      update: settings.updateLibraryUpdateCategories,
                    ),
                  ),
                ],
              ),
            ),
            _Note(t.settingsSmartUpdateNote),
          ],
        ),
      ),
    );
  }
}

/// The app's explanatory note ([AppInfoNote], as Downloads and Backup use
/// it), inset to line up with this screen's panels.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(
      AppSpacing.lg,
      AppSpacing.md,
      AppSpacing.lg,
      0,
    ),
    child: AppInfoNote(text),
  );
}

String _intervalLabel(AppLocalizations t, AutoUpdateInterval i) => switch (i) {
  AutoUpdateInterval.never => t.autoUpdateNever,
  AutoUpdateInterval.every12h => t.autoUpdateEvery12h,
  AutoUpdateInterval.daily => t.autoUpdateDaily,
  AutoUpdateInterval.every2Days => t.autoUpdateEvery2Days,
  AutoUpdateInterval.weekly => t.autoUpdateWeekly,
};
