// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reader settings sheet — Phase 3 polish.
//
// Modal bottom sheet opened from the Reader bottom bar's "tune" icon.
// Exposes every reader knob that mid-read users actually want:
//   - Theme preset (Follow app / Light / Sepia / Dark / AMOLED)
//   - Font size + line height + paragraph spacing (sliders)
//   - Text alignment (start vs justify)
//   - Horizontal margin (narrow / normal / wide)
//
// **Controlled widget** — the caller (ReaderScreen) owns every value
// + persistence. This avoids subscribing to Drift streams from inside
// the reader subtree, which would make `pumpAndSettle` hang in widget
// tests. Trade-off: ReaderScreen threads several extra fields through
// its state; the sheet stays a pure controlled View.

import 'package:material_ui/material_ui.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/responsive_sheet.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../data/immersive_mode.dart' show immersiveModeSupported;

/// Bundle of current reader-settings values + setters. Keeps the
/// public-facing `showReaderSettingsSheet` signature short — one
/// record instead of N positional callbacks.
class ReaderSettingsBundle {
  const ReaderSettingsBundle({
    required this.preset,
    required this.fontSize,
    required this.lineHeight,
    required this.paragraphSpacing,
    required this.textAlign,
    required this.margin,
    required this.textWidth,
    required this.immersive,
    required this.keepScreenOn,
    required this.showProgress,
    required this.showImages,
    required this.hideHarakat,
    required this.showClockBattery,
    required this.onPresetChanged,
    required this.onFontSizeChanged,
    required this.onLineHeightChanged,
    required this.onParagraphSpacingChanged,
    required this.onTextAlignChanged,
    required this.onMarginChanged,
    required this.onTextWidthChanged,
    required this.onImmersiveChanged,
    required this.onKeepScreenOnChanged,
    required this.onShowProgressChanged,
    required this.onShowImagesChanged,
    required this.onHideHarakatChanged,
    required this.onShowClockBatteryChanged,
  });

  final ReaderThemePreset preset;
  final int fontSize;
  final double lineHeight;
  final double paragraphSpacing;
  final ReaderTextAlign textAlign;
  final ReaderMargin margin;

  /// How wide the text column may grow on a wide window.
  final ReaderTextWidth textWidth;

  /// Hide the SYSTEM bars along with the reader's own chrome.
  final bool immersive;

  final bool keepScreenOn;
  final bool showProgress;

  /// Whether a picture inside a chapter is drawn. Lives here rather
  /// than in a settings screen because it is a reading decision, made
  /// most often while looking at the chapter that prompted it.
  final bool showImages;

  /// Draw Arabic text without its harakat.
  final bool hideHarakat;

  /// In full screen, the time and battery at the foot of the page.
  final bool showClockBattery;

  final ValueChanged<ReaderThemePreset> onPresetChanged;
  final ValueChanged<int> onFontSizeChanged;
  final ValueChanged<double> onLineHeightChanged;
  final ValueChanged<double> onParagraphSpacingChanged;
  final ValueChanged<ReaderTextAlign> onTextAlignChanged;
  final ValueChanged<ReaderMargin> onMarginChanged;
  final ValueChanged<ReaderTextWidth> onTextWidthChanged;
  final ValueChanged<bool> onImmersiveChanged;
  final ValueChanged<bool> onKeepScreenOnChanged;
  final ValueChanged<bool> onShowProgressChanged;
  final ValueChanged<bool> onShowImagesChanged;
  final ValueChanged<bool> onHideHarakatChanged;
  final ValueChanged<bool> onShowClockBatteryChanged;
}

/// The window width from which the reader lays out for desktop / tablet:
/// a corner dock instead of a full-width bar, and a text column that
/// [ReaderTextWidth] can size.
const double kReaderWideWindow = 600;

/// Opens the reader settings sheet — bottom modal on phones,
/// trailing-edge side panel on tablet / desktop. See
/// `showResponsiveSheet` for the breakpoint contract.
Future<void> showReaderSettingsSheet(
  BuildContext context, {
  required ReaderSettingsBundle bundle,
}) async {
  final t = AppLocalizations.of(context);
  await showResponsiveSheet<void>(
    context,
    title: t.readerSettingsTitle,
    body: (_, scrollController) => ReaderSettingsControls(
      bundle: bundle,
      scrollController: scrollController,
    ),
  );
}

