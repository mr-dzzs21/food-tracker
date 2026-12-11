import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Shrinks [child] a little while a finger is on it and lets it spring back
/// ([appSpringCurve]) – buttons that feel pressed. Still with reduced motion.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.pressedScale = 0.94});

  final Widget child;
  final double pressedScale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !still ? widget.pressedScale : 1,
        duration: _down
            ? const Duration(milliseconds: 90)
            : const Duration(milliseconds: 320),
        curve: _down ? Curves.easeOut : appSpringCurve,
        child: widget.child,
      ),
    );
  }
}
