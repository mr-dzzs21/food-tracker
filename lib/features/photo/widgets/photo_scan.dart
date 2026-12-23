import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/food_label.dart';

/// How tall the photo may be while scanning and on the review: the same,
/// so it stays in place when the result comes.
const scanPhotoMaxHeight = 360.0;

/// A label on the photo: [name] and [detail] ("106 kcal") at [position]
/// (0–1 from the left and from the top of the photo).
@immutable
class PhotoLabel {
  const PhotoLabel({
    required this.name,
    required this.detail,
    required this.position,
  });

  final String name;
  final String detail;
  final Offset position;
}

/// The meal photo in its own shape (cut at the edges only when it is taller
/// than [maxHeight]), with rounded corners.
///
/// While [scanning], viewfinder corners frame it and a green line sweeps up
/// and down over it. [labels] pop up on the foods one after the other, each
/// with a soft tick; after the last one [onLabelsShown] (for example a
/// success vibration). With reduced motion everything is there at once.
class ScanPhoto extends StatefulWidget {
  const ScanPhoto({
    super.key,
    required this.photo,
    this.scanning = false,
    this.labels = const [],
    this.maxHeight = scanPhotoMaxHeight,
    this.onLabelsShown,
  });

  final Uint8List photo;
  final bool scanning;
  final List<PhotoLabel> labels;
  final double maxHeight;
  final VoidCallback? onLabelsShown;

  @override
  State<ScanPhoto> createState() => _ScanPhotoState();
}

class _ScanPhotoState extends State<ScanPhoto> with TickerProviderStateMixin {
  /// The photo's pixel size, once read; until then a square.
  Size? _size;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(
    (info, _) {
      if (!mounted) return;
      setState(
        () => _size = Size(
          info.image.width.toDouble(),
          info.image.height.toDouble(),
        ),
      );
    },
    onError: (_, _) {}, // a broken photo stays a square
  );

