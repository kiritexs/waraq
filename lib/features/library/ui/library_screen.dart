// Phase 1.6 placeholder. Real implementation: ARCHITECTURE.md §18.

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.tabLibrary)),
      body: Center(
        child: Text(
          '${t.tabLibrary} — placeholder',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }
}
