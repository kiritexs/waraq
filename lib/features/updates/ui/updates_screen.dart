// Phase 1.6 placeholder. Updates feed — new chapters detected for
// tracked novels. Real implementation in Phase 4.

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';

class UpdatesScreen extends StatelessWidget {
  const UpdatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.tabUpdates)),
      body: Center(
        child: Text(
          '${t.tabUpdates} — placeholder',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }
}