  /// Up and down while scanning.
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  /// The labels popping up, one after the other.
  late final AnimationController _labels = AnimationController(vsync: this)
    ..addListener(_tick)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onLabelsShown?.call();
    });

  /// Labels popped up so far (each a soft tick).
  int _popped = 0;

  static const _pop = Duration(milliseconds: 420);
  static const _stagger = Duration(milliseconds: 180);

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateSweep();
    if (_labels.duration == null) _startLabels();
  }

  @override
  void didUpdateWidget(ScanPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo != widget.photo) _resolve();
    _updateSweep();
    if (oldWidget.labels.isEmpty && widget.labels.isNotEmpty) _startLabels();
  }

  void _resolve() {
    _stream?.removeListener(_listener);
    _stream = MemoryImage(widget.photo).resolve(ImageConfiguration.empty)
      ..addListener(_listener);
  }

  /// The sweep runs only while scanning and when motion is welcome (not in
  /// tests, not with reduced motion: it never ends by itself).
  void _updateSweep() {
    final run = widget.scanning && AmbientMotion.of(context);
    if (run && !_sweep.isAnimating) {
      _sweep.repeat(reverse: true);
    } else if (!run && _sweep.isAnimating) {
      _sweep.stop();
    }
  }

  void _startLabels() {
    final count = widget.labels.length;
    _labels.duration = _pop + _stagger * math.max(0, count - 1);
    if (count == 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _popped = count;
      _labels.value = 1;
      widget.onLabelsShown?.call();
    } else {
      _labels.forward(from: 0);
    }
  }

  /// How far label [index] has popped up: 0 → 1 (a little over on the way).
  double _shown(int index) {
    final total = _labels.duration;
    if (total == null || total == Duration.zero) return 1;
    final ms = _labels.value * total.inMilliseconds;
    final t = (ms - _stagger.inMilliseconds * index) / _pop.inMilliseconds;
    return Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
  }

  void _tick() {
    final total = _labels.duration;
    if (total == null) return;
    final ms = _labels.value * total.inMilliseconds;
    if (_popped < widget.labels.length &&
        ms >= _stagger.inMilliseconds * _popped) {
      _popped++;
      Haptics.tap();
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _sweep.dispose();
    _labels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final size = _size ?? const Size(1, 1);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final height = math.min(
          width * size.height / size.width,
          widget.maxHeight,
        );
        // Cover: the photo fills the box, cut where it is too tall.
        final scale = math.max(width / size.width, height / size.height);
        final shown = Size(size.width * scale, size.height * scale);
        final cut = Offset(
          (shown.width - width) / 2,
          (shown.height - height) / 2,
        );
        Offset onBox(Offset position) {
          final point = Offset(
            position.dx * shown.width - cut.dx,
            position.dy * shown.height - cut.dy,
          );
          // A label on a cut-off part sits at the edge instead.
          return Offset(
            point.dx.clamp(16, width - 16),
            point.dy.clamp(20, height - 20),
          );
        }

        // Fall back to numbered markers for dense photos. Each number is
        // repeated in a wrapping legend under the photo.
        final anchors = widget.labels.map((e) => onBox(e.position)).toList();
        final dense = anchors.indexed.any(
          (a) => anchors
              .take(a.$1)
              .any(
                (b) =>
                    (a.$2.dy - b.dy).abs() < 42 && (a.$2.dx - b.dx).abs() < 290,
              ),
        );
        final markers = <Offset>[];
        for (final anchor in anchors) {
          final p = Offset(
            anchor.dx.clamp(16, width - 16),
            anchor.dy.clamp(16, height - 16),
          );
          var best = p;
          if (dense && markers.any((b) => (b - p).distance < 32)) {
            var distance = double.infinity;
            for (double y = 16; y <= height - 16; y += 32) {
              for (double x = 16; x <= width - 16; x += 32) {
                final test = Offset(x, y);
                final d = (test - p).distance;
                if (d < distance &&
                    markers.every((b) => (b - test).distance >= 32)) {
                  best = test;
                  distance = d;
                }
              }
            }
          }
          markers.add(best);
        }
        final photo = SizedBox(
          width: width,
          height: height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Radii.summary),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(
                  widget.photo,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => ColoredBox(color: colors.track),
                ),
                if (widget.scanning) ...[
                  // A soft veil, so the line and the corners stand out.
                  const ColoredBox(color: Color(0x26000000)),
                  AnimatedBuilder(
                    animation: _sweep,
                    builder: (context, _) => _SweepLine(
                      at: Curves.easeInOut.transform(_sweep.value),
                      down: _sweep.status != AnimationStatus.reverse,
                      height: height,
                      color: colors.brand,
                    ),
                  ),
                  CustomPaint(painter: _Corners(color: colors.brand)),
                ],
                if (widget.labels.isNotEmpty)
                  AnimatedBuilder(
                    animation: _labels,
                    builder: (context, _) => Stack(
                      children: [
                        for (final (index, label) in widget.labels.indexed)
                          if (_shown(index) case final shown when shown > 0)
                            if (dense)
                              Positioned(
                                left: markers[index].dx - 15,
                                top: markers[index].dy - 15,
                                child: CircleAvatar(
                                  radius: 15,
                                  backgroundColor: const Color(0xE5102018),
                                  child: FittedBox(
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else
                              FoodLabel(
                                name: label.name,
                                kcal: label.detail,
                                at: onBox(label.position),
                                width: width,
                                // Left half: the label points right.
                                right: label.position.dx < 0.55,
                                shown: shown,
                              ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
        if (!dense) return photo;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            photo,
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final (i, label) in widget.labels.indexed)
                  Text(
                    '${i + 1} · ${label.name} ${label.detail}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The scan line at [at] (0 = top, 1 = bottom) with a glow trailing behind
/// it (above when going [down], else below).
class _SweepLine extends StatelessWidget {
  const _SweepLine({
    required this.at,
    required this.down,
    required this.height,
    required this.color,
  });

  final double at;
  final bool down;
  final double height;
  final Color color;

  static const _band = 110.0;

  @override
  Widget build(BuildContext context) {
    final y = at * height;
    final glow = [color.withValues(alpha: 0), color.withValues(alpha: 0.4)];
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: down ? y - _band : y,
          height: _band,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: down ? glow : glow.reversed.toList(),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: y - 1.5,
          height: 3,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.8), blurRadius: 12),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Four rounded viewfinder corners, a little inside the photo's edge.
class _Corners extends CustomPainter {
  const _Corners({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 18.0;
    const arm = 30.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final left = inset;
    final top = inset;
    final right = size.width - inset;
    final bottom = size.height - inset;
    for (final (x, y, dx, dy) in [
      (left, top, 1.0, 1.0),
      (right, top, -1.0, 1.0),
      (left, bottom, 1.0, -1.0),
      (right, bottom, -1.0, -1.0),
    ]) {
      canvas
        ..drawLine(Offset(x, y), Offset(x + arm * dx, y), paint)
        ..drawLine(Offset(x, y), Offset(x, y + arm * dy), paint);
    }
  }

  @override
  bool shouldRepaint(_Corners oldDelegate) => oldDelegate.color != color;
}
