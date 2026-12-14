// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Shows first-run setup INSTEAD of the app, until it is finished.
//
// A gate rather than a route, for the same reason the lock is one: a
// redirect has to run against an async setting on every navigation, and
// the failure mode when it races is a redirect loop the user cannot
// escape. Swapping the subtree is one decision, made once, with no
// router involvement at all.
//
// It sits INSIDE the lock gate — nothing renders above the lock cover —
// and outside everything else, so setup gets the whole window.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/onboarding_service.dart';
import 'onboarding_screen.dart';

class OnboardingGate extends ConsumerWidget {
  const OnboardingGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.watch(onboardingCompleteProvider);

    return done.when(
      // Hold a blank frame rather than guessing. Guessing "complete"
      // flashes the library at a first-time user; guessing "incomplete"
      // flashes setup at everyone else, on every cold start. The read is
      // one local row and resolves within a frame or two.
      loading: () => const _Blank(),
      error: (_, _) => child,
      data: (isComplete) => isComplete ? child : const _OnboardingHost(),
    );
  }
}

/// Setup replaces the ROUTER, so there is no Navigator beneath it —
/// and without one, a modal sheet (the add-repository flow) has nothing
/// to insert into and throws. A local Navigator gives setup its own
/// route stack without involving go_router, whose routes all assume the
/// app shell that setup exists to precede.
class _OnboardingHost extends StatelessWidget {
  const _OnboardingHost();

  @override
  Widget build(BuildContext context) {
    return Navigator(
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const OnboardingScreen(),
      ),
    );
  }
}

class _Blank extends StatelessWidget {
  const _Blank();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: const SizedBox.expand(),
    );
  }
}
