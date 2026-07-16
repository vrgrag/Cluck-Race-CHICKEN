import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../setup/veiled_strings.dart';

/// HTTP client whose outgoing User-Agent mimics a real device Chrome.
/// The same value drives the WebView's UA — partner backends cross-check
/// the two and reject the session on mismatch.
class MaskedClient extends http.BaseClient {
  final http.Client _inner = http.Client();
  String _face = 'Mozilla/5.0';

  String get userAgent => _face;

  /// Reads device info + Chrome/WebKit fragments and composes the UA
  /// string. Call once at startup, before any bridge issues a request.
  Future<void> prime() async {
    final String chrome = _orDefault(liftChromeTag(), '149.0.7823.147');
    final String webkit = _orDefault(liftWebkitTag(), '537.36');

    try {
      final DeviceInfoPlugin sniffer = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo a = await sniffer.androidInfo;
        final String buildTag = a.display.isNotEmpty ? a.display : a.id;
        _face = 'Mozilla/5.0 (Linux; Android ${a.version.release}; '
            '${a.brand} ${a.model} Build/$buildTag) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit';
      } else if (Platform.isIOS) {
        final IosDeviceInfo i = await sniffer.iosInfo;
        final String osTag = i.systemVersion.replaceAll('.', '_');
        _face = 'Mozilla/5.0 (iPhone; CPU iPhone OS $osTag like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/$webkit';
      }
    } catch (_) {
      _face = 'Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/UP1A) '
          'AppleWebKit/$webkit (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$webkit';
    }
  }

  static String _orDefault(String value, String fallback) =>
      value.isNotEmpty ? value : fallback;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _face);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

/// Shared HTTP client used by every outbound bridge.
final MaskedClient coopHttp = MaskedClient();
