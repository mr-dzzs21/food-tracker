import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/links.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bottom_cta_bar.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/notice_page.dart';
import '../../l10n/app_localizations.dart';
import 'pro_status.dart';
import 'pro_store.dart';

/// Apple's standard licence agreement (EULA): the app has no own terms.
final appleEulaUri = Uri.parse(
  'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/',
);

/// Where an iPhone user manages (and cancels) subscriptions.
final manageSubscriptionsUri = Uri.parse(
  'https://apps.apple.com/account/subscriptions',
);

/// Opens the Mealtrack AI Pro page over everything (tabs included).
Future<void> openPaywall(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const PaywallPage(),
      ),
    );

/// What the page tells after a purchase or restore that did not unlock Pro.
enum _Note {
  pending,
  failed,
  offline,
  offlineAfterPurchase,
  tooManyDevices,
  nothingToRestore,
  inactive,
}

/// Mealtrack AI Pro: what it gives, the two plans with Apple's prices, and
/// everything Apple's guideline 3.1.2 asks for (price and period, the trial
/// and the price after it, automatic renewal and how to cancel, restore,
/// terms and privacy policy). With Pro it shows until when and „Abo
/// verwalten“.
class PaywallPage extends ConsumerStatefulWidget {
  const PaywallPage({super.key});

