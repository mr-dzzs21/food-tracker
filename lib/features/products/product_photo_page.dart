import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/icon_square.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/status_view.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../photo/meal_photo.dart';
import '../photo/meal_recognition.dart';
import '../photo/photo_consent_page.dart';
import '../photo/widgets/photo_steps.dart';
import '../photo/widgets/photo_widgets.dart';
import 'product_photo_upload.dart';
import 'product_repository.dart';

/// "Foto hinzufügen" for a product without photo: photograph the front of
/// the pack; the AI checks that it is exactly this product (brand and
/// variety) and only then the photo goes to Open Food Facts, where everyone
/// sees it (owner decision 2026-12-12: the right product must get the right
/// picture).
///
/// The steps: the KI-Foto consent (the photo goes to the AI) → once, "Dein
/// Foto wird öffentlich" → "Foto aufnehmen" / "Foto auswählen" → the check
/// (scan animation) → thanks, or why not and "Anderes Foto".
class ProductPhotoPage extends ConsumerStatefulWidget {
  const ProductPhotoPage({super.key, required this.foodId});

  final int foodId;

  @override
  ConsumerState<ProductPhotoPage> createState() => _ProductPhotoPageState();
}

enum _Step { choose, checking, done, failed }

class _ProductPhotoPageState extends ConsumerState<ProductPhotoPage> {
  _Step _step = _Step.choose;
  bool _picking = false;
  Uint8List? _photo;
  MealPhotoFailure? _failure;

  /// Why the photo was not taken (instead of a [MealPhotoFailure]).
  ProductPhotoOutcome? _rejection;

  /// "Danke" or, when someone was quicker, "Es gibt schon ein Foto".
  ProductPhotoOutcome? _result;

  /// Counts the checks, so a late answer for an old photo is ignored.
  int _run = 0;

  Future<void> _pick(MealPhotoSource source, Food food) async {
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
    if (photo != null) await _check(photo, food);
  }

