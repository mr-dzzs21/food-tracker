import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/page_header.dart';
import '../../core/widgets/status_view.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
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
import 'widgets/photo_steps.dart';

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

    final l10n = AppLocalizations.of(context);
    final photo = _photo;
    return switch ((_step, photo)) {
      (_Step.analysing, final photo?) => PhotoAnalysingView(
        title: l10n.photoTitle,
        text: l10n.photoAnalysing,
        steps: [
          l10n.photoScanFoods,
          l10n.photoScanAmounts,
          l10n.photoScanNutrients,
        ],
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
      (_Step.failed, _) => PhotoFailureView(
        title: l10n.photoTitle,
        failure: _failure ?? const MealAiServerError(),
        message: mealPhotoFailureMessage(
          _failure ?? const MealAiServerError(),
          l10n,
        ),
        photo: photo,
        onRetry: photo == null ? null : () => unawaited(_analyse(photo)),
        onOtherPhoto: () => setState(() => _step = _Step.choose),
        fallbackLabel: l10n.photoSearchInstead,
        onFallback: _close,
      ),
      _ => PhotoChooseView(
        title: l10n.photoTitle,
        icon: Icons.photo_camera_rounded,
        heading: l10n.photoChooseTitle,
        text: l10n.photoChooseText,
        target: _target(l10n),
        isDemo: recognizer.isDemo,
        demoNote: l10n.photoDemoNote,
        busy: _picking,
        onPick: (source) => unawaited(_pick(source)),
      ),
    };
  }

  /// "Für Frühstück · Heute", or `null` while the meals load.
  String? _target(AppLocalizations l10n) =>
      photoTargetText(ref, widget.day, widget.mealId, l10n);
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
