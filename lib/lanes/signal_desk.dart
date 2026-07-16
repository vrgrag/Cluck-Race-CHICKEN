import 'dart:convert';

import '../kinds/signal_reply.dart';
import '../setup/run_profile.dart';
import 'locker.dart';
import 'masked_client.dart';

/// Talks to the mode-decision gate. On an approved reply, writes
/// destination + TTL through the Locker so a returning launch with no
/// connectivity can still fall back to the last-known-good link.
class SignalDesk {
  SignalDesk(this._locker);

  final Locker _locker;

  Future<SignalReply> query(Map<String, dynamic> body) async {
    final String endpoint = RunProfile.gateEndpoint;
    if (endpoint.isEmpty) {
      return SignalReply.aborted('no-endpoint');
    }

    try {
      final response = await coopHttp
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        return SignalReply.aborted('http-${response.statusCode}');
      }

      final Map<String, dynamic> map =
          jsonDecode(response.body) as Map<String, dynamic>;
      final SignalReply reply = SignalReply.fromMap(map);

      if (reply.approved && reply.hasDestination) {
        await _locker.saveCachedTarget(reply.destination!);
        if (reply.freshUntil != null) {
          await _locker.saveTargetTtl(reply.freshUntil!);
        }
      }
      return reply;
    } catch (e) {
      return SignalReply.aborted(e.toString());
    }
  }

  Future<String?> cachedTarget() => _locker.loadCachedTarget();
}
