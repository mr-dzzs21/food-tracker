import 'package:flutter/widgets.dart';

/// Whether endless decorative motion runs below: twinkling stars, the gently
/// pulsing "+". The app runs with it; widget tests switch it off, because an
/// animation that never ends would keep `pumpAndSettle` waiting forever.
class AmbientMotion extends InheritedWidget {
  const AmbientMotion({super.key, required this.enabled, required super.child});

  final bool enabled;

  /// Whether decorative motion may run at [context]: on unless switched off
  /// above or the system asks for reduced motion.
  static bool of(BuildContext context) =>
      (context.dependOnInheritedWidgetOfExactType<AmbientMotion>()?.enabled ??
          true) &&
      !MediaQuery.disableAnimationsOf(context);

  @override
  bool updateShouldNotify(AmbientMotion oldWidget) =>
      enabled != oldWidget.enabled;
}
