/// Which experience this install has been locked onto.
///
/// - [portal]  — previously routed to the WebView (gray path).
/// - [garden]  — previously routed to the native game (white path).
/// - [drifting] — first launch, no verdict yet.
enum RunMode {
  portal,
  garden,
  drifting;

  static RunMode fromToken(String? raw) {
    switch (raw) {
      case 'portal':
        return RunMode.portal;
      case 'garden':
        return RunMode.garden;
      default:
        return RunMode.drifting;
    }
  }

  String toToken() => name;
}