  @override
  ConsumerState<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends ConsumerState<PaywallPage> {
  late final Future<List<ProOffer>> _offers;
  late final StreamSubscription<ProPurchaseEvent> _events;
  var _plan = ProPlan.yearly;

  /// A purchase or restore runs: the buttons wait.
  var _busy = false;

  /// Apple confirmed a purchase; now the server has to unlock Pro.
  var _purchased = false;
  var _closed = false;
  Timer? _activationDeadline;

  void _awaitActivation() {
    _activationDeadline?.cancel();
    _activationDeadline = Timer(const Duration(seconds: 30), () {
      if (!mounted || _closed || !_busy) return;
      setState(() {
        _busy = false;
        _note = _Note.offlineAfterPurchase;
      });
    });
  }

  _Note? _note;

  @override
  void initState() {
    super.initState();
    final store = ref.read(proStoreProvider);
    _offers = store.offers().catchError((Object _) => const <ProOffer>[]);
    _events = store.events.listen(_onEvent);
  }

  @override
  void dispose() {
    _activationDeadline?.cancel();
    unawaited(_events.cancel());
    super.dispose();
  }

  void _onEvent(ProPurchaseEvent event) {
    if (!mounted) return;
    setState(() {
      switch (event) {
        case ProPurchased() || ProRestored():
          _purchased = true;
          _awaitActivation();
          _busy = true;
          _note = null;
        case ProPending():
          _busy = false;
          _note = _Note.pending;
        case ProCancelled():
          // Closing Apple's sheet is no error.
          _busy = false;
          _note = null;
        case ProPurchaseError():
          _busy = false;
          _note = _Note.failed;
      }
    });
  }

  Future<void> _buy() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    await ref.read(proStoreProvider).buy(_plan);
  }

  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    if (_purchased) _awaitActivation();
    final notifier = ref.read(proStatusProvider.notifier);
    try {
      await ref.read(proStoreProvider).restore();
    } on Exception {
      // The current entitlements below still count.
    }
    await notifier.sync();
    if (!mounted || _closed) return;
    final status = ref.read(proStatusProvider).value;
    if (status != null && status.pro) {
      _thank();
      return;
    }
    setState(() {
      _busy = false;
      _note = switch (status?.failure) {
        TooManyDevices() => _Note.tooManyDevices,
        ProSyncOffline() => _Note.offline,
        null => _Note.nothingToRestore,
      };
    });
  }

  void _thank() {
    if (_closed) return;
    _closed = true;
    _activationDeadline?.cancel();
    final messenger = ScaffoldMessenger.of(context);
    final thanks = AppLocalizations.of(context).proThanks;
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(content: Text(thanks)));
  }

  @override
  Widget build(BuildContext context) {
    // After a purchase: the server's answer decides.
    ref.listen(proStatusProvider, (_, next) {
      final status = next.value;
      if (!_purchased || status == null) return;
      if (status.pro) {
        _thank();
      } else if (!next.isLoading) {
        _activationDeadline?.cancel();
        setState(() {
          _busy = false;
          _note = status.failure == null
              ? _Note.inactive
              : status.failure is TooManyDevices
              ? _Note.tooManyDevices
              : _Note.offlineAfterPurchase;
        });
      }
    });
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(proStatusProvider).value;
    final pro = status != null && status.pro && !_purchased;

    return FutureBuilder<List<ProOffer>>(
      future: _offers,
      builder: (context, snapshot) {
        final offers = snapshot.data;
        final offer = offers?.where((o) => o.plan == _plan).firstOrNull;
        final showBuy = !pro && offer != null;
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            actions: [
              IconButton(
                tooltip: l10n.actionClose,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              0,
              Spacing.l,
              Spacing.xl,
            ),
            children: [
              const _Header(),
              const SizedBox(height: Spacing.xl),
              const _Benefits(),
              const SizedBox(height: Spacing.xl),
              if (pro)
                _ActiveCard(expiresAt: status.expiresAt)
              else if (offers == null)
                const Padding(
                  padding: EdgeInsets.all(Spacing.xl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (offers.isEmpty)
                _NoteText(l10n.proStoreUnavailable)
              else
                for (final offer in offers) ...[
                  _PlanTile(
                    offer: offer,
                    selected: offer.plan == _plan,
                    onTap: _busy
                        ? null
                        : () => setState(() {
                            _plan = offer.plan;
                            _note = null;
                          }),
                  ),
                  const SizedBox(height: Spacing.s),
                ],
              if (_note case final note?) ...[
                const SizedBox(height: Spacing.s),
                _NoteText(_noteText(note, l10n)),
              ],
              const SizedBox(height: Spacing.l),
              _SmallPrint(
                l10n.proFairUse(
                  proDailyPhotos,
                  proDailyEstimates,
                  proDailyRecipes,
                  proDeviceLimit,
                ),
              ),
              if (!pro) ...[
                const SizedBox(height: Spacing.s),
                _SmallPrint(l10n.proRenewal),
              ],
              const SizedBox(height: Spacing.m),
              _Links(
                busy: _busy,
                showRestore: !pro,
                onRestore: _restore,
                onRedeemCode: !pro && ref.watch(proStoreProvider).canRedeemCodes
                    ? () => ref.read(proStoreProvider).redeemCode()
                    : null,
              ),
            ],
          ),
          bottomNavigationBar: showBuy
              ? BottomCtaBar(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CtaButton(
                        label: _busy && _purchased
                            ? l10n.proActivating
                            : _purchased
                            ? l10n.proCheckAgain
                            : offer.freeTrial
                            ? l10n.proStartTrial
                            : l10n.proBuy,
                        icon: Icons.workspace_premium_rounded,
                        onPressed: _busy
                            ? null
                            : _purchased
                            ? _restore
                            : _buy,
                      ),
                      if (offer.freeTrial) ...[
                        const SizedBox(height: Spacing.s),
                        Text(
                          l10n.proTrialTerms(offer.price),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ],
                  ),
                )
              : null,
        );
      },
    );
  }

  String _noteText(_Note note, AppLocalizations l10n) => switch (note) {
    _Note.inactive => l10n.proInactive,
    _Note.pending => l10n.proPending,
    _Note.failed => l10n.proPurchaseFailed,
    _Note.offline => l10n.proOffline,
    _Note.offlineAfterPurchase => l10n.proOfflineAfterPurchase,
    _Note.tooManyDevices => l10n.proTooManyDevices(proDeviceLimit),
    _Note.nothingToRestore => l10n.proNothingToRestore,
  };
}

