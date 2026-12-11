import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../router.dart';
import 'onboarding_controller.dart';

/// How long a new user sees "Heute" before the onboarding comes.
const onboardingDelay = Duration(seconds: 5);

/// Whether this phone should get the onboarding: a fresh installation (no
/// goal, no diary entry) that neither finished nor skipped it. Someone who
/// already uses the app is marked "done" without seeing it.
final onboardingDueProvider = FutureProvider<bool>((ref) async {
  final status = await ref.read(onboardingStatusProvider.future);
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

/// Sits on "Heute": for a new user it opens the onboarding after
/// [onboardingDelay] – counted only while "Heute" is on screen (another tab
/// or a page on top pauses it). Opens it once per app start.
class OnboardingGate extends ConsumerStatefulWidget {
  const OnboardingGate({super.key});

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate> {
  Timer? _timer;
  bool _shown = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _update({required bool visible, required bool due}) {
    if (_shown || !due || !visible) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer(onboardingDelay, () {
      _timer = null;
      if (!mounted || _shown) return;
      _shown = true;
      unawaited(GoRouter.of(context).push(Routes.onboarding));
    });
  }

  @override
  Widget build(BuildContext context) {
    final due = ref.watch(onboardingDueProvider).value ?? false;
    _update(visible: TickerMode.valuesOf(context).enabled, due: due);
    return const SizedBox.shrink();
  }
}
