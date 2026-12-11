import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The app's [ScaffoldMessenger], for snack bars that do not come from a
/// widget (for example "Fasten beenden?" after food was logged anywhere).
final appMessengerKeyProvider = Provider<GlobalKey<ScaffoldMessengerState>>(
  (ref) => GlobalKey<ScaffoldMessengerState>(),
);
