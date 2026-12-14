// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Settings → Reader.
//
// Renders the SAME controls as the in-reader sheet, from the same
// widget — `ReaderSettingsControls` in `reader_settings_sheet.dart`.
//
// It did not always. This screen used to re-implement three controls
// (theme preset, font size, line height) and simply lacked the other
// six the sheet had — paragraph spacing, text alignment, margin,
// keep-screen-on, progress readout, images. So a knob you had used
// mid-chapter was not in Settings, and the three that existed twice had
// begun to drift; the sheet's preset row still carried a comment saying
// it "mirrors the version on SettingsReaderScreen", which is the
// duplication described as if it were a feature.
//
// The two surfaces differ only in where the values come from. The sheet
// hands over the reader's live snapshot so the open chapter repaints as
// a slider moves; this screen hands over the persisted values and writes
// straight through. Both persist to the same `AppSettingsService` keys,
// so adding a control to the shared widget adds it to both.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/error_state.dart';
import '../../reader/ui/reader_settings_sheet.dart';

class SettingsReaderScreen extends ConsumerWidget {
  const SettingsReaderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final presetAsync = ref.watch(readerThemePresetProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t.settingsReader)),
      body: presetAsync.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => ErrorState(
          message: t.settingsLoadFailed,
          details: e.toString(),
          retryLabel: t.commonRetry,
          onRetry: () => ref.invalidate(readerThemePresetProvider),
        ),
        // Only the preset gates the screen. The rest fall back to their
        // documented defaults rather than each blocking the whole page
        // on its own stream — nine spinners for one screen would be
        // worse than one, and every default here is the real one.
        data: (preset) {
          final svc = ref.read(appSettingsServiceProvider);
          return ReaderSettingsControls(
            bundle: ReaderSettingsBundle(
              preset: preset,
              fontSize: ref.watch(readerFontSizeProvider).valueOrNull ?? 18,
              lineHeight:
                  ref.watch(readerLineHeightProvider).valueOrNull ?? 1.7,
              paragraphSpacing:
                  ref.watch(readerParagraphSpacingProvider).valueOrNull ?? 0.7,
              textAlign:
                  ref.watch(readerTextAlignProvider).valueOrNull ??
                  ReaderTextAlign.start,
              margin:
                  ref.watch(readerMarginProvider).valueOrNull ??
                  ReaderMargin.normal,
              textWidth:
                  ref.watch(readerTextWidthProvider).valueOrNull ??
                  ReaderTextWidth.normal,
              immersive: ref.watch(readerImmersiveProvider).valueOrNull ?? true,
              keepScreenOn:
                  ref.watch(readerKeepScreenOnProvider).valueOrNull ?? true,
              showProgress:
                  ref.watch(readerShowProgressProvider).valueOrNull ?? true,
              showImages:
                  ref.watch(readerShowImagesProvider).valueOrNull ?? true,
              hideHarakat:
                  ref.watch(readerHideHarakatProvider).valueOrNull ?? false,
              showClockBattery:
                  ref.watch(readerShowClockBatteryProvider).valueOrNull ?? true,
              onPresetChanged: svc.setReaderThemePreset,
              onFontSizeChanged: svc.setReaderFontSize,
              onLineHeightChanged: svc.setReaderLineHeight,
              onParagraphSpacingChanged: svc.setReaderParagraphSpacing,
              onTextAlignChanged: svc.setReaderTextAlign,
              onMarginChanged: svc.setReaderMargin,
              onTextWidthChanged: svc.setReaderTextWidth,
              onImmersiveChanged: svc.setReaderImmersive,
              onKeepScreenOnChanged: svc.setReaderKeepScreenOn,
              onShowProgressChanged: svc.setReaderShowProgress,
              onShowImagesChanged: svc.setReaderShowImages,
              onHideHarakatChanged: svc.setReaderHideHarakat,
              onShowClockBatteryChanged: svc.setReaderShowClockBattery,
            ),
          );
        },
      ),
    );
  }
}