/// Every reader control, rendered identically wherever it appears.
///
/// There used to be two of these. The in-reader sheet carried the full
/// set; Settings → Reader re-implemented three of them (font size, line
/// height, theme) and simply lacked the other six — paragraph spacing,
/// text alignment, margin, keep-screen-on, progress, images. A user who
/// went looking in Settings for a knob they had seen mid-chapter did not
/// find it, and the two copies of the shared three had already started
/// to drift; the old preset row here even carried a comment saying it
/// "mirrors the version on SettingsReaderScreen", which is the problem
/// stated as a feature.
///
/// One widget, two hosts. The sheet supplies the reader's live values so
/// the open chapter repaints as you drag; the settings screen supplies
/// the persisted ones. Adding a control here adds it to both.
class ReaderSettingsControls extends StatefulWidget {
  const ReaderSettingsControls({
    super.key,
    required this.bundle,
    this.scrollController,
  });

  final ReaderSettingsBundle bundle;

  /// The sheet passes its draggable controller so the list scrolls with
  /// the sheet; a plain screen leaves it null.
  final ScrollController? scrollController;

  @override
  State<ReaderSettingsControls> createState() => _ReaderSettingsControlsState();
}

class _ReaderSettingsControlsState extends State<ReaderSettingsControls> {
  late ReaderThemePreset _preset = widget.bundle.preset;
  late int _fontSize = widget.bundle.fontSize;
  late double _lineHeight = widget.bundle.lineHeight;
  late double _paragraphSpacing = widget.bundle.paragraphSpacing;
  late ReaderTextAlign _textAlign = widget.bundle.textAlign;
  late ReaderMargin _margin = widget.bundle.margin;
  late ReaderTextWidth _textWidth = widget.bundle.textWidth;
  late bool _immersive = widget.bundle.immersive;
  late bool _keepScreenOn = widget.bundle.keepScreenOn;
  late bool _showProgress = widget.bundle.showProgress;
  late bool _showImages = widget.bundle.showImages;
  late bool _hideHarakat = widget.bundle.hideHarakat;
  late bool _showClockBattery = widget.bundle.showClockBattery;

