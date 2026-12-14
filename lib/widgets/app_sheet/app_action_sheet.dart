// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// What screens call: ask, confirm, pick, type — each a floating sheet
// built from the kit in app_sheet.dart. There is no dialog version: one
// way to ask, everywhere.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/spacing.dart';
import '../../l10n/generated/app_localizations.dart';
import 'app_sheet.dart';
import 'app_sheet_card.dart';
import 'app_sheet_rows.dart';

/// One action of [showAppActionSheet].
class AppSheetAction<T> {
  const AppSheetAction({
    required this.value,
    required this.label,
    this.icon,
    this.destructive = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final bool destructive;
}

/// One choice of [showAppChoiceSheet] / [showAppMultiChoiceSheet].
class AppSheetChoice<T> {
  const AppSheetChoice({
    required this.value,
    required this.label,
    this.subtitle,
    this.leading,
  });

  final T value;
  final String label;
  final String? subtitle;
  final Widget? leading;
}

/// The question and its actions in one card, Cancel in its own card.
/// Completes with the tapped action's value; null when cancelled or
/// dismissed.
Future<T?> showAppActionSheet<T>({
  required BuildContext context,
  String? title,
  String? message,
  required List<AppSheetAction<T>> actions,
  String? cancelLabel,
}) {
  final cancel = cancelLabel ?? AppLocalizations.of(context).commonCancel;
  final hasHeader = title != null || message != null;
  return showAppSheet<T>(
    context: context,
    builder: (ctx) => AppSheetFrame(
      children: [
        AppSheetCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // When everything fits, nothing scrolls. When it does not
              // (large text, a landscape phone), the question and the
              // actions each scroll in their own share — the actions get
              // two thirds, so a long message can never push the one
              // button that matters out of view, and four actions at 2x
              // text still all reach the screen.
              if (hasHeader)
                Flexible(
                  child: SingleChildScrollView(
                    child: AppSheetHeader(title: title, message: message),
                  ),
                ),
              Flexible(
                flex: 2,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < actions.length; i++)
                        AppSheetActionRow(
                          label: actions[i].label,
                          icon: actions[i].icon,
                          destructive: actions[i].destructive,
                          divided: hasHeader || i > 0,
                          onTap: () => Navigator.of(ctx).pop(actions[i].value),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        AppSheetButtonCard(
          label: cancel,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
      ],
    ),
  );
}

/// Asks before something that cannot be taken back (files deleted, data
/// overwritten). True only when the user confirms; cancelling or
/// dismissing is false.
///
/// Anything that CAN be taken back should not ask at all: do it, and offer
/// Undo (`ScaffoldMessengerState.showUndoToast`).
Future<bool> confirmPermanentAction({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  IconData icon = Icons.delete_outline,
  String? cancelLabel,
}) async {
  final confirmed = await showAppActionSheet<bool>(
    context: context,
    title: title,
    message: message,
    cancelLabel: cancelLabel,
    actions: [
      AppSheetAction(
        value: true,
        label: confirmLabel,
        icon: icon,
        destructive: true,
      ),
    ],
  );
  return confirmed ?? false;
}

/// Picks one of [choices]: tapping a row picks it and closes; Cancel in its
/// own card. Null when cancelled or dismissed. [footer] rows (such as "New
/// category") go under the choices.
Future<T?> showAppChoiceSheet<T>({
  required BuildContext context,
  required String title,
  required List<AppSheetChoice<T>> choices,
  T? selected,
  String? message,
  List<Widget> footer = const [],
  String? cancelLabel,
}) {
  final cancel = cancelLabel ?? AppLocalizations.of(context).commonCancel;
  return showAppSheet<T>(
    context: context,
    builder: (ctx) => AppSheetFrame(
      children: [
        AppSheetCard(
          child: AppSheetList(
            header: AppSheetHeader(title: title, message: message),
            rows: [
              for (final c in choices)
                AppSheetOptionRow(
                  label: c.label,
                  subtitle: c.subtitle,
                  leading: c.leading,
                  selected: c.value == selected,
                  onTap: () => Navigator.of(ctx).pop(c.value),
                ),
              ...footer,
            ],
          ),
        ),
        AppSheetButtonCard(
          label: cancel,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
      ],
    ),
  );
}

/// Picks any number of [choices], confirmed with the filled [confirmLabel]
/// card. Null when dismissed; the chosen set otherwise (possibly empty).
Future<Set<T>?> showAppMultiChoiceSheet<T>({
  required BuildContext context,
  required String title,
  required List<AppSheetChoice<T>> choices,
  required Set<T> selected,
  required String confirmLabel,
  String? message,
}) {
  return showAppSheet<Set<T>>(
    context: context,
    builder: (ctx) => _MultiChoiceSheet<T>(
      title: title,
      message: message,
      choices: choices,
      initial: selected,
      confirmLabel: confirmLabel,
    ),
  );
}

/// Asks for one short line of text. The confirm card stays disabled until
/// [validate] accepts the trimmed input (default: not empty). Null when
/// dismissed; the trimmed text otherwise.
///
/// With [onSubmit] the sheet does the work before it closes (adding a
/// repository fetches it): the confirm card shows progress and takes no
/// second tap, and a returned message shows under the field — the sheet
/// stays open so the user can correct the input. Null from [onSubmit]
/// means done. It reports failures by returning a message, not throwing.
Future<String?> showAppTextInputSheet({
  required BuildContext context,
  required String title,
  required String confirmLabel,
  String? message,
  String? hint,
  String initialValue = '',
  TextInputType keyboardType = TextInputType.text,
  IconData? prefixIcon,
  bool Function(String value)? validate,
  Future<String?> Function(String value)? onSubmit,
}) {
  return showAppSheet<String>(
    context: context,
    // A swipe can't be held off while [onSubmit] runs (see showAppSheet);
    // Back and a tap outside are, by the sheet's PopScope.
    enableDrag: false,
    builder: (ctx) => _TextInputSheet(
      title: title,
      message: message,
      hint: hint,
      initialValue: initialValue,
      confirmLabel: confirmLabel,
      keyboardType: keyboardType,
      prefixIcon: prefixIcon,
      validate: validate ?? (v) => v.isNotEmpty,
      onSubmit: onSubmit,
    ),
  );
}

class _MultiChoiceSheet<T> extends StatefulWidget {
  const _MultiChoiceSheet({
    required this.title,
    required this.message,
    required this.choices,
    required this.initial,
    required this.confirmLabel,
  });

  final String title;
  final String? message;
  final List<AppSheetChoice<T>> choices;
  final Set<T> initial;
  final String confirmLabel;

  @override
  State<_MultiChoiceSheet<T>> createState() => _MultiChoiceSheetState<T>();
}

class _MultiChoiceSheetState<T> extends State<_MultiChoiceSheet<T>> {
  late final Set<T> _chosen = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    return AppSheetFrame(
      children: [
        AppSheetCard(
          child: AppSheetList(
            header: AppSheetHeader(
              title: widget.title,
              message: widget.message,
            ),
            rows: [
              for (final c in widget.choices)
                AppSheetOptionRow(
                  label: c.label,
                  subtitle: c.subtitle,
                  leading: c.leading,
                  multi: true,
                  selected: _chosen.contains(c.value),
                  onTap: () => setState(() {
                    if (!_chosen.remove(c.value)) _chosen.add(c.value);
                  }),
                ),
            ],
          ),
        ),
        AppSheetButtonCard(
          label: widget.confirmLabel,
          filled: true,
          onPressed: () => Navigator.of(context).pop(Set<T>.of(_chosen)),
        ),
      ],
    );
  }
}

class _TextInputSheet extends StatefulWidget {
  const _TextInputSheet({
    required this.title,
    required this.message,
    required this.hint,
    required this.initialValue,
    required this.confirmLabel,
    required this.keyboardType,
    required this.prefixIcon,
    required this.validate,
    required this.onSubmit,
  });

  final String title;
  final String? message;
  final String? hint;
  final String initialValue;
  final String confirmLabel;
  final TextInputType keyboardType;
  final IconData? prefixIcon;
  final bool Function(String value) validate;
  final Future<String?> Function(String value)? onSubmit;

  @override
  State<_TextInputSheet> createState() => _TextInputSheetState();
}

class _TextInputSheetState extends State<_TextInputSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// `onSubmit` in flight: progress on the confirm card,
  /// the field locked, and Enter or a second tap ignored.
  bool _busy = false;
  String? _error;

  String get _value => _controller.text.trim();
  bool get _valid => widget.validate(_value);

  Future<void> _submit() async {
    if (_busy || !_valid) return;
    final value = _value;
    final submit = widget.onSubmit;
    if (submit == null) {
      Navigator.of(context).pop(value);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final String? error;
    try {
      error = await submit(value);
    } catch (_) {
      if (mounted) setState(() => _busy = false);
      rethrow;
    }
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(value);
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Closing while [onSubmit] runs would drop its answer: the work still
    // finishes, and nobody hears how it went.
    return PopScope(
      canPop: !_busy,
      child: AppSheetFrame(
        children: [
          AppSheetCard(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSheetHeader(title: widget.title, message: widget.message),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.lg,
                    ),
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      enabled: !_busy,
                      keyboardType: widget.keyboardType,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        hintText: widget.hint,
                        prefixIcon: widget.prefixIcon == null
                            ? null
                            : Icon(widget.prefixIcon),
                        errorText: _error,
                        errorMaxLines: 3,
                      ),
                      // Editing answers the error: it goes until the next try.
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) => unawaited(_submit()),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AppSheetButtonCard(
            label: widget.confirmLabel,
            filled: true,
            busy: _busy,
            onPressed: _valid ? () => unawaited(_submit()) : null,
          ),
        ],
      ),
    );
  }
}
