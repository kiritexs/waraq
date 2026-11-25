// "Have you used Waraq before?" — asked first, because the answer
// changes everything after it.
//
// Someone arriving with a backup does not want to pick a theme, a
// language and a set of sources by hand and then discover the restore
// would have set all three. Asking at the end is asking too late; the
// work is already done and the restore lands on top of it.
//
// STORAGE IS STILL ASKED FOR. `storage_root` is deliberately not
// carried in a backup — it names a folder on the device the backup was
// made on, and an Android tree URI restored onto a desktop points at
// nothing. So a restored user still walks the storage step, and that
// is the one step where their old answer cannot help them.

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/spacing.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../widgets/adaptive/adaptive.dart';
import '../../../../widgets/app_snack_bar.dart';
import '../../../backup/data/backup_service.dart';
import 'choice_tile.dart';
import 'onboarding_step.dart';

class RestoreStep extends OnboardingStep {
  const RestoreStep();

  @override
  String title(AppLocalizations t) => t.onboardingRestoreTitle;

  @override
  String body(AppLocalizations t) => t.onboardingRestoreBody;

  @override
  Widget build(BuildContext context) => const _RestoreBody();
}

class _RestoreBody extends ConsumerStatefulWidget {
  const _RestoreBody();

  @override
  ConsumerState<_RestoreBody> createState() => _RestoreBodyState();
}

class _RestoreBodyState extends ConsumerState<_RestoreBody> {
  bool _busy = false;
  RestoreSummary? _done;

  Future<void> _pickAndRestore() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);

    // Busy from the FIRST tap, not from the restore.
    //
    // Everything before the restore takes real time and used to show
    // nothing: the native dialog can take a moment to appear on Windows,
    // and `withData: true` loads the whole backup into memory before
    // `pickFiles` even returns — seconds for a large library. The screen
    // sat inert through all of it, so the tap read as "the button is
    // broken" and people tapped again.
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        dialogTitle: t.backupRestoreTitle,
        withData: true,
      );
      if (!mounted || picked == null || picked.files.isEmpty) return;

      final file = picked.files.first;
      // `bytes` is null on desktop unless the picker was asked to load
      // them, and null on Android for a large file — read the path as the
      // fallback rather than reporting a failure the user cannot act on.
      final bytes =
          file.bytes ??
          (file.path != null ? await File(file.path!).readAsBytes() : null);
      if (!mounted) return;
      if (bytes == null) {
        messenger?.showErrorSnackBar(
          SnackBar(content: Text(t.backupRestoreFailed)),
        );
        return;
      }

      // No confirm dialog here, unlike Settings: this database is empty
      // and the user just asked for exactly this. A destructive-style
      // warning about overwriting nothing would only teach them to tap
      // through warnings.
      final summary = await ref
          .read(backupServiceProvider)
          .restoreFromBytes(bytes);
      if (!mounted) return;
      setState(() => _done = summary);
      if (summary.missingPlugins.isNotEmpty) {
        await showAdaptiveDestructiveDialog(
          context: context,
          title: t.backupMissingPluginsTitle,
          message: t.backupMissingPluginsBody(
            summary.missingPlugins.join('\n'),
          ),
          destructiveLabel: t.commonOk,
        );
      }
    } catch (e) {
      if (!mounted) return;
      messenger?.showErrorSnackBar(
        SnackBar(content: Text(t.backupRestoreFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final done = _done;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        ChoiceTile(
          label: t.onboardingRestoreFresh,
          sublabel: t.onboardingRestoreFreshSubtitle,
          icon: Icons.auto_awesome_outlined,
          selected: done == null,
          onTap: () {
            // Nothing to undo — a restore MERGES, so "start fresh" after
            // one would be a lie. Say so instead of silently doing
            // nothing.
            if (done != null) {
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(content: Text(t.onboardingRestoreAlreadyDone)),
              );
            }
          },
        ),
        ChoiceTile(
          label: t.onboardingRestoreFromBackup,
          sublabel: done == null
              ? t.onboardingRestoreFromBackupSubtitle
              : t.backupRestoreDone(done.novels, done.chapters),
          icon: Icons.settings_backup_restore,
          selected: done != null,
          onTap: _pickAndRestore,
          trailing: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: AdaptiveProgressIndicator(),
                )
              : null,
        ),
        if (done != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              // The one thing a restore cannot bring back, said where
              // the user is about to be asked for it.
              t.onboardingRestoreStorageNote,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}
