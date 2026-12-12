import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../food_picture.dart';
import '../product_repository.dart';

/// The image to show for [picture] at about [width] logical pixels, or
/// `null` when there is none (a simple food without a picture yet).
ImageProvider? _imageOf(
  FoodPicture? picture,
  WidgetRef ref, {
  required String Function(OffPicture) url,
  int? cacheWidth,
  int? cacheHeight,
}) {
  final ImageProvider image;
  switch (picture) {
    case null:
      return null;
    case OffPicture():
      image = NetworkImage(url(picture));
    case SimplePicture(:final key, :final asset):
      final keys = ref.watch(simplePictureKeysProvider).value ?? const {};
      if (!keys.contains(key)) return null;
      image = AssetImage(asset);
  }
  return ResizeImage.resizeIfNeeded(cacheWidth, cacheHeight, image);
}

/// Whether rows show their small picture: not with very big text (200 %
/// and more), where the words need the room.
bool showFoodThumbs(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) < 17;

/// The small square picture at the start of a food row ([size] wide). While
/// it loads, without internet and for foods without a picture: a calm
/// square with a plate (or glass) icon, so the rows stay aligned.
class FoodThumb extends ConsumerWidget {
  const FoodThumb({
    super.key,
    required this.picture,
    this.isLiquid = false,
    this.size = 48,
  });

