import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bottom_cta_bar.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/icon_square.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/status_view.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../diary/day_label.dart';
import '../diary/diary_repository.dart';
import '../products/basic_foods.dart';
import '../products/basic_foods_repository.dart';
import '../products/simple_foods.dart';
import '../products/simple_foods_repository.dart';
import 'food_choice.dart';
import 'meal_photo.dart';
import 'meal_recognition.dart';
import 'meal_recognizer.dart';
import 'photo_consent_page.dart';
import 'widgets/photo_review.dart';
import 'widgets/photo_widgets.dart';

/// KI-Foto for one meal of one day: take or choose a photo, let the AI
/// suggest what is on it, check the suggestions, add them.
///
/// The steps, all on this page:
/// 1. Without permission the consent page ([PhotoConsentView]) – nothing is
///    sent before "Erlauben".
/// 2. "Foto aufnehmen" / "Foto auswählen".
/// 3. The photo is analysed (spinner), or a friendly error.
/// 4. The review ([PhotoReview]) – only its button adds anything.
///
/// A build without AI shows a short "not in this version" note instead (the
/// add-food page hides the button there, so this is only reached by a
/// direct link). Closes with `true` after adding.
class MealPhotoPage extends ConsumerStatefulWidget {
  const MealPhotoPage({super.key, required this.day, required this.mealId});

  /// Day key yyyy-MM-dd.
  final String day;

  /// Id of the MealSlot.
  final int mealId;

  @override
  ConsumerState<MealPhotoPage> createState() => _MealPhotoPageState();
}

enum _Step { choose, analysing, review, failed }

class _MealPhotoPageState extends ConsumerState<MealPhotoPage> {
  _Step _step = _Step.choose;

  /// True while the camera or photo picker is open.
  bool _picking = false;

  /// The prepared photo (small, no metadata).
  Uint8List? _photo;
  MealPhotoFailure? _failure;
  List<PhotoSuggestion> _suggestions = const [];
  int? _remainingToday;

  /// Counts the analyses, so a late answer for an old photo is ignored.
  int _run = 0;

  Future<void> _pick(MealPhotoSource source) async {
    if (_picking) return;
    setState(() => _picking = true);
    final Uint8List? photo;
    try {
      photo = await ref.read(mealPhotoPickerProvider).pick(source);
    } on Object catch (error, stack) {
      if (error is! MealPhotoFailure) {
        // A bug (or a file the phone could not read): report it, and do not
        // leave the buttons disabled.
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stack, library: 'photo'),
        );
      }
      if (mounted) {
        setState(() {
          _picking = false;
          _photo = null;
          _fail(error is MealPhotoFailure ? error : const UnreadablePhoto());
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _picking = false);
    if (photo != null) await _analyse(photo);
  }

  Future<void> _analyse(Uint8List photo) async {
    // Never send anything without permission (the page only offers the
    // buttons with it – this is the last check before the photo leaves).
    if (ref.read(mealAiConsentProvider).value != true) return;
    final run = ++_run;
    final recognizer = ref.read(mealRecognizerProvider);
    final language = AppLocalizations.of(context).localeName;
    // The food lists load while the AI works (the BLS takes a moment the
    // first time). Both are loaded once and kept; the search uses them, too.
    // Read here, before any await: the page may be closed by then.
    // ignore(): if the AI fails first, nobody awaits them – that is fine.
    final simpleFoods = ref.read(simpleFoodsProvider.future)..ignore();
    final basicFoods = ref.read(basicFoodsProvider.future)..ignore();
    setState(() {
      _photo = photo;
      _failure = null;
      _step = _Step.analysing;
    });
    try {
      final recognition = await recognizer.recognize(
        photo,
        languageCode: language,
      );
      if (recognition.items.isEmpty) throw const NoFoodOnPhoto();
      final suggestions = _match(
        recognition.items,
        language,
        await simpleFoods,
        await basicFoods,
      );
      if (!mounted || run != _run) return;
      setState(() {
        _suggestions = suggestions;
        _remainingToday = recognition.remainingToday;
        _step = _Step.review;
      });
    } on MealPhotoFailure catch (failure) {
      if (mounted && run == _run) setState(() => _fail(failure));
    } on Object catch (error, stack) {
      // A bug, not a network problem: report it (tests fail, logs show it),
      // and do not leave the user with an endless spinner.
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack, library: 'photo'),
      );
      if (mounted && run == _run) {
        setState(() => _fail(const MealAiServerError()));
      }
    }
  }

  void _fail(MealPhotoFailure failure) {
    _failure = failure;
    _step = _Step.failed;
  }

  /// Matches every suggestion to a food of the app's lists (simple foods
  /// first, then the BLS for single foods), so the values come from checked
  /// data where possible – otherwise the AI's estimate.
  static List<PhotoSuggestion> _match(
    List<RecognizedFood> items,
    String language,
    SimpleFoodIndex simpleFoods,
    BasicFoodIndex basicFoods,
  ) => [
    for (final item in items)
      (
        food: item,
        match: matchRecognizedFood(
          item,
          languageCode: language,
          simpleFoods: simpleFoods,
          basicFoods: basicFoods,
        ),
      ),
  ];

  void _close() => unawaited(Navigator.of(context).maybePop());

  @override
  Widget build(BuildContext context) {
    final recognizer = ref.watch(mealRecognizerProvider);
    if (!recognizer.isAvailable) return _UnavailableView(onClose: _close);

    final consent = ref.watch(mealAiConsentProvider);
    if (consent.value != true) {
      if (!consent.hasValue && consent.isLoading) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return PhotoConsentView(
        onAllow: () =>
            unawaited(ref.read(mealAiConsentProvider.notifier).allow()),
        // Nothing was sent: back to the add-food page.
        onNotNow: _close,
      );
    }

    final photo = _photo;
    return switch ((_step, photo)) {
      (_Step.analysing, final photo?) => _AnalysingView(
        photo: photo,
        isDemo: recognizer.isDemo,
      ),
      (_Step.review, final photo?) => PhotoReview(
        photo: photo,
        suggestions: _suggestions,
        day: widget.day,
        mealId: widget.mealId,
        remainingToday: _remainingToday,
        isDemo: recognizer.isDemo,
      ),
      (_Step.failed, _) => _FailureView(
        failure: _failure ?? const MealAiServerError(),
        photo: photo,
        onRetry: photo == null ? null : () => unawaited(_analyse(photo)),
        onOtherPhoto: () => setState(() => _step = _Step.choose),
        onSearch: _close,
      ),
      _ => _ChooseView(
        day: widget.day,
        mealId: widget.mealId,
        isDemo: recognizer.isDemo,
        busy: _picking,
        onPick: (source) => unawaited(_pick(source)),
      ),
    };
  }
}

