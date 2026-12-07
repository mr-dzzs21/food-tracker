import 'package:material_ui/material_ui.dart';

/// Closes the keyboard: the focused text field loses the focus.
void closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

/// Closes the keyboard whenever a page, sheet or dialog opens on top.
///
/// Without it, Flutter gives the focus back to the text field that had it as
/// soon as the page on top closes again, and the keyboard pops up over the
/// page – for example back from a search hit (the owner's test on the
/// iPhone). Removing the focus while the new page opens makes the old page
/// forget its field.
///
/// A navigator observer belongs to exactly one navigator: give every
/// navigator its own instance (see router.dart).
class CloseKeyboardOnPush extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final focus = FocusManager.instance.primaryFocus;
    // A scope is the page itself (no text field has the focus then).
    if (focus == null || focus is FocusScopeNode) return;
    focus.unfocus();
  }
}