/// The app icon, name and promise.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Column(
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.asset(
              dark
                  ? 'assets/images/app_icon_dark.png'
                  : 'assets/images/app_icon_light.png',
              width: 96,
              height: 96,
            ),
          ),
        ),
        const SizedBox(height: Spacing.l),
        Semantics(
          header: true,
          child: Text(
            l10n.proTitle,
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Text(
          l10n.proTagline,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: context.appColors.inkMuted,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// The four AI features, each with a green check.
class _Benefits extends StatelessWidget {
  const _Benefits();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final benefits = [
      (Icons.photo_camera_rounded, l10n.proBenefitPhoto),
      (Icons.receipt_long_rounded, l10n.proBenefitLabel),
      (Icons.auto_awesome_rounded, l10n.proBenefitEstimate),
      (Icons.restaurant_menu_rounded, l10n.proBenefitRecipes),
    ];
    return AppCard(
      child: Column(
        children: [
          for (final (index, (icon, text)) in benefits.indexed) ...[
            if (index > 0) const SizedBox(height: Spacing.m),
            Row(
              children: [
                ExcludeSemantics(
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: colors.tonal,
                    child: Icon(icon, size: 18, color: colors.onTonal),
                  ),
                ),
                const SizedBox(width: Spacing.m),
                Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
                const SizedBox(width: Spacing.s),
                ExcludeSemantics(
                  child: Icon(Icons.check_rounded, color: colors.brand),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One plan: name, Apple's price per period, the trial badge. Selected:
/// brand border and a filled check, like [SelectableCard].
class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.offer,
    required this.selected,
    required this.onTap,
  });

  final ProOffer offer;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final yearly = offer.plan == ProPlan.yearly;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.button),
          side: BorderSide(
            color: selected ? colors.brand : colors.brand.withValues(alpha: 0),
            width: 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.l,
              vertical: Spacing.m,
            ),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? colors.brand : colors.inkMuted,
                ),
                const SizedBox(width: Spacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        yearly ? l10n.proPlanYearly : l10n.proPlanMonthly,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        yearly
                            ? l10n.proPerYear(offer.price)
                            : l10n.proPerMonth(offer.price),
                        style: theme.textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
                if (offer.freeTrial) ...[
                  const SizedBox(width: Spacing.s),
                  Flexible(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.cta,
                        borderRadius: BorderRadius.circular(Radii.s),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.s,
                          vertical: Spacing.xs,
                        ),
                        child: Text(
                          l10n.proTrialBadge,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onCta,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// With Pro: until when, and Apple's subscription page.
class _ActiveCard extends StatelessWidget {
  const _ActiveCard({required this.expiresAt});

  final DateTime? expiresAt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final expiresAt = this.expiresAt;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.proActiveTitle, style: theme.textTheme.titleLarge),
          if (expiresAt != null) ...[
            const SizedBox(height: Spacing.xs),
            Text(
              l10n.proActiveUntil(formatProDate(expiresAt, l10n.localeName)),
              style: theme.textTheme.bodyLarge,
            ),
          ],
          const SizedBox(height: Spacing.l),
          TonalButton(
            large: true,
            label: l10n.proManage,
            onPressed: () => openLink(context, manageSubscriptionsUri),
          ),
        ],
      ),
    );
  }
}

/// A note after a purchase or restore, read out when it appears.
class _NoteText extends StatelessWidget {
  const _NoteText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyLarge,
    ),
  );
}

class _SmallPrint extends StatelessWidget {
  const _SmallPrint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: context.appColors.inkMuted),
  );
}

/// „Kauf wiederherstellen“, the terms (Apple's EULA) and the privacy policy.
class _Links extends StatelessWidget {
  const _Links({
    required this.busy,
    required this.showRestore,
    required this.onRestore,
    required this.onRedeemCode,
  });

  final bool busy;
  final bool showRestore;
  final VoidCallback onRestore;

  /// „Code einlösen“ (Apple's offer codes); `null` hides it.
  final VoidCallback? onRedeemCode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        if (showRestore)
          TextButton(
            onPressed: busy ? null : onRestore,
            child: Text(l10n.proRestore),
          ),
        if (onRedeemCode case final redeem?)
          TextButton(
            onPressed: busy ? null : redeem,
            child: Text(l10n.proRedeemCode),
          ),
        TextButton(
          onPressed: () => openLink(context, appleEulaUri),
          child: Text(l10n.proTermsLink),
        ),
        TextButton(
          onPressed: () => showNotice(context),
          child: Text(l10n.proPrivacyLink),
        ),
      ],
    );
  }
}

/// A date like „13.12.2027“ (German) or „12/13/2027“, in local time.
String formatProDate(DateTime date, String localeName) =>
    DateFormat.yMd(localeName).format(date.toLocal());
