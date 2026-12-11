import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the cards of "Heute" already glided in since the app started.
class EntrancePlayed extends Notifier<bool> {
  @override
  bool build() => false;

  void markPlayed() => state = true;
}

final entrancePlayedProvider = NotifierProvider<EntrancePlayed, bool>(
  EntrancePlayed.new,
);

/// Lets [child] glide up and fade in when "Heute" appears for the first time
/// after the app started – the card with [index] a little after the one
/// before. Built again later (another day, back on the tab), it simply
/// shows [child]. Nothing moves when the system asks for reduced motion.
class Entrance extends ConsumerStatefulWidget {
  const Entrance({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  ConsumerState<Entrance> createState() => _EntranceState();
}

class _EntranceState extends ConsumerState<Entrance>
    with SingleTickerProviderStateMixin {
  static const _each = Duration(milliseconds: 520);
  static const _stagger = Duration(milliseconds: 70);

  AnimationController? _controller;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null || ref.read(entrancePlayedProvider)) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    // The delay is part of the animation (an Interval), not a timer.
    final delay = _stagger * widget.index.clamp(0, 8);
    final total = delay + _each;
    final start = delay.inMicroseconds / total.inMicroseconds;
    final controller = AnimationController(vsync: this, duration: total);
    final curved = CurvedAnimation(
      parent: controller,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
    );
    _fade = curved;
    _slide = Tween(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(curved);
    _controller = controller..forward();
    // Every card built in this first frame glides in; later ones do not.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(entrancePlayedProvider.notifier).markPlayed();
    });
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
