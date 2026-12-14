// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Per-plugin settings sheet — Phase 5b.
//
// Rendered as a modal bottom sheet from the Browse → Extensions row
// overflow menu's "Settings" item. The schema is read fresh from the
// plugin's JS source via `extractSettingsSchema`; persisted values are
// layered on top via `PluginSettingsService.getMany`. On save:
//   - Empty schema → menu item should be hidden upstream (this sheet
//     shouldn't open in that case).
//   - Form values are serialized to strings keyed by `SettingSchema.key`
//     and passed to `PluginSettingsService.setMany`.
//   - "Reset to defaults" clears persisted rows; the form fields reload
//     from schema defaults the next time the sheet opens.
//
// Fields by type:
//   - text     → TextField
//   - password → TextField(obscureText)
//   - boolean  → SwitchListTile
//   - select   → DropdownButton fed from schema.options
//   - integer  → TextField(number) + clamp on save via min/max

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/plugins/plugin_settings_schema.dart';
import '../../../core/plugins/plugin_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_toast.dart';

/// Opens the settings sheet for [plugin]. Returns when the user
/// dismisses the sheet (save or cancel).
Future<void> showPluginSettingsSheet(
  BuildContext context, {
  required PluginEntity plugin,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetCtx) => _PluginSettingsSheet(plugin: plugin),
  );
}

class _PluginSettingsSheet extends ConsumerStatefulWidget {
  const _PluginSettingsSheet({required this.plugin});

  final PluginEntity plugin;

  @override
  ConsumerState<_PluginSettingsSheet> createState() =>
      _PluginSettingsSheetState();
}

class _PluginSettingsSheetState extends ConsumerState<_PluginSettingsSheet> {
  /// Either the schema is being loaded (`null`) or it's loaded — at
  /// which point we keep `_values` keyed by schema key.
  List<SettingSchema>? _schema;
  Map<String, String> _values = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Two awaits, so two chances for the sheet to be dismissed underneath
    // us — an unguarded setState here throws on a disposed State. And any
    // throw used to leave `_schema` null forever, i.e. a sheet that spins
    // for eternity with no error and no way to tell what happened; the
    // catch resolves it to "no settings" instead.
    List<SettingSchema> schema = const [];
    Map<String, String> persisted = const {};
    try {
      schema = await extractSettingsSchema(widget.plugin.jsCode);
      persisted = await ref
          .read(pluginSettingsServiceProvider)
          .getMany(widget.plugin.id);
    } catch (e) {
      log.w('[plugin-settings] could not load schema: $e');
    }
    if (!mounted) return;
    setState(() {
      _schema = schema;
      _values = {
        for (final entry in schema) entry.key: entry.defaultValue,
        ...persisted,
      };
    });
  }

  Future<void> _save() async {
    if (_saving || _schema == null) return;
    setState(() => _saving = true);
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      // Clamp integer values to [min, max] before persisting.
      final cleaned = <String, String>{};
      for (final entry in _schema!) {
        final raw = _values[entry.key] ?? entry.defaultValue;
        if (entry.type == SettingType.integer) {
          final parsed =
              int.tryParse(raw) ?? int.tryParse(entry.defaultValue) ?? 0;
          var clamped = parsed;
          if (entry.min != null && clamped < entry.min!) clamped = entry.min!;
          if (entry.max != null && clamped > entry.max!) clamped = entry.max!;
          cleaned[entry.key] = '$clamped';
        } else {
          cleaned[entry.key] = raw;
        }
      }
      await ref
          .read(pluginSettingsServiceProvider)
          .setMany(widget.plugin.id, cleaned);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (_) {
      messenger?.showErrorToast(t.pluginSettingsSaveFailed);
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetToDefaults() async {
    if (_schema == null) return;
    await ref.read(pluginSettingsServiceProvider).clear(widget.plugin.id);
    // The sheet is dismissible, and the clear is a database write the
    // user can outrun: closing it mid-reset used to call setState on a
    // disposed State and throw.
    if (!mounted) return;
    setState(() {
      _values = {for (final s in _schema!) s.key: s.defaultValue};
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final schema = _schema;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.sm,
          // Lift above the on-screen keyboard.
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: schema == null
            ? const Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: Center(child: AdaptiveProgressIndicator()),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.pluginSettingsTitle,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: _saving ? null : _resetToDefaults,
                        child: Text(t.pluginSettingsResetDefaults),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      widget.plugin.name,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: schema.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.md),
                      itemBuilder: (_, i) {
                        final entry = schema[i];
                        return _SettingField(
                          entry: entry,
                          value: _values[entry.key] ?? entry.defaultValue,
                          onChanged: (v) =>
                              setState(() => _values[entry.key] = v),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: Text(t.pluginSettingsCancel),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: AdaptiveProgressIndicator(),
                              )
                            : Text(t.pluginSettingsSave),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

/// One form field rendered from a [SettingSchema] entry. Stateless —
/// all state lives in the parent sheet so the Save button can read it
/// at the bottom.
class _SettingField extends StatelessWidget {
  const _SettingField({
    required this.entry,
    required this.value,
    required this.onChanged,
  });

  final SettingSchema entry;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    switch (entry.type) {
      case SettingType.boolean:
        return SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(entry.label),
          value: value == 'true',
          onChanged: (v) => onChanged(v ? 'true' : 'false'),
        );
      case SettingType.select:
        final options = entry.options ?? const <SettingOption>[];
        return InputDecorator(
          decoration: InputDecoration(labelText: entry.label),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: options.any((o) => o.value == value) ? value : null,
              items: [
                for (final o in options)
                  DropdownMenuItem(value: o.value, child: Text(o.label)),
              ],
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        );
      case SettingType.integer:
        return TextFormField(
          initialValue: value,
          decoration: InputDecoration(
            labelText: entry.label,
            helperText: entry.min != null || entry.max != null
                ? 'Range: ${entry.min ?? '−∞'}..${entry.max ?? '∞'}'
                : null,
          ),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: onChanged,
        );
      case SettingType.password:
        return TextFormField(
          initialValue: value,
          decoration: InputDecoration(labelText: entry.label),
          obscureText: true,
          onChanged: onChanged,
        );
      case SettingType.text:
        return TextFormField(
          initialValue: value,
          decoration: InputDecoration(labelText: entry.label),
          onChanged: onChanged,
        );
    }
  }
}
