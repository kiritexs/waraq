// Settings → Backup.
//
// Three groups, in the order a worried user thinks about them:
//   1. Back up now / Restore  — the manual, one-tap actions
//   2. Automatic backups      — frequency + how many copies to keep
//   3. What's included        — sets expectations before, not after
//
// Export + import go through `file_picker`, which routes to the system
// document picker (SAF on Android, Files on iOS, the native dialog on
// desktop). That means no storage permission is ever requested and no
// restricted `MANAGE_EXTERNAL_STORAGE` declaration is needed — the user
// grants access to exactly one file by choosing it.

import 'dart:typed_data';

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/spacing.dart';
import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/app_snack_bar.dart';
import '../data/auto_backup_service.dart';
import '../data/backup_service.dart';

class SettingsBackupScreen extends ConsumerStatefulWidget {
  const SettingsBackupScreen({super.key});

  @override
  ConsumerState<SettingsBackupScreen> createState() =>
      _SettingsBackupScreenState();
}

class _SettingsBackupScreenState extends ConsumerState<SettingsBackupScreen> {
  AutoBackupFrequency _frequency = AutoBackupFrequency.off;
  DateTime? _lastRun;
  List<String> _backups = const [];
  bool _busy = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final svc = ref.read(autoBackupServiceProvider);
    final frequency = await svc.getFrequency();
    final last = await svc.getLastRunAt();
    final backups = await svc.listBackups();
    if (!mounted) return;
    setState(() {
      _frequency = frequency;
      _lastRun = last;
      _backups = backups;
      _loaded = true;
    });
  }

  // ─── Actions ───────────────────────────────────────────────────────

  Future<void> _exportNow() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    try {
      final bytes = await ref.read(backupServiceProvider).exportToBytes();
      final name = buildBackupFileName(DateTime.now());
      // The picker writes the file itself, on every platform: through the
      // document provider on Android and iOS (so the app never needs
      // write access to the chosen location), straight to the chosen
      // path on desktop.
      final saved = await FilePicker.saveFile(
        dialogTitle: t.backupExportTitle,
        fileName: name,
        bytes: Uint8List.fromList(bytes),
      );
      if (saved == null) return; // user cancelled
      // A content:// result (Android) can't be read back without a round
      // trip through SAF; there the document provider's own write stands.
      if (saved.scheme == 'file') {
        await _confirmOnDisk(saved.toFilePath(), bytes.length);
      }
      if (!mounted) return;
      messenger?.showSnackBar(SnackBar(content: Text(t.backupExportDone)));
    } catch (e) {
      if (!mounted) return;
      messenger?.showErrorSnackBar(
        SnackBar(content: Text(t.backupExportFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Throws unless [path] holds exactly [expected] bytes, then makes sure
  /// they are on disk — "Backup saved" has to mean the file is there.
  ///
  /// file_picker 8.3.7 accepted the bytes on Windows and Linux and
  /// silently DROPPED them: this screen reported success over a file that
  /// did not exist, and the user found out after a reinstall. Every
  /// platform writes them now, but a local file is cheap to check, so the
  /// claim is checked rather than trusted.
  Future<void> _confirmOnDisk(String path, int expected) async {
    // Throws when the file is missing. Checked BEFORE opening it for
    // writing below, which would create an empty file at the user's
    // chosen location.
    final written = await File(path).length();
    if (written != expected) {
      throw FileSystemException('backup is $written of $expected bytes', path);
    }
    // The picker writes without flushing. The app's own desktop write
    // used to flush, and a backup is the one file that has to survive a
    // crash or power cut right after "Backup saved". Append mode never
    // truncates, and a flush needs a writable handle on Windows.
    final handle = await File(path).open(mode: FileMode.append);
    try {
      await handle.flush();
    } finally {
      await handle.close();
    }
  }

  Future<void> _importFromFile() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    // Busy while the file is CHOSEN and READ, not just while it is
    // restored. Reading pulls the whole backup into memory, and the
    // native dialog is slow to appear on Windows — both used to happen
    // with the row still looking idle.
    final List<int> bytes;
    setState(() => _busy = true);
    try {
      final file = await FilePicker.pickFile(dialogTitle: t.backupRestoreTitle);
      if (!mounted || file == null) return; // null: the user cancelled
      // Works for a local path and an Android content:// URI alike, and
      // throws rather than answering null when the file can't be read.
      bytes = await file.readAsBytes();
    } catch (e) {
      // The picker itself can fail — no desktop portal on Linux, a COM
      // failure on Windows, an unreadable file. Without this the
      // exception went only to the global logger and the user was told
      // nothing at all. The onboarding copy of this flow already
      // reported it; this one did not.
      log.w('[backup] could not read the chosen file: $e');
      if (mounted) {
        messenger?.showErrorSnackBar(
          SnackBar(content: Text(t.backupRestoreFailed)),
        );
      }
      return;
    } finally {
      // Dropped BEFORE the confirm dialog: a modal over a spinning row
      // is noise, and `_runRestore` raises it again for the real work.
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;

    // Restore MERGES and never deletes, but it still changes the library —
    // confirm before touching the user's data.
    final ok = await showAdaptiveDestructiveDialog(
      context: context,
      title: t.backupRestoreConfirmTitle,
      message: t.backupRestoreConfirmBody,
      destructiveLabel: t.backupRestoreAction,
    );
    if (ok != true || !mounted) return;

    await _runRestore(bytes);
  }

  Future<void> _runRestore(List<int> bytes) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    try {
      final summary = await ref
          .read(backupServiceProvider)
          .restoreFromBytes(bytes);
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(
          content: Text(t.backupRestoreDone(summary.novels, summary.chapters)),
        ),
      );
      if (summary.missingPlugins.isNotEmpty && mounted) {
        await showAdaptiveDestructiveDialog(
          context: context,
          title: t.backupMissingPluginsTitle,
          message: t.backupMissingPluginsBody(
            summary.missingPlugins.join('\n'),
          ),
          destructiveLabel: t.commonOk,
        );
      }
    } on BackupFormatException catch (e) {
      if (!mounted) return;
      messenger?.showErrorSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      messenger?.showErrorSnackBar(
        SnackBar(content: Text(t.backupRestoreFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  Future<void> _backupNow() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    final file = await ref.read(autoBackupServiceProvider).runNow();
    if (!mounted) return;
    setState(() => _busy = false);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(file == null ? t.backupExportFailed : t.backupSavedLocal),
      ),
    );
    await _load();
  }

  Future<void> _setFrequency(AutoBackupFrequency f) async {
    await ref.read(autoBackupServiceProvider).setFrequency(f);
    if (!mounted) return;
    setState(() => _frequency = f);
  }

  // ─── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(t.settingsBackup)),
      body: !_loaded
          ? const Center(child: AdaptiveProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              children: [
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.only(bottom: AppSpacing.md),
                    child: LinearProgressIndicator(),
                  ),

                AppSectionHeader(t.backupManualSection),
                AppPanel(
                  children: [
                    AppListRow(
                      title: t.backupExportAction,
                      subtitle: t.backupExportSubtitle,
                      leadingIcon: Icons.ios_share,
                      onTap: _busy ? null : _exportNow,
                    ),
                    AppListRow(
                      title: t.backupRestoreAction,
                      subtitle: t.backupRestoreSubtitle,
                      leadingIcon: Icons.settings_backup_restore,
                      onTap: _busy ? null : _importFromFile,
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.lg),
                AppSectionHeader(t.backupAutoSection),
                AppPanel(
                  children: [
                    for (final f in AutoBackupFrequency.values)
                      AppListRow(
                        title: switch (f) {
                          AutoBackupFrequency.off => t.backupFrequencyOff,
                          AutoBackupFrequency.daily => t.backupFrequencyDaily,
                          AutoBackupFrequency.weekly => t.backupFrequencyWeekly,
                        },
                        leadingIcon: _frequency == f
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        onTap: _busy ? null : () => _setFrequency(f),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                AppPanel(
                  children: [
                    AppListRow(
                      title: t.backupRunNow,
                      subtitle: _lastRun == null
                          ? t.backupNeverRun
                          : t.backupLastRun(_lastRun!.toLocal().toString()),
                      leadingIcon: Icons.backup_outlined,
                      onTap: _busy ? null : _backupNow,
                    ),
                    AppListRow(
                      title: t.backupStoredCopies(_backups.length),
                      subtitle: t.backupStoredCopiesSubtitle,
                      leadingIcon: Icons.folder_outlined,
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.lg),
                AppSectionHeader(t.backupContentsSection),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.sm,
                  ),
                  child: Text(
                    t.backupContentsBody,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ),
                // The honest caveat, stated where it matters — not buried.
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          t.backupFolderNote,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.5,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
