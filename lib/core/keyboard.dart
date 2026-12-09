import 'package:flutter/gestures.dart';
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

/// Closes the keyboard when the user taps outside the text field, on every
/// page, sheet and dialog below it (put it around the app's navigator).
///
/// On iOS and Android Flutter keeps the field focused on a touch outside,
/// and the number pad of the iPhone has no key to close it – the owner
/// could not get rid of the keyboard while entering an amount. A tap closes
/// it now; a scroll (the finger moved further than [kTouchSlop]) keeps it
/// open, so one can scroll while typing. This is the pattern from Flutter's
/// own documentation of [EditableTextTapUpOutsideIntent].
class CloseKeyboardOnTapOutside extends StatefulWidget {
  const CloseKeyboardOnTapOutside({super.key, required this.child});

  final Widget child;

  @override
  State<CloseKeyboardOnTapOutside> createState() =>
      _CloseKeyboardOnTapOutsideState();
}

class _CloseKeyboardOnTapOutsideState extends State<CloseKeyboardOnTapOutside> {
  Offset? _downAt;

  void _down(EditableTextTapOutsideIntent intent) {
    _downAt = intent.pointerDownEvent.position;
    // A mouse or stylus closes it right away, as Flutter does by default.
    if (intent.pointerDownEvent.kind != PointerDeviceKind.touch) {
      intent.focusNode.unfocus();
    }
  }

  void _up(EditableTextTapUpOutsideIntent intent) {
    final downAt = _downAt;
    _downAt = null;
    if (downAt == null) return;
    if ((intent.pointerUpEvent.position - downAt).distance < kTouchSlop) {
      intent.focusNode.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      EditableTextTapOutsideIntent:
          CallbackAction<EditableTextTapOutsideIntent>(onInvoke: _down),
      EditableTextTapUpOutsideIntent:
          CallbackAction<EditableTextTapUpOutsideIntent>(onInvoke: _up),
    },
    child: widget.child,
  );
}
