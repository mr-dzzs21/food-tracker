import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/page_header.dart';
import '../../core/widgets/status_view.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import 'label_reader.dart';
import 'meal_photo.dart';
import 'meal_recognition.dart';
import 'photo_consent_page.dart';
import 'widgets/photo_steps.dart';

/// "Foto vom Etikett": photograph the nutrition table of a package, let the
/// AI read it, then check the values in the own-food form.
///
/// The steps: the KI-Foto consent (the same permission) → "Foto aufnehmen"
/// / "Foto auswählen" → the AI reads (spinner) or a friendly error → the
/// form "Manuell eingeben", filled in, replaces this page. Saving there
/// opens the product page for this meal, like a typed-in food.
class LabelPhotoPage extends ConsumerStatefulWidget {
  const LabelPhotoPage({super.key, required this.day, required this.mealId});

  /// Day key yyyy-MM-dd.
  final String day;

  /// Id of the MealSlot.
  final int mealId;

  @override
  ConsumerState<LabelPhotoPage> createState() => _LabelPhotoPageState();
}

enum _Step { choose, reading, failed }

class _LabelPhotoPageState extends ConsumerState<LabelPhotoPage> {
  _Step _step = _Step.choose;
  bool _picking = false;
  Uint8List? _photo;
  MealPhotoFailure? _failure;

  /// Counts the readings, so a late answer for an old photo is ignored.
  int _run = 0;

  Future<void> _pick(MealPhotoSource source) async {
    if (_picking) return;
    setState(() => _picking = true);
    final Uint8List? photo;
    try {
      photo = await ref.read(mealPhotoPickerProvider).pick(source);
    } on Object catch (error, stack) {
      if (error is! MealPhotoFailure) {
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
    if (photo != null) await _read(photo);
  }

  Future<void> _read(Uint8List photo) async {
    // Never send anything without permission (the last check before the
    // photo leaves).
    if (ref.read(mealAiConsentProvider).value != true) return;
    final run = ++_run;
    final reader = ref.read(labelReaderProvider);
    final language = AppLocalizations.of(context).localeName;
    final router = GoRouter.of(context);
    setState(() {
      _photo = photo;
      _failure = null;
      _step = _Step.reading;
    });
    try {
      final reading = await reader.read(photo, languageCode: language);
      if (!mounted || run != _run) return;
      // The filled-in form replaces this page; "Hinzufügen" on the product
      // page after saving closes the add-food page, too.
      unawaited(
        router.pushReplacement<void>(
          Routes.newFood(day: widget.day, mealId: widget.mealId),
          extra: reading,
        ),
      );
    } on MealPhotoFailure catch (failure) {
      if (mounted && run == _run) setState(() => _fail(failure));
    } on Object catch (error, stack) {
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

  /// The empty form instead: the user types the values from the package.
  void _enterManually() => unawaited(
    GoRouter.of(context).pushReplacement<void>(
      Routes.newFood(day: widget.day, mealId: widget.mealId),
    ),
  );

  void _close() => unawaited(Navigator.of(context).maybePop());

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reader = ref.watch(labelReaderProvider);
    if (!reader.isAvailable) {
      return Scaffold(
        appBar: PageHeader(title: l10n.labelTitle),
        body: StatusView(
          icon: Icons.document_scanner_rounded,
          title: l10n.labelUnavailableTitle,
          actionLabel: l10n.labelEnterManually,
          onAction: _enterManually,
        ),
      );
    }

    final consent = ref.watch(mealAiConsentProvider);
    if (consent.value != true) {
      if (!consent.hasValue && consent.isLoading) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return PhotoConsentView(
        onAllow: () =>
            unawaited(ref.read(mealAiConsentProvider.notifier).allow()),
        onNotNow: _close,
      );
    }

    final photo = _photo;
    final failure = _failure ?? const MealAiServerError();
    return switch ((_step, photo)) {
      (_Step.reading, final photo?) => PhotoAnalysingView(
        title: l10n.labelTitle,
        text: l10n.labelReading,
        photo: photo,
        isDemo: reader.isDemo,
      ),
      (_Step.failed, _) => PhotoFailureView(
        title: l10n.labelTitle,
        failure: failure,
        message: failure is NoFoodOnPhoto
            ? l10n.labelFailureNoTable
            : mealPhotoFailureMessage(failure, l10n),
        photo: photo,
        onRetry: photo == null ? null : () => unawaited(_read(photo)),
        onOtherPhoto: () => setState(() => _step = _Step.choose),
        fallbackLabel: l10n.labelEnterManually,
        onFallback: _enterManually,
      ),
      _ => PhotoChooseView(
        title: l10n.labelTitle,
        icon: Icons.document_scanner_rounded,
        heading: l10n.labelChooseTitle,
        text: l10n.labelChooseText,
        target: photoTargetText(ref, widget.day, widget.mealId, l10n),
        isDemo: reader.isDemo,
        demoNote: l10n.labelDemoNote,
        busy: _picking,
        onPick: (source) => unawaited(_pick(source)),
      ),
    };
  }
}
