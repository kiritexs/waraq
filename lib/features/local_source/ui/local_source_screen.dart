// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// "My files" — the local source, reached from Browse › Sources.
//
// WHY IT LIVES IN BROWSE
// ----------------------
// Importing your own novels used to be reachable only from
// Settings → Downloads, which is a place nobody browses from: the
// feature existed and was effectively invisible. Mihon puts its Local
// source at the top of the sources list, and for the same reason —
// "where do I get something to read" has exactly one answer in this
// app, and it is this tab.
//
// The screen doubles as the DOCUMENTATION for the folder convention.
// There is nowhere else a user would learn it, and a feature whose
// entire interface is "put files in the right shape" fails silently
// when the shape is guessed wrong.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/novel_cover.dart';
import '../data/local_library_service.dart';
import '../data/local_novels_provider.dart';

class LocalSourceScreen extends ConsumerStatefulWidget {
  const LocalSourceScreen({super.key});

  @override
  ConsumerState<LocalSourceScreen> createState() => _LocalSourceScreenState();
}

class _LocalSourceScreenState extends ConsumerState<LocalSourceScreen> {
  bool _scanning = false;

  Future<void> _scan() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _scanning = true);
    try {
      final service = await ref.read(localLibraryServiceProvider.future);
      final result = await service.scan();
      if (!mounted) return;
      messenger.showInfoToast(t.settingsLocalScanDone(result.novels));
    } catch (_) {
      if (!mounted) return;
      messenger.showErrorToast(t.downloadsRescanFailed);
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final novels = ref.watch(localNovelsProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: Text(t.localSourceTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: t.localSourceImport,
            onPressed: _scanning ? null : _scan,
          ),
        ],
      ),
      body: ContentGutter(
        builder: (context, gutter) => ListView(
          padding: EdgeInsets.only(
            left: gutter,
            right: gutter,
            bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            if (_scanning) const LinearProgressIndicator(),

            if (novels.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.lg,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.localSourceEmptyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      t.browseMyFilesEmpty,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              AppSectionHeader(t.localSourceNovelsSection),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: AppPanel(
                  children: [
                    for (final n in novels)
                      AppListRow(
                        title: n.title,
                        subtitle: n.author,
                        leading: SizedBox(
                          width: 32,
                          child: AspectRatio(
                            aspectRatio: 3 / 4,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: NovelCover(
                                title: n.title,
                                novelId: n.id,
                                memCacheWidth: 90,
                              ),
                            ),
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                        onTap: () => context.push('/novel/${n.id}'),
                      ),
                  ],
                ),
              ),
            ],

            // The convention, stated where someone would look for it.
            AppSectionHeader(t.localSourceHowTo),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.localSourceHowToBody,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // A worked example beats prose: the shape is the whole
                  // interface, and one glance at it answers more than the
                  // paragraph above.
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.outlineVariant,
                        width: 0.6,
                      ),
                    ),
                    child: Text(
                      'local/\n'
                      '  The Iron Vow/\n'
                      '    cover.jpg\n'
                      '    details.json\n'
                      '    01 - The Forge.txt\n'
                      '    02 - Sparks.txt',
                      // Force LTR: a folder tree is not prose, and under an
                      // Arabic locale the whole example would otherwise
                      // mirror into nonsense.
                      textDirection: TextDirection.ltr,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        height: 1.6,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    t.localSourceOptional,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton.icon(
                    onPressed: _scanning ? null : _scan,
                    icon: const Icon(Icons.search, size: 18),
                    label: Text(t.localSourceImport),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
