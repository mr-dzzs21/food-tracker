import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../router.dart';
import 'onboarding_controller.dart';

/// Whether this phone should get the onboarding: a fresh installation (no
/// goal, no diary entry) that neither finished nor skipped it. Someone who
/// already uses the app is marked "done" without seeing it. Turns false as
/// soon as the onboarding is finished or skipped.
final onboardingDueProvider = FutureProvider<bool>((ref) async {
  final status = await ref.watch(onboardingStatusProvider.future);
  if (status != null) return false;
  final db = ref.read(databaseProvider);
  final hasGoal = await db.select(db.userGoal).getSingleOrNull() != null;
  final hasEntries =
      await (db.select(db.diaryEntries)..limit(1)).getSingleOrNull() != null;
  if (hasGoal || hasEntries) {
    await ref
        .read(onboardingStatusProvider.notifier)
        .set(OnboardingStatus.done);
    return false;
  }
  return true;
});

bool _holdingFirstFrame = false;

/// Whether the launch screen is still up (see [holdFirstFrame]).
bool get holdingFirstFrame => _holdingFirstFrame;

/// Keeps the launch screen up until it is clear whether the onboarding
/// comes, so a new user sees the onboarding first and never "Heute" for a
/// moment. Called once in `main`; at the latest after [maxWait] the app
/// shows anyway.
void holdFirstFrame({Duration maxWait = const Duration(seconds: 2)}) {
  if (_holdingFirstFrame) return;
  _holdingFirstFrame = true;
  WidgetsBinding.instance.deferFirstFrame();
  Timer(maxWait, releaseFirstFrame);
}

/// Lets the app draw (see [holdFirstFrame]). Does nothing when nothing is
/// held, e.g. in tests or after the first time.
void releaseFirstFrame() {
  if (!_holdingFirstFrame) return;
  _holdingFirstFrame = false;
  WidgetsBinding.instance.allowFirstFrame();
}

/// Sits on "Heute": for a new user it opens the onboarding right away, as
/// the first screen of the app (no slide-in; [releaseFirstFrame] once it is
/// built). Only while "Heute" is on screen, and once per app start.
class OnboardingGate extends ConsumerStatefulWidget {
  const OnboardingGate({super.key});

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate> {
  bool _shown = false;

  void _update({required bool visible, required AsyncValue<bool> due}) {
    if (_shown) return;
    if (due.value == false || due.hasError) {
      releaseFirstFrame();
      return;
    }
    if (due.value != true || !visible) return;
    _shown = true;
    // Not while building: right after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(GoRouter.of(context).push(Routes.onboardingFirst));
    });
  }

  @override
  Widget build(BuildContext context) {
    _update(
      visible: TickerMode.valuesOf(context).enabled,
      due: ref.watch(onboardingDueProvider),
    );
    return const SizedBox.shrink();
  }
}
