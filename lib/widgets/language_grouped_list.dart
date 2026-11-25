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

import '../core/theme/spacing.dart';
import 'language_label.dart';

/// Header above one language's rows.
class LanguageHeader extends StatelessWidget {
  const LanguageHeader({super.key, required this.language}) : literal = null;

  /// Header carrying an already-resolved label (the "on this device"
  /// section), so it can't drift from the language headers beside it.
  const LanguageHeader.label(String this.literal, {super.key}) : language = '';

  final String language;
  final String? literal;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        literal ?? languageLabel(language),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Headers + rows for [items], grouped and sorted by language.
///
/// Ordered by the label the reader sees rather than the tag underneath
/// it — "العربية" filed under `a` is only sensible to whoever wrote the
/// code — then by name inside each language, which is what makes a
/// hundred-entry catalogue navigable.
List<Widget> languageGroupedChildren<T>({
  required List<T> items,
  required String Function(T) languageOf,
  required String Function(T) nameOf,
  required Widget Function(T) rowBuilder,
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
  for (final item in sorted) {
    final lang = languageOf(item);
    if (lang != lastLang) {
      if (lastLang != null) children.add(const Divider(height: 1));
      children.add(LanguageHeader(language: lang));
      lastLang = lang;
    }
    children.add(rowBuilder(item));
  }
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
  });

  final List<T> items;
  final String Function(T) languageOf;
  final String Function(T) nameOf;
  final Widget Function(T) rowBuilder;
  final bool shrinkWrap;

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
      ),
    );
  }
}
