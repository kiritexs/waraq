// Phase 1.6 placeholder. Lands here from the "More" tab. Real
// implementation lists Downloads, Settings, About sub-pages.

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.tabMore)),
      body: Center(
        child: Text(
          '${t.tabMore} — placeholder',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }
}