/// Step 2: what KI-Foto does, and the two buttons.
class _ChooseView extends ConsumerWidget {
  const _ChooseView({
    required this.day,
    required this.mealId,
    required this.isDemo,
    required this.busy,
    required this.onPick,
  });

  final String day;
  final int mealId;
  final bool isDemo;

  /// The picker is open: the buttons wait.
  final bool busy;
  final ValueChanged<MealPhotoSource> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final slots = ref.watch(mealSlotsProvider).value ?? const <MealSlot>[];
    final slot = slots.where((s) => s.id == mealId).firstOrNull;
    final today = todayKey(ref.watch(clockProvider));

    return Scaffold(
      appBar: PageHeader(title: l10n.photoTitle),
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
                    icon: Icons.photo_camera_rounded,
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
                    l10n.photoChooseTitle,
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: Spacing.s),
                Text(
                  l10n.photoChooseText,
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                if (slot != null) ...[
                  const SizedBox(height: Spacing.m),
                  Text(
                    l10n.photoTarget(
                      mealSlotName(slot, l10n),
                      dayLabel(day, today: today, l10n: l10n),
                    ),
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
            text: isDemo ? l10n.photoDemoNote : l10n.photoSentNote,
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

/// Step 3: the photo and a spinner while the AI looks at it.
class _AnalysingView extends StatelessWidget {
  const _AnalysingView({required this.photo, required this.isDemo});

  final Uint8List photo;
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: PageHeader(title: l10n.photoTitle),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Spacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MealPhotoThumbnail(photo: photo, size: 200),
              const SizedBox(height: Spacing.xl),
              const CircularProgressIndicator(),
              const SizedBox(height: Spacing.l),
              // Read out by screen readers as soon as it appears.
              Semantics(
                liveRegion: true,
                child: Text(
                  l10n.photoAnalysing,
                  style: Theme.of(context).textTheme.titleSmall,
                  textAlign: TextAlign.center,
                ),
              ),
              if (isDemo) ...[
                const SizedBox(height: Spacing.m),
                const TestAiBadge(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Something went wrong: a friendly message and what the user can do next.
class _FailureView extends StatelessWidget {
  const _FailureView({
    required this.failure,
    required this.photo,
    required this.onRetry,
    required this.onOtherPhoto,
    required this.onSearch,
  });

  final MealPhotoFailure failure;
  final Uint8List? photo;

  /// Sends the same photo again; `null` when there is none.
  final VoidCallback? onRetry;
  final VoidCallback onOtherPhoto;

  /// Back to the normal search (the add-food page).
  final VoidCallback onSearch;

  static IconData _iconFor(MealPhotoFailure failure) => switch (failure) {
    MealAiOffline() => Icons.wifi_off_rounded,
    MealAiTimeout() => Icons.hourglass_empty_rounded,
    DailyPhotoLimitReached() ||
    MonthlyBudgetExhausted() => Icons.event_busy_rounded,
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
      appBar: PageHeader(title: l10n.photoTitle),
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
            child: StatusView(
              icon: _iconFor(failure),
              title: mealPhotoFailureMessage(failure, l10n),
            ),
          ),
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
          TextButton(onPressed: onSearch, child: Text(l10n.photoSearchInstead)),
        ],
      ),
    );
  }
}

/// A build without AI (reached only by a direct link: the add-food page
/// hides the button there).
class _UnavailableView extends StatelessWidget {
  const _UnavailableView({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: PageHeader(title: l10n.photoTitle),
      body: StatusView(
        icon: Icons.photo_camera_rounded,
        title: l10n.photoUnavailableTitle,
        message: l10n.photoUnavailableText,
        actionLabel: l10n.photoSearchInstead,
        onAction: onClose,
      ),
    );
  }
}
