// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// One language-sectioned list, used by every extension list there is.
//
// Mihon's extension screen is a single column of sections — pending
// updates, then installed, then one header PER LANGUAGE across
// everything available — and that is the shape a reader with thirty
// sources needs: the headers are what make a long catalogue skimmable
// rather than a wall.
//
// This lives here rather than in Browse because the Available list had
// no grouping at all while the installed list beside it did, so the same
// screen answered "how are extensions organised" two different ways
// depending on how far you had scrolled.
//
// SORTS ITS OWN INPUT. The earlier version detected a header boundary by
// watching the language change between adjacent rows, which silently
// depends on the caller having sorted first — an unsorted list produced
// the same header several times instead of one section.

import 'package:material_ui/material_ui.dart';

import 'app_panel.dart';
import 'language_label.dart';

/// Header above one language's rows.
class LanguageHeader extends StatelessWidget {
  const LanguageHeader({super.key, required this.language, this.prefix})
    : literal = null;

  /// Header carrying an already-resolved label (the "on this device"
  /// section), so it can't drift from the language headers beside it.
  const LanguageHeader.label(String this.literal, {super.key})
    : language = '',
      prefix = null;

  final String language;
  final String? literal;

  /// Names the list the group belongs to: "Installed · English".
  final String? prefix;

  /// The app's one section-header style (UI/UX batch 2, decision 5) —
  /// it used to be a grey band of its own.
  @override
  Widget build(BuildContext context) {
    final label = literal ?? languageLabel(language);
    return AppSectionHeader(prefix == null ? label : '$prefix · $label');
  }
}

/// Headers + rows for [items], grouped and sorted by language.
///
/// Ordered by the label the reader sees rather than the tag underneath
/// it — "العربية" filed under `a` is only sensible to whoever wrote the
/// code — then by name inside each language, which is what makes a
/// hundred-entry catalogue navigable.
///
/// Each language's rows sit in one [AppPanel] under its header (the
/// approved board 5A); [headerPrefix] names the list in every header
/// ("Installed · English"), and [panelPadding] insets the panels for a
/// list that has no side padding of its own.
List<Widget> languageGroupedChildren<T>({
  required List<T> items,
  required String Function(T) languageOf,
  required String Function(T) nameOf,
  required Widget Function(T) rowBuilder,
  String? headerPrefix,
  EdgeInsetsGeometry panelPadding = EdgeInsets.zero,
}) {
  final sorted = [...items]
    ..sort((a, b) {
      final byLang = languageLabel(
        languageOf(a),
      ).compareTo(languageLabel(languageOf(b)));
      if (byLang != 0) return byLang;
      return nameOf(a).toLowerCase().compareTo(nameOf(b).toLowerCase());
    });

  final children = <Widget>[];
  String? lastLang;
  var rows = <Widget>[];
  void closeGroup() {
    if (rows.isEmpty) return;
    children.add(
      Padding(
        padding: panelPadding,
        child: AppPanel(children: rows),
      ),
    );
    rows = <Widget>[];
  }

  for (final item in sorted) {
    final lang = languageOf(item);
    if (lang != lastLang) {
      closeGroup();
      // The header's own top space separates the groups; no divider.
      children.add(LanguageHeader(language: lang, prefix: headerPrefix));
      lastLang = lang;
    }
    rows.add(rowBuilder(item));
  }
  closeGroup();
  return children;
}

/// The scrollable form, for a list that owns its own viewport.
class LanguageGroupedList<T> extends StatelessWidget {
  const LanguageGroupedList({
    super.key,
    required this.items,
    required this.languageOf,
    required this.nameOf,
    required this.rowBuilder,
    this.shrinkWrap = false,
    this.headerPrefix,
    this.panelPadding = EdgeInsets.zero,
  });

  final List<T> items;
  final String Function(T) languageOf;
  final String Function(T) nameOf;
  final Widget Function(T) rowBuilder;
  final bool shrinkWrap;
  final String? headerPrefix;
  final EdgeInsetsGeometry panelPadding;

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      // When scrollable (Sources tab) clear the floating nav; when nested
      // (shrinkWrap, inside the Extensions list) the outer list owns it.
      padding: shrinkWrap
          ? EdgeInsets.zero
          : EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      children: languageGroupedChildren(
        items: items,
        languageOf: languageOf,
        nameOf: nameOf,
        rowBuilder: rowBuilder,
        headerPrefix: headerPrefix,
        panelPadding: panelPadding,
      ),
    );
  }
}
