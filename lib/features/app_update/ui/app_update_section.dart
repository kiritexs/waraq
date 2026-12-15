// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// About → App updates: what the updater knows, and every choice it offers
// (Update, What's new, Skip; Check for updates; automatic checks; all
// releases). Built from the shared settings pieces — no banner, no dialog.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_panel.dart';
import '../data/app_update_controller.dart';

/// Whether this build can update itself: Windows (Waraq's setup) and
/// Android (the APK from GitHub).
bool get appUpdateSupported =>
    !kIsWeb && (Platform.isWindows || Platform.isAndroid);

class AppUpdateSection extends ConsumerWidget {
  const AppUpdateSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final state = ref.watch(appUpdateProvider);
    final controller = ref.read(appUpdateProvider.notifier);
    final autoCheck = ref.watch(appUpdateAutoCheckProvider).valueOrNull ?? true;
    final release = state.release;
    final busy =
        state.stage == AppUpdateStage.checking ||
        state.stage == AppUpdateStage.downloading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(t.appUpdateTitle),
        AppPanel(
          children: [
            AppListRow(
              title: release != null
                  ? t.appUpdateAvailable(release.version)
                  : t.appUpdateCheckNow,
              subtitle: _statusLine(t, state),
              leadingIcon: Icons.system_update_alt,
              trailing: busy
                  ? SizedBox.square(
                      dimension: 24,
                      child: AdaptiveProgressIndicator(
                        value: state.stage == AppUpdateStage.downloading
                            ? state.progress
                            : null,
                      ),
                    )
                  : null,
              onTap: busy
                  ? null
                  : state.problem == AppUpdateProblem.needsPermission
                  ? () => unawaited(controller.openInstallSettings())
                  : release != null
                  ? () => unawaited(controller.update())
                  : () => unawaited(controller.check(manual: true)),
            ),
            if (release != null && !busy) ...[
              AppListRow(
                title: t.appUpdateWhatsNew,
                leadingIcon: Icons.article_outlined,
                onTap: () => unawaited(controller.openReleasePage()),
              ),
              AppListRow(
                title: t.appUpdateSkip,
                leadingIcon: Icons.do_not_disturb_on_outlined,
                onTap: () => unawaited(controller.skip()),
              ),
            ],
            AppListRow(
              title: t.appUpdateAutoCheck,
              subtitle: t.appUpdateAutoCheckSubtitle,
              leadingIcon: Icons.schedule,
              trailing: AdaptiveSwitch(
                value: autoCheck,
                onChanged: (on) => unawaited(
                  ref
                      .read(appSettingsServiceProvider)
                      .setAppUpdateAutoCheck(on),
                ),
              ),
              onTap: () => unawaited(
                ref
                    .read(appSettingsServiceProvider)
                    .setAppUpdateAutoCheck(!autoCheck),
              ),
            ),
            AppListRow(
              title: t.appUpdateReleases,
              leadingIcon: Icons.open_in_new,
              onTap: () => unawaited(controller.openReleasesPage()),
            ),
          ],
        ),
      ],
    );
  }

  /// One line under the main row: progress, the answer, or what went wrong.
  static String? _statusLine(AppLocalizations t, AppUpdateState s) {
    switch (s.stage) {
      case AppUpdateStage.checking:
        return t.appUpdateChecking;
      case AppUpdateStage.downloading:
        return t.appUpdateDownloading(((s.progress ?? 0) * 100).round());
      case AppUpdateStage.upToDate:
        return t.appUpdateUpToDate;
      case AppUpdateStage.available:
      case AppUpdateStage.failed:
      case AppUpdateStage.idle:
        break;
    }
    return switch (s.problem) {
      null => s.release != null ? t.appUpdateUpdate : null,
      AppUpdateProblem.offline => t.appUpdateProblemOffline,
      AppUpdateProblem.unverified => t.appUpdateProblemUnverified,
      AppUpdateProblem.cantVerify => t.appUpdateProblemCantVerify,
      AppUpdateProblem.notInstalled => t.appUpdateProblemNotInstalled,
      AppUpdateProblem.needsPermission => t.appUpdateNeedsPermission,
      AppUpdateProblem.off => t.appUpdateProblemOff,
      AppUpdateProblem.other => t.appUpdateProblemOther,
    };
  }
}
