// What the last library update could not check, and why.
//
// Mihon writes this to a text file and hands it to whatever text viewer
// the phone has. Here it is a screen: grouped by what went wrong (the
// group heading is the explanation, chosen by error kind — never the
// exception's text), each novel one tap from its page, and the lot one
// tap from a re-check of just those novels.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/error_state.dart';
import '../../library/data/library_plugin_providers.dart';
import '../data/library_update_controller.dart';
import '../data/library_update_rules.dart';
import '../data/update_error_log.dart';
import 'start_library_update.dart';

class UpdateErrorsScreen extends ConsumerWidget {
  const UpdateErrorsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final log = ref.watch(updateErrorLogProvider);
    final running = ref.watch(
      libraryUpdateControllerProvider.select((s) => s.isRunning),
    );
    final failures = log.valueOrNull?.failures ?? const <UpdateFailure>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(t.updateErrorsTitle),
        actions: [
          if (failures.isNotEmpty)
            TextButton(
              // While an update runs this list is about to be replaced;
              // a second one would only be refused.
              onPressed: running
                  ? null
                  : () => _checkAgain(context, ref, failures),
              child: Text(t.updateErrorsCheckAgain),
            ),
        ],
      ),
      body: log.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => ErrorState(
          message: t.updateErrorsLoadFailed,
          details: e.toString(),
          retryLabel: t.sourceDetailRetry,
          onRetry: () => ref.invalidate(updateErrorLogProvider),
        ),
        data: (log) => log.isEmpty
            ? EmptyState(
                icon: Icons.check_circle_outline,
                title: t.updateErrorsEmptyTitle,
                message: t.updateErrorsEmptyBody,
              )
            : _ErrorList(failures: log.failures),
      ),
    );
  }

  /// Re-checks exactly these novels, then goes back to Updates, where the
  /// update's progress shows.
  Future<void> _checkAgain(
    BuildContext context,
    WidgetRef ref,
    List<UpdateFailure> failures,
  ) async {
    final router = GoRouter.of(context);
    await startLibraryUpdate(
      context,
      ref,
      LibraryUpdateRequest.novels({for (final f in failures) f.novelId}),
    );
    if (context.mounted && router.canPop()) router.pop();
  }
}

class _ErrorList extends ConsumerWidget {
  const _ErrorList({required this.failures});

  final List<UpdateFailure> failures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final sources = {
      for (final p
          in ref.watch(installedPluginsProvider).valueOrNull ??
              const <PluginEntity>[])
        p.id: p.name,
    };
    final byKind = <UpdateErrorKind, List<UpdateFailure>>{};
    for (final f in failures) {
      byKind.putIfAbsent(f.kind, () => []).add(f);
    }
    // In the enum's order: what the user can act on first.
    final kinds = UpdateErrorKind.values.where(byKind.containsKey);

    return ListView(
      padding: EdgeInsetsDirectional.only(
        bottom: AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        for (final kind in kinds) ...[
          AppSectionHeader('${_kindTitle(t, kind)} · ${byKind[kind]!.length}'),
          AppPanel(
            children: [
              for (final f in _bySourceThenTitle(byKind[kind]!, sources))
                AppListRow(
                  title: f.novelTitle,
                  subtitle: [
                    sources[f.sourceId] ?? f.sourceId,
                    ?f.detail,
                  ].join(' — '),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/novel/${f.novelId}'),
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// Mihon groups its log by source within each message; here the rows of
  /// one source sit together, titles in order.
  static List<UpdateFailure> _bySourceThenTitle(
    List<UpdateFailure> failures,
    Map<String, String> sources,
  ) {
    String name(UpdateFailure f) => sources[f.sourceId] ?? f.sourceId;
    return [...failures]..sort((a, b) {
      final bySource = name(a).compareTo(name(b));
      return bySource != 0
          ? bySource
          : a.novelTitle.toLowerCase().compareTo(b.novelTitle.toLowerCase());
    });
  }
}

/// The heading — and the explanation — for one kind of failure.
String _kindTitle(AppLocalizations t, UpdateErrorKind kind) => switch (kind) {
  UpdateErrorKind.connection => t.updateErrorKindConnection,
  UpdateErrorKind.cloudflareChallenge => t.updateErrorKindCloudflareChallenge,
  UpdateErrorKind.cloudflareBlocked => t.updateErrorKindCloudflareBlocked,
  UpdateErrorKind.sourceMissing => t.updateErrorKindSourceMissing,
  UpdateErrorKind.sourceDisabled => t.updateErrorKindSourceDisabled,
  UpdateErrorKind.sourceUntrusted => t.updateErrorKindSourceUntrusted,
  UpdateErrorKind.timeout => t.updateErrorKindTimeout,
  UpdateErrorKind.source => t.updateErrorKindSource,
  UpdateErrorKind.other => t.updateErrorKindOther,
};