  /// Re-syncs the mirrors when the HOST changes a value.
  ///
  /// The mirrors exist so a slider moves without a round-trip to the
  /// database, and `late` initialises them once. That is right for the
  /// sheet, which is handed a snapshot the reader has already loaded.
  /// It was wrong for Settings → Reader, which is handed STREAMS: that
  /// screen gates only on the theme preset and falls back to defaults
  /// for the other eight, so the mirrors latched those defaults while
  /// the streams were still loading and kept them. The screen showed 18
  /// sp for a reader set to 24, and Full screen ON for a reader that had
  /// it off — a settings page lying about the settings.
  ///
  /// Compares against the PREVIOUS BUNDLE, not against the mirror. The
  /// mirror deliberately runs ahead of the host while a slider is being
  /// dragged; syncing on mirror-difference would yank the thumb back on
  /// every echo from the database.
  @override
  void didUpdateWidget(ReaderSettingsControls old) {
    super.didUpdateWidget(old);
    final b = widget.bundle;
    final o = old.bundle;
    if (b.preset != o.preset) _preset = b.preset;
    if (b.fontSize != o.fontSize) _fontSize = b.fontSize;
    if (b.lineHeight != o.lineHeight) _lineHeight = b.lineHeight;
    if (b.paragraphSpacing != o.paragraphSpacing) {
      _paragraphSpacing = b.paragraphSpacing;
    }
    if (b.textAlign != o.textAlign) _textAlign = b.textAlign;
    if (b.margin != o.margin) _margin = b.margin;
    if (b.textWidth != o.textWidth) _textWidth = b.textWidth;
    if (b.immersive != o.immersive) _immersive = b.immersive;
    if (b.keepScreenOn != o.keepScreenOn) _keepScreenOn = b.keepScreenOn;
    if (b.showProgress != o.showProgress) _showProgress = b.showProgress;
    if (b.showImages != o.showImages) _showImages = b.showImages;
    if (b.hideHarakat != o.hideHarakat) _hideHarakat = b.hideHarakat;
    if (b.showClockBattery != o.showClockBattery) {
      _showClockBattery = b.showClockBattery;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    // Side padding INSIDE the list, plus the gutter that centres it at a
    // settings page's width on a wide window (zero in the sheet), so the
    // whole width still scrolls.
    return ContentGutter(
      maxWidth: ContentWidths.settings,
      builder: (context, gutter) => ListView(
        controller: widget.scrollController,
        // The sheet has its own chrome below; a full screen does not, and
        // under edge-to-edge the last row would sit under the gesture
        // pill. Every sibling settings screen adds this.
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg + gutter,
          0,
          AppSpacing.lg + gutter,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          AppSectionHeader(t.readerSettingsThemeSection),
          AppPanel(children: _buildPresetRows()),
          AppSectionHeader(t.readerSettingsTypographySection),
          AppPanel(
            children: [
              _SliderRow(
                label: t.readerSettingsFontSize,
                trailing: '${_fontSize}sp',
                value: _fontSize.toDouble(),
                min: 12,
                max: 28,
                divisions: 16,
                onChanged: (v) {
                  final next = v.round();
                  if (next == _fontSize) return;
                  setState(() => _fontSize = next);
                  widget.bundle.onFontSizeChanged(next);
                },
              ),
              _SliderRow(
                label: t.readerSettingsLineHeight,
                trailing: _lineHeight.toStringAsFixed(2),
                value: _lineHeight,
                min: 1.4,
                max: 2.2,
                divisions: 16,
                onChanged: (v) {
                  setState(() => _lineHeight = v);
                  widget.bundle.onLineHeightChanged(v);
                },
              ),
              _SliderRow(
                label: t.readerSettingsParagraphSpacing,
                trailing: _paragraphSpacing.toStringAsFixed(2),
                value: _paragraphSpacing,
                min: 0.4,
                max: 1.5,
                divisions: 22,
                onChanged: (v) {
                  setState(() => _paragraphSpacing = v);
                  widget.bundle.onParagraphSpacingChanged(v);
                },
              ),
            ],
          ),
          AppSectionHeader(t.readerSettingsLayoutSection),
          AppPanel(
            children: [
              _SegmentedRow(
                label: t.readerSettingsTextAlign,
                options: [
                  (
                    ReaderTextAlign.start,
                    t.readerTextAlignStart,
                    Icons.format_align_left_outlined,
                  ),
                  (
                    ReaderTextAlign.justify,
                    t.readerTextAlignJustify,
                    Icons.format_align_justify_outlined,
                  ),
                ],
                selected: _textAlign,
                onChanged: (v) {
                  setState(() => _textAlign = v);
                  widget.bundle.onTextAlignChanged(v);
                },
              ),
              _SegmentedRow(
                label: t.readerSettingsMargin,
                options: [
                  (
                    ReaderMargin.narrow,
                    t.readerMarginNarrow,
                    Icons.unfold_more_outlined,
                  ),
                  (
                    ReaderMargin.normal,
                    t.readerMarginNormal,
                    Icons.format_indent_increase_outlined,
                  ),
                  (
                    ReaderMargin.wide,
                    t.readerMarginWide,
                    Icons.format_indent_decrease_outlined,
                  ),
                ],
                selected: _margin,
                onChanged: (v) {
                  setState(() => _margin = v);
                  widget.bundle.onMarginChanged(v);
                },
              ),
              // Only where it can matter: no width option changes anything
              // on a phone-narrow window, and a control that visibly does
              // nothing reads as broken.
              if (MediaQuery.sizeOf(context).width >= kReaderWideWindow)
                _SegmentedRow(
                  label: t.readerSettingsTextWidth,
                  options: [
                    (
                      ReaderTextWidth.narrow,
                      t.readerTextWidthNarrow,
                      Icons.compress_outlined,
                    ),
                    (
                      ReaderTextWidth.normal,
                      t.readerTextWidthNormal,
                      Icons.width_normal_outlined,
                    ),
                    (
                      ReaderTextWidth.wide,
                      t.readerTextWidthWide,
                      Icons.width_wide_outlined,
                    ),
                    (
                      ReaderTextWidth.full,
                      t.readerTextWidthFull,
                      Icons.width_full_outlined,
                    ),
                  ],
                  selected: _textWidth,
                  onChanged: (v) {
                    setState(() => _textWidth = v);
                    widget.bundle.onTextWidthChanged(v);
                  },
                ),
            ],
          ),
          AppSectionHeader(t.readerSettingsReadingSection),
          AppPanel(
            children: [
              // Only where it does something: it hides Android's system
              // bars, and anywhere else the switch moved and nothing
              // happened. Desktop full screen is F11 / the reader's
              // top-bar button.
              if (immersiveModeSupported)
                AppListRow(
                  title: t.readerSettingsImmersive,
                  subtitle: t.readerSettingsImmersiveSubtitle,
                  leadingIcon: Icons.fullscreen_outlined,
                  trailing: AdaptiveSwitch(
                    value: _immersive,
                    onChanged: (v) {
                      setState(() => _immersive = v);
                      widget.bundle.onImmersiveChanged(v);
                    },
                  ),
                ),
              AppListRow(
                title: t.readerSettingsKeepScreenOn,
                subtitle: t.readerSettingsKeepScreenOnSubtitle,
                leadingIcon: Icons.visibility_outlined,
                trailing: AdaptiveSwitch(
                  value: _keepScreenOn,
                  onChanged: (v) {
                    setState(() => _keepScreenOn = v);
                    widget.bundle.onKeepScreenOnChanged(v);
                  },
                ),
              ),
              AppListRow(
                title: t.readerSettingsClockBattery,
                subtitle: t.readerSettingsClockBatterySubtitle,
                leadingIcon: Icons.schedule_outlined,
                trailing: AdaptiveSwitch(
                  value: _showClockBattery,
                  onChanged: (v) {
                    setState(() => _showClockBattery = v);
                    widget.bundle.onShowClockBatteryChanged(v);
                  },
                ),
              ),
              AppListRow(
                title: t.readerSettingsShowProgress,
                subtitle: t.readerSettingsShowProgressSubtitle,
                leadingIcon: Icons.percent_outlined,
                trailing: AdaptiveSwitch(
                  value: _showProgress,
                  onChanged: (v) {
                    setState(() => _showProgress = v);
                    widget.bundle.onShowProgressChanged(v);
                  },
                ),
              ),
              AppListRow(
                title: t.settingsReaderShowImages,
                subtitle: t.settingsReaderShowImagesSubtitle,
                leadingIcon: Icons.image_outlined,
                trailing: AdaptiveSwitch(
                  value: _showImages,
                  onChanged: (v) {
                    setState(() => _showImages = v);
                    widget.bundle.onShowImagesChanged(v);
                  },
                ),
              ),
              AppListRow(
                title: t.readerSettingsHideHarakat,
                subtitle: t.readerSettingsHideHarakatSubtitle,
                leadingIcon: Icons.text_fields_outlined,
                trailing: AdaptiveSwitch(
                  value: _hideHarakat,
                  onChanged: (v) {
                    setState(() => _hideHarakat = v);
                    widget.bundle.onHideHarakatChanged(v);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPresetRows() {
    final t = AppLocalizations.of(context);
    Widget tile(String label, ReaderThemePreset value, {String? subtitle}) =>
        _PresetRow(
          label: label,
          subtitle: subtitle,
          preset: value,
          selected: _preset == value,
          onTap: () {
            setState(() => _preset = value);
            widget.bundle.onPresetChanged(value);
          },
        );
    return [
      tile(
        t.readerThemeFollowApp,
        ReaderThemePreset.followApp,
        subtitle: t.readerThemeFollowAppSubtitle,
      ),
      tile(t.readerThemeLight, ReaderThemePreset.light),
      tile(t.readerThemeSepia, ReaderThemePreset.sepia),
      tile(t.readerThemeDark, ReaderThemePreset.dark),
      tile(t.readerThemeAmoled, ReaderThemePreset.amoled),
    ];
  }
}

/// Reader-preset row with a swatch leading.
class _PresetRow extends StatelessWidget {
  const _PresetRow({
    required this.label,
    required this.preset,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final String label;

  /// Only "Follow app" carries one — it is the preset whose behaviour is
  /// not obvious from a colour swatch. The explainer existed on the old
  /// settings screen and was lost when the two surfaces merged.
  final String? subtitle;
  final ReaderThemePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppListRow(
      title: label,
      subtitle: subtitle,
      leading: _PresetSwatch(preset: preset),
      onTap: onTap,
      trailing: selected
          ? Icon(Icons.check, size: 18, color: scheme.primary)
          : const SizedBox(width: 18),
    );
  }
}

class _PresetSwatch extends StatelessWidget {
  const _PresetSwatch({required this.preset});

  final ReaderThemePreset preset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (preset == ReaderThemePreset.followApp) {
      return Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outlineVariant, width: 0.6),
        ),
        child: ClipOval(
          child: Row(
            children: [
              Expanded(child: Container(color: scheme.surface)),
              Expanded(child: Container(color: scheme.inverseSurface)),
            ],
          ),
        ),
      );
    }
    final colors = resolveReaderColors(preset);
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: colors.background ?? scheme.surface,
        shape: BoxShape.circle,
        border: Border.all(color: scheme.outlineVariant, width: 0.6),
      ),
      child: Center(
        child: Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: colors.text ?? scheme.onSurface,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// Slider laid out like an [AppListRow]: title + value chip on top,
/// slider below.
class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.trailing,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String trailing;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 14, AppSpacing.lg, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
                ),
              ),
              Text(
                trailing,
                style: text.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: AdaptiveSlider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

/// Segmented control laid out like an [AppListRow]: title on top,
/// row of icon+label buttons below. Generic on T so it serves both
/// alignment + margin.
class _SegmentedRow<T> extends StatelessWidget {
  const _SegmentedRow({
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final List<(T, String, IconData)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 14, AppSpacing.lg, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<T>(
            segments: [
              for (final (value, label, icon) in options)
                ButtonSegment<T>(
                  value: value,
                  label: Text(label),
                  icon: Icon(icon),
                ),
            ],
            selected: {selected},
            showSelectedIcon: false,
            onSelectionChanged: (set) {
              if (set.isEmpty) return;
              onChanged(set.first);
            },
            style: SegmentedButton.styleFrom(
              backgroundColor: scheme.surfaceContainerLow,
              foregroundColor: scheme.onSurfaceVariant,
              selectedBackgroundColor: scheme.primaryContainer,
              selectedForegroundColor: scheme.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}
