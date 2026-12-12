import 'dart:async';

import 'package:flutter/services.dart';

/// The app's vibrations, in a few fixed strengths, so the same kind of
/// moment always feels the same:
///
/// * [tap]: choosing something – a tab, an answer, a switch, a wheel step.
/// * [light]: a small thing done – a weight entry pops up, a check ticks.
/// * [medium]: something saved – food logged, a weight, a glass of water.
/// * [success]: a goal reached – daily goal, a streak milestone, the
///   onboarding done.
///
/// Fire and forget: nothing waits for the phone.
abstract final class Haptics {
  static void tap() => unawaited(HapticFeedback.selectionClick());

  static void light() => unawaited(HapticFeedback.lightImpact());

  static void medium() => unawaited(HapticFeedback.mediumImpact());

  static void success() => unawaited(HapticFeedback.successNotification());
}
