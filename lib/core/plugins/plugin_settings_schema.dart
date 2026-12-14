// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Per-plugin settings — schema models + parser + extractor.
//
// A plugin declares its settings as a static array on its exported
// source object:
//
// ```js
// settings: [
//   { key: 'mirror', label: 'Preferred mirror', type: 'select',
//     default: 'main',
//     options: [ {value:'main', label:'Main'}, {value:'eu', label:'EU'} ] },
//   { key: 'show_drafts', label: 'Show drafts', type: 'boolean', default: false },
//   { key: 'username', label: 'Username', type: 'text', default: '' },
//   { key: 'password', label: 'Password', type: 'password', default: '' },
//   { key: 'min_chapter_count', label: 'Hide novels with fewer than N chapters',
//     type: 'integer', default: 1, min: 0, max: 1000 },
// ]
// ```
//
// Values are stored as strings in the `plugin_settings` Drift table —
// the `type` tells the UI how to render and parse them. For booleans
// we use the literal `"true"` / `"false"`; for integers, the decimal
// string.

import 'dart:convert';

import 'sandboxed_eval.dart';

/// Supported field types — keep in sync with the settings contract.
enum SettingType { text, password, boolean, select, integer }

/// One option in a `select` field.
class SettingOption {
  const SettingOption({required this.value, required this.label});

  factory SettingOption.fromJson(Map<String, dynamic> json) {
    final value = (json['value'] as Object?)?.toString() ?? '';
    return SettingOption(
      value: value,
      label: (json['label'] as String?) ?? value,
    );
  }

  final String value;
  final String label;
}

/// One setting in a plugin's schema. `defaultValue` is stored as a
/// string so we don't have to thread typed `dynamic` through the UI;
/// the [type] tells callers how to parse.
class SettingSchema {
  const SettingSchema({
    required this.key,
    required this.label,
    required this.type,
    required this.defaultValue,
    this.options,
    this.min,
    this.max,
  });

  factory SettingSchema.fromJson(Map<String, dynamic> json) {
    final typeStr = (json['type'] as String?)?.toLowerCase() ?? 'text';
    final type = SettingType.values.firstWhere(
      (t) => t.name == typeStr,
      orElse: () => SettingType.text,
    );
    final options = type == SettingType.select && json['options'] is List
        ? (json['options'] as List)
              .whereType<Map<String, dynamic>>()
              .map(SettingOption.fromJson)
              .toList(growable: false)
        : null;
    return SettingSchema(
      key: json['key'] as String,
      label: (json['label'] as String?) ?? (json['key'] as String),
      type: type,
      defaultValue: _coerceDefault(json['default'], type),
      options: options,
      min: (json['min'] as num?)?.toInt(),
      max: (json['max'] as num?)?.toInt(),
    );
  }

  final String key;
  final String label;
  final SettingType type;
  final String defaultValue;
  final List<SettingOption>? options;
  final int? min;
  final int? max;

  static String _coerceDefault(Object? raw, SettingType type) {
    if (raw == null) {
      return switch (type) {
        SettingType.boolean => 'false',
        SettingType.integer => '0',
        _ => '',
      };
    }
    return raw.toString();
  }
}

/// Parses a list of plain-JSON setting maps into typed [SettingSchema]s.
/// Skips entries missing a `key`.
List<SettingSchema> parseSettingsSchema(List<dynamic>? raw) {
  if (raw == null) return const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .where((m) => m['key'] is String)
      .map(SettingSchema.fromJson)
      .toList(growable: false);
}

/// Evaluates [jsCode] in a fresh, sandboxed [JsRuntime] purely to read
/// `module.exports.settings`. **Does NOT** set up any `app.*` host
/// APIs — schema declaration must be a static array that doesn't
/// require Dio or DB access. Returns an empty list if the plugin
/// declares nothing, or if evaluation errors out.
Future<List<SettingSchema>> extractSettingsSchema(String jsCode) async {
  // Runs in a THROWAWAY ISOLATE with a hard deadline — reading a declared
  // schema executes the plugin's entire top-level source, and this used to
  // happen synchronously on the main isolate, where a runaway plugin froze
  // the UI permanently AND made itself un-uninstallable. See
  // `sandboxed_eval.dart`.
  final raw = await evaluateSandboxed(
    jsCode,
    'JSON.stringify(((globalThis.module || {}).exports || {}).settings || [])',
  );
  if (raw == null) return const [];
  try {
    return parseSettingsSchema(jsonDecode(raw) as List);
  } catch (_) {
    return const [];
  }
}