  Future<void> _check(Uint8List photo, Food food) async {
    final barcode = food.barcode;
    // Never send anything without both permissions (the last check before
    // the photo leaves).
    if (barcode == null ||
        ref.read(mealAiConsentProvider).value != true ||
        ref.read(productPhotoTermsProvider).value != true) {
      return;
    }
    final run = ++_run;
    final uploader = ref.read(productPhotoUploaderProvider);
    final repository = ref.read(productRepositoryProvider);
    final language = AppLocalizations.of(context).localeName;
    setState(() {
      _photo = photo;
      _failure = null;
      _rejection = null;
      _step = _Step.checking;
    });
    try {
      final outcome = await uploader.upload(
        photo,
        barcode: barcode,
        languageCode: language,
      );
      if (!mounted || run != _run) return;
      switch (outcome) {
        case ProductPhotoAdded(:final imageUrl) ||
            ProductPhotoAlreadyThere(:final imageUrl):
          if (imageUrl != null) {
            await repository.setImageUrl(food.id, imageUrl);
          }
          if (outcome is ProductPhotoAdded) Haptics.success();
          if (mounted && run == _run) {
            setState(() {
              _result = outcome;
              _step = _Step.done;
            });
          }
        case ProductPhotoWrongProduct() ||
            ProductPhotoNoPackage() ||
            ProductPhotoFace() ||
            ProductPhotoUnknownProduct():
          setState(() {
            _rejection = outcome;
            _step = _Step.failed;
          });
      }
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
    _rejection = null;
    _step = _Step.failed;
  }

  void _close() => unawaited(Navigator.of(context).maybePop());

  String _rejectionMessage(
    ProductPhotoOutcome rejection,
    Food food,
    AppLocalizations l10n,
  ) {
    final product = [
      ?food.brand,
      food.name,
    ].where((part) => part.trim().isNotEmpty).join(' ');
    return switch (rejection) {
      ProductPhotoWrongProduct(:final seen) when seen.isNotEmpty =>
        l10n.productPhotoWrongProduct(seen, product),
      ProductPhotoWrongProduct() => l10n.productPhotoWrongProductUnknown(
        product,
      ),
      ProductPhotoFace() => l10n.productPhotoFace,
      ProductPhotoUnknownProduct() => l10n.productPhotoUnknown,
      _ => l10n.productPhotoNoPackage,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final uploader = ref.watch(productPhotoUploaderProvider);
    final food = ref.watch(foodProvider(widget.foodId)).value;
    if (!uploader.isAvailable || food == null || food.barcode == null) {
      return Scaffold(
        appBar: PageHeader(title: l10n.productPhotoAdd),
        body: food == null && uploader.isAvailable
            ? const Center(child: CircularProgressIndicator())
            : StatusView(
                icon: Icons.no_photography_rounded,
                title: l10n.productPhotoUnknown,
                actionLabel: l10n.productPhotoBack,
                onAction: _close,
              ),
      );
    }

    final consent = ref.watch(mealAiConsentProvider);
    final terms = ref.watch(productPhotoTermsProvider);
    if (consent.value != true || terms.value != true) {
      if ((!consent.hasValue && consent.isLoading) ||
          (!terms.hasValue && terms.isLoading)) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (consent.value != true) {
        return PhotoConsentView(
          onAllow: () =>
              unawaited(ref.read(mealAiConsentProvider.notifier).allow()),
          onNotNow: _close,
        );
      }
      return _TermsView(
        onAccept: () =>
            unawaited(ref.read(productPhotoTermsProvider.notifier).accept()),
        onCancel: _close,
      );
    }

    final photo = _photo;
    final rejection = _rejection;
    return switch ((_step, photo)) {
      (_Step.checking, final photo?) => PhotoAnalysingView(
        title: l10n.productPhotoAdd,
        text: l10n.productPhotoChecking,
        steps: [
          l10n.productPhotoStepRead,
          l10n.productPhotoStepCompare,
          l10n.productPhotoStepUpload,
        ],
        photo: photo,
        isDemo: uploader.isDemo,
      ),
      (_Step.done, _) => _DoneView(
        photo: photo,
        message: switch (_result) {
          ProductPhotoAlreadyThere() => l10n.productPhotoAlreadyThere,
          _ when uploader.isDemo => l10n.productPhotoDoneDemo,
          _ => l10n.productPhotoDoneTitle,
        },
        onDone: _close,
      ),
      (_Step.failed, _) => PhotoFailureView(
        title: l10n.productPhotoAdd,
        // A rejected photo: "Anderes Foto" helps, "Nochmal" does not.
        failure: rejection == null
            ? _failure ?? const MealAiServerError()
            : const NoFoodOnPhoto(),
        message: rejection == null
            ? mealPhotoFailureMessage(
                _failure ?? const MealAiServerError(),
                l10n,
              )
            : _rejectionMessage(rejection, food, l10n),
        photo: photo,
        onRetry: photo == null || rejection != null
            ? null
            : () => unawaited(_check(photo, food)),
        onOtherPhoto: () => setState(() => _step = _Step.choose),
        fallbackLabel: l10n.productPhotoBack,
        onFallback: _close,
      ),
      _ => PhotoChooseView(
        title: l10n.productPhotoAdd,
        icon: Icons.add_a_photo_rounded,
        heading: l10n.productPhotoChooseTitle,
        text: l10n.productPhotoChooseText,
        target: [
          ?food.brand,
          food.name,
        ].where((part) => part.trim().isNotEmpty).join(' · '),
        isDemo: uploader.isDemo,
        demoNote: l10n.productPhotoDemoNote,
        busy: _picking,
        onPick: (source) => unawaited(_pick(source, food)),
      ),
    };
  }
}

/// Once, before the first product photo: where it goes and what to
/// photograph.
class _TermsView extends StatelessWidget {
  const _TermsView({required this.onAccept, required this.onCancel});

  final VoidCallback onAccept;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final theme = Theme.of(context);
    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: Spacing.l),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconSquare(
            icon: icon,
            background: colors.tonal,
            foreground: colors.onTonal,
          ),
          const SizedBox(width: Spacing.m),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
    return Scaffold(
      appBar: PageHeader(title: l10n.productPhotoAdd),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.page,
          Spacing.l,
          Spacing.page,
          Spacing.xl,
        ),
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.productPhotoTermsTitle,
              style: theme.textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: Spacing.l),
          AppCard(
            child: Column(
              children: [
                point(Icons.public_rounded, l10n.productPhotoTermsPublic),
                point(Icons.inventory_2_rounded, l10n.productPhotoTermsPack),
                point(Icons.verified_rounded, l10n.productPhotoTermsCheck),
              ],
            ),
          ),
          const SizedBox(height: Spacing.xl),
          CtaButton(
            label: l10n.productPhotoTermsAccept,
            icon: Icons.check_rounded,
            onPressed: onAccept,
          ),
          const SizedBox(height: Spacing.s),
          TextButton(onPressed: onCancel, child: Text(l10n.productPhotoBack)),
        ],
      ),
    );
  }
}

/// The photo was taken: thanks (or "there is one by now") and "Fertig".
class _DoneView extends StatelessWidget {
  const _DoneView({
    required this.photo,
    required this.message,
    required this.onDone,
  });

  final Uint8List? photo;
  final String message;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final photo = this.photo;
    return Scaffold(
      appBar: PageHeader(title: l10n.productPhotoAdd),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.l,
          Spacing.l,
          Spacing.l,
          Spacing.xl,
        ),
        children: [
          if (photo != null)
            Center(child: MealPhotoThumbnail(photo: photo, size: 160)),
          Semantics(
            liveRegion: true,
            child: StatusView(icon: Icons.check_circle_rounded, title: message),
          ),
          CtaButton(
            label: l10n.productPhotoDone,
            icon: Icons.check_rounded,
            onPressed: onDone,
          ),
        ],
      ),
    );
  }
}
