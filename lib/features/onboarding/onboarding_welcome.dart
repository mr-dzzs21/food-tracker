part of 'onboarding_page.dart';

/// The salad bowl of the first screen (assets/images/README.md).
const welcomePhotoAsset = 'assets/images/welcome_bowl.jpg';

/// The photo as the AI photo sees it, the greeting and what the app does.
class _Welcome extends ConsumerWidget {
  const _Welcome({required this.l10n});

  final AppLocalizations l10n;

  /// The greeting comes just after the screen.
  static const _textDelay = Duration(milliseconds: 200);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final photo = ref.watch(mealRecognizerProvider).isAvailable;
    final palettes = colors.mealPalettes;
    final points = [
      if (photo)
        (
          Icons.photo_camera_rounded,
          l10n.onboardingWelcomePhotoTitle,
          l10n.onboardingWelcomePhotoText,
          palettes[0],
        ),
      (
        Icons.qr_code_scanner_rounded,
        l10n.onboardingWelcomeScanTitle,
        l10n.onboardingWelcomeScanText,
        palettes[1],
      ),
      (
        Icons.flag_rounded,
        l10n.onboardingWelcomeGoalTitle,
        l10n.onboardingWelcomeGoalText,
        palettes[2],
      ),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Spacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (photo)
            const _ScanPhoto()
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(Radii.summary),
              child: Image.asset(
                welcomePhotoAsset,
                height: (MediaQuery.sizeOf(context).height * .27).clamp(
                  128.0,
                  230.0,
                ),
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
          const SizedBox(height: Spacing.xl),
          Appear(
            index: 0,
            delay: _textDelay,
            child: Semantics(
              header: true,
              child: Text(
                l10n.onboardingWelcomeTitle,
                style: theme.textTheme.headlineMedium!.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: Spacing.s),
          Appear(
            index: 1,
            delay: _textDelay,
            child: Text(
              l10n.onboardingWelcomeText,
              style: theme.textTheme.bodyLarge!.copyWith(
                color: colors.inkMuted,
              ),
            ),
          ),
          const SizedBox(height: Spacing.s),
          // The points come while the labels pop up on the photo.
          for (final (index, (icon, title, text, palette)) in points.indexed)
            Appear(
              index: index,
              delay: photo ? const Duration(milliseconds: 900) : _textDelay,
              from: const Offset(0.15, 0),
              child: Padding(
                padding: const EdgeInsets.only(top: Spacing.m),
                child: Row(
                  children: [
                    IconSquare(
                      icon: icon,
                      background: palette.background,
                      foreground: palette.icon,
                      gradient: context.appSurfaces.mealIcon(palette),
                      size: 44,
                      iconSize: 22,
                    ),
                    const SizedBox(width: Spacing.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.textTheme.titleSmall),
                          Text(
                            text,
                            style: theme.textTheme.bodySmall!.copyWith(
                              color: colors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The salad bowl: a line runs over it once, then the foods get their
/// labels like after an AI photo (BLS values for typical amounts: ½ avocado
/// 80 g, chickpeas 80 g, sweet potato 120 g, cherry tomatoes 100 g).
class _ScanPhoto extends StatefulWidget {
  const _ScanPhoto();

  @override
  State<_ScanPhoto> createState() => _ScanPhotoState();
}

class _ScanPhotoState extends State<_ScanPhoto>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  )..addListener(_tickLabels);

  /// When label [index] starts to pop up (share of the animation).
  static double _labelAt(int index) => 0.3 + index * 0.1;

  /// Labels popped up so far: each one a soft tick.
  int _labels = 0;

  void _tickLabels() {
    if (_labels < 4 && _scan.value >= _labelAt(_labels)) {
      _labels++;
      if (_scan.isAnimating) Haptics.tap();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scan.isAnimating || _scan.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scan.value = 1;
    } else {
      unawaited(_scan.forward());
    }
  }

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    // Name, kcal, where on the square photo (0…1), label right of the dot.
    final foods = [
      (l10n.onboardingFoodTomatoes, 22, const Offset(0.49, 0.24), true),
      (l10n.onboardingFoodChickpeas, 109, const Offset(0.57, 0.50), false),
      (l10n.onboardingFoodSweetPotato, 143, const Offset(0.87, 0.63), false),
      (l10n.onboardingFoodAvocado, 106, const Offset(0.41, 0.79), true),
    ];
    return AspectRatio(
      aspectRatio: 1.2,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.summary),
        child: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            // The square photo covers the wider box: cut at top and bottom.
            final cut = (size.width - size.height) / 2;
            Offset onPhoto(Offset at) =>
                Offset(at.dx * size.width, at.dy * size.width - cut);
            return AnimatedBuilder(
              animation: _scan,
              builder: (context, _) {
                final t = _scan.value;
                final line = Curves.easeInOut.transform(
                  (t / 0.55).clamp(0.0, 1.0),
                );
                const band = 90.0;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      welcomePhotoAsset,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                    if (t < 0.58)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: line * (size.height + band) - band,
                        height: band,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                colors.brand.withValues(alpha: 0),
                                colors.brand.withValues(alpha: 0.45),
                              ],
                            ),
                            border: Border(
                              bottom: BorderSide(
                                color: colors.brand,
                                width: 2.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    for (final (index, (name, kcal, at, right))
                        in foods.indexed)
                      FoodLabel(
                        name: name,
                        kcal:
                            '${formatKcal(kcal.toDouble(), l10n.localeName)} kcal',
                        at: onPhoto(at),
                        width: size.width,
                        right: right,
                        shown: Curves.easeOutBack.transform(
                          ((t - _labelAt(index)) / 0.25).clamp(0.0, 1.0),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
