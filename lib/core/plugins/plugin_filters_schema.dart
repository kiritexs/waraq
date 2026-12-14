// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Per-source SEARCH FILTERS — schema models + parser + extractor.
//
// A plugin declares optional search filters as a static array on its
// exported source object. They drive the "Filter" tab in Source Detail:
// the host renders a control per filter, collects the user's values into
// a `{ key: value }` object, and passes it as a trailing argument to
// `getPopular(page, filters)` / `getLatest(page, filters)` /
// `search(query, page, filters)`. Plugins that ignore the argument keep
// working unchanged (the contract is additive + backward-compatible).
//
// ```js
// filters: [
//   { key: 'genre', label: 'Genre', type: 'multiselect',
//     options: [ {value:'1', label:'Action'}, {value:'2', label:'Romance'} ],
//     default: [] },
//   { key: 'sort', label: 'Sort by', type: 'select', default: 'popular',
//     options: [ {value:'popular', label:'Popular'}, {value:'new', label:'New'} ] },
//   { key: 'completed', label: 'Completed only', type: 'boolean', default: false },
//   { key: 'q', label: 'Keyword', type: 'text', default: '' },
// ]
// ```
//
// Value types passed to the plugin: select/text → String, multiselect →
// List<String>, boolean → bool.

import 'dart:convert';

import 'sandboxed_eval.dart';

/// Supported filter control types.
enum FilterType { select, multiselect, boolean, text }

/// One option in a `select` / `multiselect` filter.
class FilterOption {
  const FilterOption({required this.value, required this.label});

  factory FilterOption.fromJson(Map<String, dynamic> json) {
    final value = (json['value'] as Object?)?.toString() ?? '';
    return FilterOption(
      value: value,
      label: (json['label'] as String?) ?? value,
    );
  }

  final String value;
  final String label;
}

/// One filter in a plugin's schema. [defaultValue] is kept as the raw
/// JSON value (String / bool / List) so the UI can seed the control;
/// [initialValue] normalises a missing default per [type].
class FilterSchema {
  const FilterSchema({
    required this.key,
    required this.label,
    required this.type,
    this.defaultValue,
    this.options,
  });

  factory FilterSchema.fromJson(Map<String, dynamic> json) {
    final typeStr = (json['type'] as String?)?.toLowerCase() ?? 'select';
    final type = FilterType.values.firstWhere(
      (t) => t.name == typeStr,
      orElse: () => FilterType.select,
    );
    final hasOptions =
        type == FilterType.select || type == FilterType.multiselect;
    final options = hasOptions && json['options'] is List
        ? (json['options'] as List)
              .whereType<Map<String, dynamic>>()
              .map(FilterOption.fromJson)
              .toList(growable: false)
        : null;
    return FilterSchema(
      key: json['key'] as String,
      label: (json['label'] as String?) ?? (json['key'] as String),
      type: type,
      defaultValue: json['default'],
      options: options,
    );
  }

  final String key;
  final String label;
  final FilterType type;
  final Object? defaultValue;
  final List<FilterOption>? options;

  /// The value the control should start at when nothing is persisted.
  Object initialValue() {
    final d = defaultValue;
    switch (type) {
      case FilterType.boolean:
        return d is bool ? d : (d?.toString() == 'true');
      case FilterType.multiselect:
        if (d is List) return d.map((e) => e.toString()).toList();
        return <String>[];
      case FilterType.select:
        if (d != null) return d.toString();
        return (options != null && options!.isNotEmpty)
            ? options!.first.value
            : '';
      case FilterType.text:
        return d?.toString() ?? '';
    }
  }
}

/// Parses plain-JSON filter maps into typed [FilterSchema]s. Skips
/// entries missing a `key`.
List<FilterSchema> parseFiltersSchema(List<dynamic>? raw) {
  if (raw == null) return const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .where((m) => m['key'] is String)
      .map(FilterSchema.fromJson)
      .toList(growable: false);
}

/// Evaluates [jsCode] in a fresh sandboxed [JsRuntime] purely to read the
/// static `module.exports.filters` array. No `app.*` host APIs — the
/// filter declaration must be a static array. Returns an empty list when
/// the plugin declares nothing or evaluation fails.
Future<List<FilterSchema>> extractFiltersSchema(String jsCode) async {
  // Runs in a THROWAWAY ISOLATE with a hard deadline — reading a declared
  // schema executes the plugin's entire top-level source, and this used to
  // happen synchronously on the main isolate, where a runaway plugin froze
  // the UI permanently AND made itself un-uninstallable. See
  // `sandboxed_eval.dart`.
  final raw = await evaluateSandboxed(
    jsCode,
    'JSON.stringify(((globalThis.module || {}).exports || {}).filters || [])',
  );
  if (raw == null) return const [];
  try {
    return parseFiltersSchema(jsonDecode(raw) as List);
  } catch (_) {
    return const [];
  }
}
