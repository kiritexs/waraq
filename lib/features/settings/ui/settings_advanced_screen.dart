// Settings → Advanced — user-configurable default User-Agent.
//
// The UA is sent with every source/plugin request (see
// `UserAgentInterceptor`). Some sources — especially behind Cloudflare —
// only respond to a real browser's UA, so this is the Mihon-style escape
// hatch: paste your phone/desktop browser's User-Agent. Empty = the
// built-in default. A Cloudflare per-host solved UA still overrides this
// for that host (the cf_clearance cookie is bound to it).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/user_agent.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_panel.dart';

class SettingsAdvancedScreen extends ConsumerStatefulWidget {
  const SettingsAdvancedScreen({super.key});

  @override
  ConsumerState<SettingsAdvancedScreen> createState() =>
      _SettingsAdvancedScreenState();
}

class _SettingsAdvancedScreenState
    extends ConsumerState<SettingsAdvancedScreen> {
  final _controller = TextEditingController();

  /// The field is seeded once from the persisted value (which resolves
  /// asynchronously). After that the user owns the text — we don't clobber
  /// their in-progress edit on every stream tick.
  bool _seeded = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    await ref.read(appSettingsServiceProvider).setUserAgent(_controller.text);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    // Plain showSnackBar (not the error helper) — this is a confirmation.
    messenger?.showSnackBar(SnackBar(content: Text(t.settingsUserAgentSaved)));
  }

  Future<void> _reset() async {
    await ref.read(appSettingsServiceProvider).setUserAgent(null);
    if (!mounted) return;
    setState(() => _controller.text = defaultUserAgent);
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final effective = ref.watch(userAgentProvider).valueOrNull;
    if (!_seeded && effective != null) {
      _controller.text = effective;
      _seeded = true;
    }
    final current = _controller.text.trim();
    final isDefault = current.isEmpty || current == defaultUserAgent;
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsAdvanced)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: [
          AppSectionHeader(t.settingsUserAgentTitle),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Text(
              t.settingsUserAgentDescription,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _controller,
            minLines: 2,
            maxLines: 5,
            keyboardType: TextInputType.multiline,
            decoration: InputDecoration(
              labelText: t.cloudflareUserAgentLabel,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            // Rebuild so the Reset button enables/disables as the user edits.
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isDefault ? null : _reset,
                  child: Text(t.settingsUserAgentReset),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: FilledButton(
                  onPressed: _save,
                  child: Text(t.settingsUserAgentSave),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
