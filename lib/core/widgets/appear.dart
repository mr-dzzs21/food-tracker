import 'package:material_ui/material_ui.dart';

/// Lets [child] glide in and fade in once, when it is first built – the one
/// with [index] a little after the one before (after [delay]). For things
/// that appear together: the answers of a question, the lines of a list.
/// Nothing moves when the system asks for reduced motion.
class Appear extends StatefulWidget {
  const Appear({
    super.key,
    required this.index,
    required this.child,
    this.delay = Duration.zero,
    this.from = const Offset(0, 0.25),
  });

  final int index;
  final Widget child;
  final Duration delay;

  /// Where it comes from, in its own sizes (0.25 = a quarter of its height
  /// below).
  final Offset from;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  static const _each = Duration(milliseconds: 460);
  static const _stagger = Duration(milliseconds: 60);

  AnimationController? _controller;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null || MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    // The delay is part of the animation (an Interval), not a timer.
    final delay = widget.delay + _stagger * widget.index.clamp(0, 10);
    final total = delay + _each;
    final start = delay.inMicroseconds / total.inMicroseconds;
    final controller = AnimationController(vsync: this, duration: total);
    final curved = CurvedAnimation(
      parent: controller,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
    );
    _fade = curved;
    _slide = Tween(begin: widget.from, end: Offset.zero).animate(curved);
    _controller = controller..forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null) return widget.child;
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Makes [child] grow a little and spring back whenever [trigger] becomes
/// true – a chosen answer, a ticked check.
class Pop extends StatefulWidget {
  const Pop({
    super.key,
    required this.trigger,
    required this.child,
    this.amount = 0.04,
  });

  final bool trigger;
  final Widget child;
  final double amount;

  @override
  State<Pop> createState() => _PopState();
}

class _PopState extends State<Pop> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void didUpdateWidget(Pop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger &&
        !oldWidget.trigger &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => Transform.scale(
      scale: 1 + widget.amount * _bump(_controller.value),
      child: child,
    ),
    child: widget.child,
  );
}

/// Like [Pop], but pops each time [count] grows – a meal that got another
/// entry, a goal reached.
class Bump extends StatefulWidget {
  const Bump({
    super.key,
    required this.count,
    required this.child,
    this.amount = 0.03,
  });

  final int count;
  final Widget child;
  final double amount;

  @override
  State<Bump> createState() => _BumpState();
}

class _BumpState extends State<Bump> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void didUpdateWidget(Bump oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count > oldWidget.count &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => Transform.scale(
      scale: 1 + widget.amount * _bump(_controller.value),
      child: child,
    ),
    child: widget.child,
  );
}

/// Up and back down: 0 → 1 → 0 while [t] goes from 0 to 1.
double _bump(double t) => t < 0.35
    ? Curves.easeOut.transform(t / 0.35)
    : 1 - Curves.easeInOut.transform((t - 0.35) / 0.65);
