import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../setup/run_profile.dart';
import '../setup/veiled_strings.dart';
import 'masked_client.dart';

/// Attribution bridge: install-conversion payload + deep-link click +
/// app-open attribution, folded into the mode-decision body.
///
/// Organic false-positive guard: if the first callback reports
/// `af_status == "Organic"` we wait a short interval and re-query the
/// GCD endpoint to fetch the real attribution.
///
/// When the dev key is empty (before manager hand-off) the bridge
/// short-circuits so the shell doesn't stall for 30 s waiting for
/// a callback that will never fire.
class TrailScout {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installPayload;
  Map<String, dynamic>? _deepLinkPayload;
  Map<String, dynamic>? _resumeAttribution;

  final Completer<Map<String, dynamic>> _installReady =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkReady = Completer<void>();

  bool _wound = false;

  /// Wires the SDK. Safe to call more than once — no-op after the
  /// first successful wind.
  Future<void> wind() async {
    if (_wound) return;
    _wound = true;

    final String devKey = RunProfile.attributionKey;
    if (devKey.isEmpty) {
      _fulfillInstall(<String, dynamic>{});
      _fulfillDeepLink();
      return;
    }

    final AppsFlyerOptions options = AppsFlyerOptions(
      afDevKey: devKey,
      appId: RunProfile.storeNumericId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic res) async {
      final Map<String, dynamic> payload = _flatten(res);
      final String? status = payload['af_status']?.toString();
      if (status == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: RunProfile.organicRecheckDelay),
        );
        final Map<String, dynamic>? refined = await _gcdRefine();
        _installPayload = refined ?? payload;
      } else {
        _installPayload = payload;
      }
      _fulfillInstall(_installPayload ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic res) {
      _resumeAttribution = _flatten(res);
    });

    sdk.onDeepLinking((DeepLinkResult result) {
      final Map<String, dynamic>? click = result.deepLink?.clickEvent;
      if (click != null) {
        _deepLinkPayload = Map<String, dynamic>.from(click);
      }
      _fulfillDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _fulfillInstall(<String, dynamic>{});
      _fulfillDeepLink();
    }
  }

  Future<Map<String, dynamic>> awaitInstallPayload({int seconds = 30}) {
    return _installReady.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  Future<void> awaitDeepLink() {
    return _deepLinkReady.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> sniffUid() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Merges attribution + device fields into a flat JSON body ready
  /// for the mode-decision POST. Push token / firebase project are
  /// OMITTED when unavailable (never sent as null / "").
  Future<Map<String, dynamic>> weaveGateBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_installPayload != null) body.addAll(_installPayload!);
    _deepLinkPayload
        ?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));
    _resumeAttribution
        ?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));

    body['af_id'] = await sniffUid() ?? '';
    body['bundle_id'] = RunProfile.packageId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = RunProfile.marketId;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final String project = RunProfile.messagingProject;
    if (project.isNotEmpty) {
      body['firebase_project_id'] = project;
    }

    if (kDebugMode) {
      debugPrint('[TrailScout] gate body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _gcdRefine() async {
    try {
      final String? deviceId = await sniffUid();
      if (deviceId == null) return null;
      final String appId = Platform.isIOS
          ? RunProfile.storeNumericId
          : RunProfile.packageId;
      final String url = composeGcdUrl(appId, deviceId);
      if (url.isEmpty) return null;

      final response = await coopHttp
          .get(Uri.parse(url), headers: <String, String>{
            'authorization': 'Bearer ${RunProfile.attributionKey}',
          })
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _fulfillInstall(Map<String, dynamic> data) {
    if (!_installReady.isCompleted) _installReady.complete(data);
  }

  void _fulfillDeepLink() {
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }

  static Map<String, dynamic> _flatten(dynamic res) {
    if (res is! Map) return <String, dynamic>{};
    final dynamic inner = res['payload'] ?? res['data'] ?? res;
    if (inner is Map) {
      return inner.map(
        (dynamic k, dynamic v) => MapEntry<String, dynamic>(k.toString(), v),
      );
    }
    return <String, dynamic>{};
  }
}
