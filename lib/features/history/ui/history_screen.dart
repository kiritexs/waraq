// Phase 1.6 placeholder. Real implementation in Phase 4.

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.tabHistory)),
      body: Center(
        child: Text(
          '${t.tabHistory} — placeholder',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }
}
