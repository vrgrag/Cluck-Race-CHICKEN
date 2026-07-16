/// Parsed response from the mode-decision gate.
///
/// Wire format from the backend is `{ ok, url, expires, message }`.
/// Field names inside the class are renamed to avoid a shared symbol
/// footprint with other shells, but the JSON keys are consumed verbatim.
class SignalReply {
  const SignalReply({
    required this.approved,
    this.destination,
    this.diagnostic,
    this.freshUntil,
  });

  /// Backend `ok`. True → open the WebView with [destination].
  final bool approved;

  /// Backend `url` — content link to display.
  final String? destination;

  /// Backend `message` — free-text diagnostic (rare).
  final String? diagnostic;

  /// Backend `expires` — unix seconds; refetch after this timestamp.
  final int? freshUntil;

  bool get hasDestination =>
      destination != null && destination!.isNotEmpty;

  factory SignalReply.fromMap(Map<String, dynamic> raw) {
    return SignalReply(
      approved: raw['ok'] as bool? ?? false,
      destination: raw['url'] as String?,
      diagnostic: raw['message'] as String?,
      freshUntil: (raw['expires'] as num?)?.toInt(),
    );
  }

  factory SignalReply.aborted(String note) =>
      SignalReply(approved: false, diagnostic: note);
}
