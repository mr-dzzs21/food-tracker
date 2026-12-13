import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/clock.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/bottom_cta_bar.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/icon_square.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/status_view.dart';
import '../../../data/database.dart';
import '../../../l10n/app_localizations.dart';
import '../../diary/day_label.dart';
import '../../diary/diary_repository.dart';
import '../../pro/paywall_page.dart';
import '../meal_photo.dart';
import '../meal_recognition.dart';
import 'photo_scan.dart';
import 'photo_widgets.dart';

/// The steps both AI photo pages share (KI-Foto and "Foto vom Etikett"):
/// choose a photo, wait for the AI, or a friendly error.

/// "Für: Frühstück · Heute" for the meal the photo is for; `null` while the
/// meals load.
String? photoTargetText(
  WidgetRef ref,
  String day,
  int mealId,
  AppLocalizations l10n,
) {
  final slots = ref.watch(mealSlotsProvider).value ?? const <MealSlot>[];
  final slot = slots.where((s) => s.id == mealId).firstOrNull;
  if (slot == null) return null;
  final today = todayKey(ref.watch(clockProvider));
  return l10n.photoTarget(
    mealSlotName(slot, l10n),
    dayLabel(day, today: today, l10n: l10n),
  );
}

/// What the AI does with the photo, and the buttons "Foto aufnehmen" /
/// "Foto auswählen".
class PhotoChooseView extends StatelessWidget {
  const PhotoChooseView({
    super.key,
    required this.title,
    required this.icon,
    required this.heading,
    required this.text,
    required this.target,
    required this.isDemo,
    required this.demoNote,
    required this.busy,
    required this.onPick,
  });

  /// The page title.
  final String title;
  final IconData icon;
  final String heading;
  final String text;

  /// Which meal and day, or `null`.
  final String? target;

  /// The test AI: a badge and [demoNote] instead of the privacy note.
  final bool isDemo;
  final String demoNote;

  /// The picker is open: the buttons wait.
  final bool busy;
  final ValueChanged<MealPhotoSource> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final target = this.target;

    return Scaffold(
      appBar: PageHeader(title: title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.l,
          Spacing.s,
          Spacing.l,
          Spacing.xl,
        ),
        children: [
          if (isDemo) ...[
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: TestAiBadge(),
            ),
            const SizedBox(height: Spacing.m),
          ],
          AppCard(
            padding: const EdgeInsets.all(Spacing.xl),
            child: Column(
              children: [
                ExcludeSemantics(
                  child: IconSquare(
                    icon: icon,
                    background: colors.tonal,
                    foreground: colors.onTonal,
                    size: 64,
                    iconSize: 34,
                    radius: Radii.button,
                  ),
                ),
                const SizedBox(height: Spacing.m),
                Semantics(
                  header: true,
                  child: Text(
                    heading,
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: Spacing.s),
                Text(
                  text,
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                if (target != null) ...[
                  const SizedBox(height: Spacing.m),
                  Text(
                    target,
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Spacing.m),
          PhotoNote(
            icon: isDemo ? Icons.science_rounded : Icons.lock_rounded,
            text: isDemo ? demoNote : l10n.photoSentNote,
          ),
        ],
      ),
      bottomNavigationBar: BottomCtaBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CtaButton(
              label: l10n.photoTakePhoto,
              icon: Icons.photo_camera_rounded,
              onPressed: busy ? null : () => onPick(MealPhotoSource.camera),
            ),
            const SizedBox(height: Spacing.s),
            TonalButton(
              large: true,
              label: l10n.photoPickPhoto,
              icon: Icons.photo_library_rounded,
              onPressed: busy ? null : () => onPick(MealPhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
  }
}

/// The photo while the AI looks at it: viewfinder corners, a green line
/// sweeping over it and below it what the AI is doing – the [steps] one
/// after the other (each with a soft tick), or just [text].
class PhotoAnalysingView extends StatelessWidget {
  const PhotoAnalysingView({
    super.key,
    required this.title,
    required this.text,
    required this.photo,
    required this.isDemo,
    this.steps = const [],
  });

  /// The page title.
  final String title;

  /// What the AI is doing, read out by screen readers.
  final String text;

  /// Short steps shown in turn ("Erkenne Lebensmittel …"); empty: [text].
  final List<String> steps;
  final Uint8List photo;
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PageHeader(title: title),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.l,
          Spacing.s,
          Spacing.l,
          Spacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScanPhoto(photo: photo, scanning: true),
            const SizedBox(height: Spacing.xl),
            // Read out by screen readers as soon as it appears.
            Semantics(
              liveRegion: true,
              label: text,
              excludeSemantics: true,
              child: _ScanSteps(steps: steps.isEmpty ? [text] : steps),
            ),
            if (isDemo) ...[
              const SizedBox(height: Spacing.m),
              const Center(child: TestAiBadge()),
            ],
          ],
        ),
      ),
    );
  }
}

/// The [steps] in turn, each gliding up over the one before, with a small
/// pulsing dot. Stays on the first step without ambient motion.
class _ScanSteps extends StatefulWidget {
  const _ScanSteps({required this.steps});

