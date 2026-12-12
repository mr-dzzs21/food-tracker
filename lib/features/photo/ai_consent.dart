import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/settings_repository.dart';
import 'photo_consent_page.dart';

/// Makes sure the user allowed the AI features before anything goes to the
/// AI server (Apple App Review 5.1.2(i)). Already allowed: true at once.
/// Otherwise opens the consent page and returns whether they tapped
/// "Erlauben"; "Nicht jetzt" (or going back) returns false and nothing may
/// be sent.
Future<bool> ensureAiConsent(BuildContext context, WidgetRef ref) async {
  if (await ref.read(mealAiConsentProvider.future)) return true;
  if (!context.mounted) return false;
  final allowed = await Navigator.of(context, rootNavigator: true).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const PhotoConsentPage(),
    ),
  );
  return allowed ?? false;
}