  final FoodPicture? picture;
  final bool isLiquid;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final image = _imageOf(
      picture,
      ref,
      url: (off) => off.thumbUrl,
      cacheWidth: pixels,
    );
    final radius = BorderRadius.circular(size * 0.28);
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(color: colors.tonal, borderRadius: radius),
      child: Icon(
        isLiquid ? Icons.local_drink_rounded : Icons.restaurant_rounded,
        color: colors.onTonal,
        size: size * 0.46,
      ),
    );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: image == null
            ? placeholder
            : ClipRRect(
                borderRadius: radius,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    placeholder,
                    Image(
                      image: image,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      frameBuilder: _fadeIn,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Fades a network image in once it has loaded (at once when it was in
/// the cache).
Widget _fadeIn(
  BuildContext context,
  Widget child,
  int? frame,
  bool wasSynchronouslyLoaded,
) {
  if (wasSynchronouslyLoaded) return child;
  return AnimatedOpacity(
    opacity: frame == null ? 0 : 1,
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOut,
    child: child,
  );
}

/// The big picture at the top of the product page: the whole pack (or
/// dish), with the same picture blurred behind it instead of empty bars.
/// A tap opens it full screen ([showFoodPicture]). Nothing for a simple
/// food without a picture yet.
class FoodPictureHeader extends ConsumerWidget {
  const FoodPictureHeader({super.key, required this.picture});

  final FoodPicture picture;

  static const double height = 240;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final picture = this.picture;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final pixels = (height * ratio).round();
    // Behind: a small version, blurred anyway.
    final backdrop = _imageOf(
      picture,
      ref,
      url: (off) => off.thumbUrl,
      cacheHeight: 120,
    );
    if (backdrop == null) return const SizedBox.shrink();
    // In front: 400 px at once, the full photo on top once it is there.
    final medium = _imageOf(
      picture,
      ref,
      url: (off) => off.mediumUrl,
      cacheHeight: pixels,
    )!;
    final full = picture is OffPicture
        ? ResizeImage(
            NetworkImage(picture.fullUrl),
            height: pixels,
            policy: ResizeImagePolicy.fit,
          )
        : null;
    final radius = BorderRadius.circular(24);

    // Its own node: one button, not merged into the name below.
    return Semantics(
      container: true,
      button: true,
      label: l10n.foodPictureOpen,
      child: Material(
        color: context.appColors.surfaceAlt,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showFoodPicture(context, picture),
          child: SizedBox(
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Image(
                    image: backdrop,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    frameBuilder: _fadeIn,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                ColoredBox(color: Colors.black.withValues(alpha: 0.18)),
                Padding(
                  padding: const EdgeInsets.all(Spacing.m),
                  child: Hero(
                    tag: picture,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _ContainImage(image: medium),
                        if (full != null) _ContainImage(image: full),
                      ],
                    ),
                  ),
                ),
                PositionedDirectional(
                  end: Spacing.m,
                  bottom: Spacing.m,
                  child: Container(
                    padding: const EdgeInsets.all(Spacing.s),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.zoom_out_map_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContainImage extends StatelessWidget {
  const _ContainImage({required this.image});

  final ImageProvider image;

  @override
  Widget build(BuildContext context) => Image(
    image: image,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
    gaplessPlayback: true,
    frameBuilder: _fadeIn,
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );
}

/// Opens [picture] full screen: black, the whole picture, two fingers (or a
/// double tap) to zoom, swipe down or "×" to close.
Future<void> showFoodPicture(BuildContext context, FoodPicture picture) {
  Haptics.tap();
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => FoodPictureViewer(picture: picture),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// The full-screen picture of [showFoodPicture].
class FoodPictureViewer extends ConsumerStatefulWidget {
  const FoodPictureViewer({super.key, required this.picture});

  final FoodPicture picture;

  @override
  ConsumerState<FoodPictureViewer> createState() => _FoodPictureViewerState();
}

class _FoodPictureViewerState extends ConsumerState<FoodPictureViewer>
    with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..addListener(_onSettle);
  Animation<Matrix4>? _zoomAnimation;
  double _dragOffset = 0;
  double _settleFrom = 0;
  Offset _doubleTapAt = Offset.zero;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _zoom.addListener(_onZoom);
  }

  @override
  void dispose() {
    _zoom.dispose();
    _settle.dispose();
    super.dispose();
  }

  void _onZoom() {
    final zoomed = _zoom.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
  }

  void _onSettle() {
    final zoomAnimation = _zoomAnimation;
    if (zoomAnimation != null) {
      _zoom.value = zoomAnimation.value;
    } else {
      setState(() => _dragOffset = _settleFrom * (1 - _settle.value));
    }
  }

  void _toggleZoom() {
    final Matrix4 target;
    if (_zoomed) {
      target = Matrix4.identity();
    } else {
      const scale = 2.5;
      final at = _doubleTapAt;
      target = Matrix4.identity()
        ..translateByDouble(-at.dx * (scale - 1), -at.dy * (scale - 1), 0, 1)
        ..scaleByDouble(scale, scale, 1, 1);
    }
    _zoomAnimation = Matrix4Tween(
      begin: _zoom.value,
      end: target,
    ).animate(CurvedAnimation(parent: _settle, curve: Curves.easeOutCubic));
    unawaited(_settle.forward(from: 0));
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_dragOffset.abs() > 120 || velocity.abs() > 900) {
      Navigator.of(context).pop();
      return;
    }
    _zoomAnimation = null;
    _settleFrom = _dragOffset;
    unawaited(_settle.forward(from: 0));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    final picture = widget.picture;
    final pixels = (media.size.width * media.devicePixelRatio * 2).round();
    final medium = _imageOf(
      picture,
      ref,
      url: (off) => off.mediumUrl,
      cacheWidth: pixels,
    );
    final full = picture is OffPicture
        ? ResizeImage(
            NetworkImage(picture.fullUrl),
            width: pixels,
            policy: ResizeImagePolicy.fit,
          )
        : null;
    final fade = (1 - _dragOffset.abs() / 400).clamp(0.0, 1.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black.withValues(alpha: fade),
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onDoubleTapDown: (details) =>
                    _doubleTapAt = details.localPosition,
                onDoubleTap: _toggleZoom,
                onVerticalDragUpdate: _zoomed
                    ? null
                    : (details) =>
                          setState(() => _dragOffset += details.delta.dy),
                onVerticalDragEnd: _zoomed ? null : _onDragEnd,
                child: Transform.translate(
                  offset: Offset(0, _dragOffset),
                  child: InteractiveViewer(
                    transformationController: _zoom,
                    maxScale: 5,
                    panEnabled: _zoomed,
                    child: Hero(
                      tag: picture,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (medium != null) _ContainImage(image: medium),
                          if (full != null) _ContainImage(image: full),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Opacity(
                opacity: fade,
                child: SafeArea(
                  bottom: false,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.all(Spacing.s),
                      child: IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: MaterialLocalizations.of(context)
                            .closeButtonTooltip,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                        ),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: Spacing.page,
              right: Spacing.page,
              bottom: 0,
              child: Opacity(
                opacity: fade,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: Spacing.m),
                    child: Text(
                      switch (picture) {
                        OffPicture() => l10n.productImageCaption,
                        SimplePicture() => l10n.foodPictureAiCaption,
                      },
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The picture of the food a diary entry came from ([foodId]), small.
class EntryThumb extends ConsumerWidget {
  const EntryThumb({
    super.key,
    required this.foodId,
    required this.isLiquid,
    this.size = 40,
  });

  final int? foodId;
  final bool isLiquid;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final foodId = this.foodId;
    final food = foodId == null ? null : ref.watch(foodProvider(foodId)).value;
    return FoodThumb(
      picture: food == null ? null : FoodPicture.ofFood(food),
      isLiquid: isLiquid,
      size: size,
    );
  }
}