  final List<String> steps;

  @override
  State<_ScanSteps> createState() => _ScanStepsState();
}

class _ScanStepsState extends State<_ScanSteps>
    with SingleTickerProviderStateMixin {
  static const _each = Duration(milliseconds: 1900);

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: _each * widget.steps.length,
  )..addListener(_next);

  int _index = 0;

  void _next() {
    final index =
        (_clock.value * widget.steps.length).floor() % widget.steps.length;
    if (index != _index) {
      setState(() => _index = index);
      Haptics.tap();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final run = widget.steps.length > 1 && AmbientMotion.of(context);
    if (run && !_clock.isAnimating) {
      unawaited(_clock.repeat());
    } else if (!run && _clock.isAnimating) {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _PulseDot(color: colors.brand),
        const SizedBox(width: Spacing.s),
        Flexible(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 360),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.6),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              widget.steps[_index],
              key: ValueKey(_index),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall,
            ),
          ),
        ),
      ],
    );
  }
}

/// A small dot that breathes while the AI works (still without ambient
/// motion).
class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AmbientMotion.of(context)) {
      if (!_pulse.isAnimating) unawaited(_pulse.repeat(reverse: true));
    } else {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _pulse,
    builder: (context, _) {
      final t = Curves.easeInOut.transform(_pulse.value);
      return Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.6),
              blurRadius: 4 + 8 * t,
              spreadRadius: 2 * t,
            ),
          ],
        ),
      );
    },
  );
}

/// Something went wrong: a friendly [message] and what the user can do next.
class PhotoFailureView extends StatelessWidget {
  const PhotoFailureView({
    super.key,
    required this.title,
    required this.failure,
    required this.message,
    required this.photo,
    required this.onRetry,
    required this.onOtherPhoto,
    required this.fallbackLabel,
    required this.onFallback,
  });

  /// The page title.
  final String title;

  /// Decides the icon and which buttons help.
  final MealPhotoFailure failure;
  final String message;
  final Uint8List? photo;

  /// Sends the same photo again; `null` when there is none.
  final VoidCallback? onRetry;
  final VoidCallback onOtherPhoto;

  /// The way without the AI (search, or enter the values by hand).
  final String fallbackLabel;
  final VoidCallback onFallback;

  static IconData _iconFor(MealPhotoFailure failure) => switch (failure) {
    MealAiOffline() => Icons.wifi_off_rounded,
    MealAiTimeout() => Icons.hourglass_empty_rounded,
    DailyPhotoLimitReached() ||
    MonthlyBudgetExhausted() => Icons.event_busy_rounded,
    MealAiProRequired() => Icons.workspace_premium_rounded,
    NoFoodOnPhoto() || UnreadablePhoto() => Icons.image_not_supported_rounded,
    PhotoAccessDenied() || NoCameraAvailable() => Icons.no_photography_rounded,
    MealAiNotConfigured() || MealAiServerError() => Icons.cloud_off_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final photo = this.photo;
    final onRetry = this.onRetry;
    final retry = failure.canRetry && onRetry != null;
    return Scaffold(
      appBar: PageHeader(title: title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.l,
          Spacing.l,
          Spacing.l,
          Spacing.xl,
        ),
        children: [
          if (photo != null)
            Center(child: MealPhotoThumbnail(photo: photo, size: 120)),
          Semantics(
            liveRegion: true,
            child: StatusView(icon: _iconFor(failure), title: message),
          ),
          if (failure is MealAiProRequired) ...[
            CtaButton(
              label: l10n.proGetPro,
              icon: Icons.workspace_premium_rounded,
              onPressed: () => openPaywall(context),
            ),
            const SizedBox(height: Spacing.s),
          ],
          if (retry) ...[
            CtaButton(
              label: l10n.actionRetry,
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
            const SizedBox(height: Spacing.s),
          ],
          if (failure.canTryOtherPhoto) ...[
            TonalButton(
              large: true,
              label: l10n.photoAnotherPhoto,
              icon: Icons.photo_camera_rounded,
              onPressed: onOtherPhoto,
            ),
            const SizedBox(height: Spacing.s),
          ],
          TextButton(onPressed: onFallback, child: Text(fallbackLabel)),
        ],
      ),
    );
  }
}
