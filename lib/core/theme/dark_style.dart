/// How the app looks in the dark: the user picks one of three designs
/// (Profil → Darstellung). The light design is the same for everyone.
enum DarkStyle {
  /// "Glas & Foto": a soft, blurred food photo behind see-through cards.
  glass,

  /// "Farbige Karten": almost black, every card tinted in its own colour.
  colorful,

  /// "Abendhimmel": an evening sky with stars, tinted see-through cards.
  sky;

  /// The style stored as [name]; a missing or unknown name (an older app
  /// version, a typo) gives [defaultDarkStyle].
  static DarkStyle fromName(String? name) =>
      values.asNameMap()[name] ?? defaultDarkStyle;
}

/// What the app shows in the dark until the user chooses.
const defaultDarkStyle = DarkStyle.sky;
