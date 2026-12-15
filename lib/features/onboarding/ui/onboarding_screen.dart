// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// First-run setup.
//
// SHAPE, AND WHY
// --------------
// One frame, up to seven steps, one primary action. The frame never moves:
// brand mark and heading at the top, the step's own content in the
// middle, progress and the action at the bottom. Only the middle
// changes between steps, so the button the user is reaching for stays
// exactly where it was — a setup flow that re-lays-out under the thumb
// on every tap is the fastest way to make seven steps feel like twenty.
//
// WHAT GATES THE BUTTON
// ---------------------
// Almost nothing, on purpose. Language and theme both have working
// defaults, so the user can pass straight through. Only STORAGE can
// block, and only on Android, where nothing can be written until a
// folder grant exists — and even there the block is escapable, because
// a first launch that dead-ends at a system picker is unrecoverable if
// the picker misbehaves. Mihon hard-blocks the equivalent step; the
// escape hatch is a deliberate divergence, and it names what stays
// broken rather than pretending skipping is free.
//
// The last step cannot be required at all: adding a source needs a URL
// the user may not have yet.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/content_width.dart';
import '../data/onboarding_service.dart';
import 'steps/app_updates_step.dart';
import 'steps/onboarding_step.dart';
import 'steps/language_step.dart';
import 'steps/restore_step.dart';
import 'steps/notifications_step.dart';
import 'steps/sources_step.dart';
import 'steps/storage_step.dart';
import 'steps/theme_step.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with WidgetsBindingObserver {
  int _index = 0;

  /// Advance direction, so the outgoing and incoming panes slide the
  /// same way. Without it, going back animates forward and the motion
  /// contradicts the gesture.
  bool _forward = true;

  /// Notifications sit second-to-last — after the look-and-feel steps,
  /// before sources. Not last, because burying a permission ask at the
  /// very end is how it gets tapped past; not earlier, because it is the
  /// one ask here that nothing breaks without.
  ///
  /// Built rather than const, because the notifications step does not
  /// exist on platforms with no runtime grant to ask for — a step whose
  /// only button resolves instantly to "allowed" is a wasted screen.
  static final List<OnboardingStep> _steps = [
    // Restore leads. Someone arriving with a backup should not pick a
    // theme, a language and a set of sources by hand and only then be
    // offered the restore that would have set all three.
    const RestoreStep(),
    // Storage comes SECOND, immediately after restore, because it is the
    // one answer a backup cannot carry: `storage_root` names a folder on
    // the device the backup was made on, and an Android tree URI
    // restored onto a desktop points at nothing. Asking it here puts it
    // next to the note the restore step just showed saying exactly that
    // — rather than two unrelated questions later, by which point the
    // connection is gone.
    //
    // Language and theme follow, because for a restoring user the
    // restore has already set both, so they cost that user nothing where
    // they are. Mihon orders it the same way for the same reason
    // (Theme → Storage → Permissions → restore last); it just reaches it
    // from the other side, since it does not offer restore during setup
    // at all.
    const StorageStep(),
    const LanguageStep(),
    const ThemeStep(),
    if (notificationsAskable) const NotificationsStep(),
    // Right after notifications: the other permission, and like it one
    // that nothing breaks without.
    if (appUpdatesAskable) const AppUpdatesStep(),
    const SourcesStep(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _outer.dispose();
    super.dispose();
  }

  /// The header's scroll: on a short screen (landscape, large text) the
  /// header scrolls away before the step's list does. Reset per step, so
  /// each step opens with its title and explanation in view.
  final ScrollController _outer = ScrollController();

  void _showHeader() {
    if (_outer.hasClients) _outer.jumpTo(0);
  }

  /// System back, at the binding level rather than through a PopScope.
  ///
  /// Setup renders INSTEAD of the router, so while it is up there is no
  /// go_router in the tree and no back-button dispatcher for a PopScope
  /// to hear from — a PopScope here is simply never called, which is not
  /// obvious from reading it. Observing the binding is the one place a
  /// system back is guaranteed to arrive.
  ///
  /// Returning true on the first step is deliberate: setup IS the app at
  /// that point, so there is nothing behind it to go back to, and
  /// letting the press fall through would close the app mid-setup.
  @override
  Future<bool> didPopRoute() async {
    if (_index == 0) return true;
    _back();
    return true;
  }

  bool get _isLast => _index == _steps.length - 1;

  void _next() {
    if (_isLast) {
      ref.read(onboardingServiceProvider).markComplete();
      return;
    }
    HapticFeedback.lightImpact();
    _showHeader();
    setState(() {
      _forward = true;
      _index++;
    });
  }

  void _back() {
    if (_index == 0) return;
    _showHeader();
    setState(() {
      _forward = false;
      _index--;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final step = _steps[_index];
    final canAdvance = ref.watch(step.canAdvance);

    return Scaffold(
      body: SafeArea(
        // A column of form width on a big window: the header no longer
        // floats off to one side and Next is a button, not a 1232 px
        // bar. Steps rarely scroll on a desktop-tall window, so the
        // column itself is centred rather than given a gutter.
        child: ContentWidth(
          maxWidth: ContentWidths.form,
          child: Column(
            children: [
              // One scroll for the whole step: on a short screen (landscape,
              // 2x text) the header scrolls away first, then the step's own
              // list — a fixed header left room for about one row. The
              // footer (dots, Next, Back) stays pinned below.
              Expanded(
                child: NestedScrollView(
                  controller: _outer,
                  headerSliverBuilder: (context, _) => [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.xl,
                          AppSpacing.xl,
                          AppSpacing.xl,
                          AppSpacing.lg,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _BrandMark(),
                            const SizedBox(height: AppSpacing.xl),
                            // The heading is the STEP's, not the flow's. A
                            // constant "Welcome to Waraq" across four screens
                            // tells the user nothing about where they are.
                            Text(
                              step.title(t),
                              style: text.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              step.body(t),
                              style: text.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  body: _StepTransition(
                    index: _index,
                    forward: _forward,
                    child: Padding(
                      key: ValueKey(_index),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xl,
                      ),
                      child: step.build(context),
                    ),
                  ),
                ),
              ),
              _Footer(
                index: _index,
                total: _steps.length,
                canAdvance: canAdvance,
                blockedReason: step.blockedReason(AppLocalizations.of(context)),
                isLast: _isLast,
                onNext: _next,
                onBack: _index == 0 ? null : _back,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Slide + fade between steps, in the direction of travel.
///
/// Honours the OS "remove animations" setting by swapping the child
/// outright — a zero-duration transition is not the same thing as no
/// transition, and this app has already shipped one crash from treating
/// them as interchangeable.
class _StepTransition extends StatelessWidget {
  const _StepTransition({
    required this.index,
    required this.forward,
    required this.child,
  });

  final int index;
  final bool forward;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, if (current != null) current],
      ),
      transitionBuilder: (widget, animation) {
        final incoming = widget.key == ValueKey(index);
        // Shared axis: the arriving pane comes from the direction of
        // travel, the leaving one exits opposite it.
        final begin = incoming
            ? (forward ? 0.12 : -0.12)
            : (forward ? -0.12 : 0.12);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(begin, 0),
              end: Offset.zero,
            ).animate(animation),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Icon(
        Icons.auto_stories_outlined,
        size: 22,
        color: scheme.onPrimaryContainer,
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.index,
    required this.total,
    required this.canAdvance,
    required this.blockedReason,
    required this.isLast,
    required this.onNext,
    required this.onBack,
  });

  final int index;
  final int total;
  final bool canAdvance;

  /// Said above a disabled Next, so it is never disabled without a word.
  final String? blockedReason;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // A landscape phone has ~390 dp of height: the roomy gaps alone took
    // a sixth of it. Tighter there, same order.
    final short = MediaQuery.sizeOf(context).height < 480;
    final gap = short ? AppSpacing.sm : AppSpacing.lg;

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        gap,
        AppSpacing.xl,
        short ? AppSpacing.xs : AppSpacing.md,
      ),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: scheme.outlineVariant, width: 0.6),
        ),
      ),
      child: Column(
        children: [
          // Dots, not a bar: four steps is a countable number, and a
          // count tells the user how much is left far better than a
          // percentage of an unknown whole.
          Semantics(
            label: t.onboardingStepOf(index + 1, total),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < total; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == index ? 20 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == index
                          ? scheme.primary
                          // onSurfaceVariant at 80%: 3.4:1 (light) / 5.3:1 (dark)
                          // on surface; outlineVariant was ~1.1:1.
                          : scheme.onSurfaceVariant.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: gap),
          if (!canAdvance && blockedReason != null) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                blockedReason!,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          // Full width, and BELOW the dots rather than sharing a row
          // with Back. Sharing meant reserving Back's slot on step one
          // too, where nothing fills it, and the primary button sat
          // visibly pushed off-centre on the first screen anyone sees.
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: canAdvance ? onNext : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(isLast ? t.onboardingFinish : t.onboardingNext),
            ),
          ),
          // Back gets a slot present on EVERY step, so the primary button
          // does not move as it appears. At least a tap target tall, and
          // free to grow: a fixed 44 cut "Back" in half at 2x text.
          ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            child: onBack == null
                ? null
                : Center(
                    child: TextButton(
                      onPressed: onBack,
                      child: Text(t.onboardingBack),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
