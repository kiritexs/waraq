// Adaptive destructive confirmation dialog.
// See ARCHITECTURE.md §17.9 — iOS gets the native red-text confirm.
// Use for "Delete novel from library?", "Clear history?", etc.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';

/// Shows a destructive confirmation dialog. Returns:
/// - `true`  when the user confirms the destructive action,
/// - `false` when the user cancels,
/// - `null`  when the dialog is dismissed without a choice (e.g., back tap).
Future<bool?> showAdaptiveDestructiveDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String destructiveLabel,
  String? cancelLabel,
}) {
  // Localized by default: this one string sat in English on EVERY
  // destructive dialog in the app, including the Arabic locale.
  final cancel = cancelLabel ?? AppLocalizations.of(context).commonCancel;
  if (Theme.of(context).platform == TargetPlatform.iOS) {
    return showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(cancel),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(destructiveLabel),
          ),
        ],
      ),
    );
  }
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(ctx).colorScheme.error,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(destructiveLabel),
        ),
      ],
    ),
  );
}
