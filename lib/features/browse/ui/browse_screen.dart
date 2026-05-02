// Phase 1.6 placeholder. Real implementation in Phase 4.

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';

class BrowseScreen extends StatelessWidget {
  const BrowseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.tabBrowse)),
      body: Center(
        child: Text(
          '${t.tabBrowse} — placeholder',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }
}
