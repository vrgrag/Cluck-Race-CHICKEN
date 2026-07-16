import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../lanes/beacon_relay.dart';
import '../lanes/locker.dart';
import '../lanes/masked_client.dart';
import '../lanes/pulse_guard.dart';
import '../lanes/trace.dart';
import 'lost_signal_stage.dart';

/// Immersive full-screen WebView. Hosts the partner content link with
/// forged device UA, both orientations, external-scheme hand-off,
/// redirect-loop recovery, live connectivity guard, warm push landing,
/// file uploads, third-party cookies, media autoplay and safe-area
/// / keyboard JS fixes.
///
/// Landscape safe zone: `SafeArea(bottom: false)` keeps a gutter around
/// the camera cutout on BOTH long edges (verified per pitfalls §14).
/// Bottom stays 0 because the keyboard is handled by the JS scroll fix.
class PortalStage extends StatefulWidget {
  const PortalStage({
    super.key,
    required this.link,
    required this.locker,
    required this.relay,
    required this.pulse,
  });

  final String link;
  final Locker locker;
  final BeaconRelay relay;
  final PulseGuard pulse;

  @override
  State<PortalStage> createState() => _PortalStageState();
}

class _PortalStageState extends State<PortalStage>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _spinner = true;
  bool _offlineShown = false;
  String? _lastMainFrame;
  int _redirectRetries = 0;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _offlineDebounce;

  // Funnel bookkeeping — see clarity_analytics.mdc §4.
  //   [_offerReached]  first successful main-frame load; latches true.
  //   [_pageHadError]  reset per navigation so a mid-load error can't
  //                    flip _offerReached to true.
  bool _offerReached = false;
  bool _pageHadError = false;

  // High-cardinality URL regex kept as static finals — see the guide's
  // §"Keep event names STABLE and few"; anything with a URL fragment
  // goes into a tag, not an event name.
  static final RegExp _depositRx = RegExp(
    r'(deposit|cashier|top.?up|replenish|payment|checkout|wallet|пополн|депозит|касс|оплат|внести|платеж)',
    caseSensitive: false,
  );
  static final RegExp _registerRx = RegExp(
    r'(sign.?up|regist|create.?account|onboarding|регистрац|зарегистр)',
    caseSensitive: false,
  );
  static final RegExp _loginRx = RegExp(
    r'(sign.?in|log.?in|log.?on|/auth\b|authoriz|войти|вход|авториз)',
    caseSensitive: false,
  );

  // MethodChannel is unique to this project — must match MainActivity.kt.
  static const MethodChannel _uploadBridge = MethodChannel('coop/media');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Trace.screen('web');
    Trace.event('web_open');
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _sinkIntoImmersive();
    _wireController();

    widget.relay.onTarget = (String link) {
      if (mounted) _web.loadRequest(Uri.parse(link));
    };

    _connSub = widget.pulse.stream.listen((List<ConnectivityResult> r) {
      final bool allNone =
          r.isNotEmpty && r.every((ConnectivityResult e) => e == ConnectivityResult.none);
      if (!allNone) {
        _offlineDebounce?.cancel();
        return;
      }
      // Debounce VPN-flicker false-positives.
      _offlineDebounce?.cancel();
      _offlineDebounce = Timer(const Duration(milliseconds: 700), _openOffline);
    });
  }

  void _sinkIntoImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sinkIntoImmersive();
      Trace.event('web_foreground');
    } else if (state == AppLifecycleState.paused) {
      // Paused while inside the WebView is the clearest drop-off marker
      // — combined with `last_screen` in the dashboard it isolates
      // users who bailed on the offer page.
      Trace.event('web_background');
    }
  }

  void _wireController() {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(coopHttp.userAgent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..addJavaScriptChannel(
        // Fingerprint-distinct channel name — must match the JS bridge
        // in _installProbe() below.
        'CoopSignal',
        onMessageReceived: (JavaScriptMessage m) => _onWebSignal(m.message),
      )
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          _pageHadError = false;
          if (mounted) setState(() => _spinner = true);
        },
        onPageFinished: (String url) {
          if (mounted) setState(() => _spinner = false);
          _redirectRetries = 0;
          _sedateSafeArea();
          _tameKeyboard();
          _installProbe();
          _trackPage(url);
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;
          _pageHadError = true;
          final String d = err.description.toLowerCase();
          final bool loop = d.contains('too_many_redirects') ||
              d.contains('too many redirects') ||
              err.errorCode == -1007 ||
              err.errorCode == -9;

          if (loop && _lastMainFrame != null && _redirectRetries < 3) {
            _redirectRetries++;
            _web.loadRequest(Uri.parse(_lastMainFrame!));
            return;
          }

          _reportError(err);

          // Cover WebView's native error page immediately.
          if (mounted) setState(() => _spinner = true);

          final bool dnsOrDrop = d.contains('name_not_resolved') ||
              d.contains('err_name_not_resolved') ||
              d.contains('internet_disconnected') ||
              d.contains('network_changed') ||
              err.errorCode == -105 ||
              err.errorCode == -106 ||
              err.errorCode == -21 ||
              err.errorCode == -2 ||
              err.errorCode == -6;
          if (dnsOrDrop) {
            _openOffline();
          } else {
            _guardOffline();
          }
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> inApp = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (inApp.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMainFrame = req.url;
            return NavigationDecision.navigate;
          }
          Trace.event('web_external');
          Trace.tag('web_external_scheme', uri.scheme);
          _openExternal(uri);
          return NavigationDecision.prevent;
        },
      ));

    _tuneAndroid();
    _web.loadRequest(Uri.parse(widget.link));
  }

  void _tuneAndroid() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
    final AndroidWebViewController a =
        _web.platform as AndroidWebViewController;

    // Inline autoplay video (TZ §"Inline autoplay video").
    a.setMediaPlaybackRequiresUserGesture(false);

    // Auto-grant DRM / camera / mic requests so partner streams play
    // without a modal permission prompt (TZ §"Protected Media").
    a.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest req) => req.grant(),
    );

    // Native file chooser bridge (TZ §"File upload"). No file_picker
    // dependency — the picked URIs come back over MethodChannel.
    a.setOnShowFileSelector(_pickFiles);

    // Third-party cookies for OAuth / payment provider sessions.
    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(a, true);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final List<Object?>? picked = await _uploadBridge
          .invokeMethod<List<Object?>>('choose', <String, Object>{
        'multiple': params.mode == FileSelectorMode.openMultiple,
        'mimeTypes': params.acceptTypes
            .where((String t) => t.trim().isNotEmpty)
            .toList(),
      });
      if (picked == null) return const <String>[];
      return picked.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _openExternal(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  // Probe-then-show: used for transient WebView load errors.
  Future<void> _guardOffline() async {
    if (_offlineShown) return;
    final bool online = await widget.pulse.canReach();
    if (online) return;
    _openOffline();
  }

  void _openOffline() {
    if (_offlineShown || !mounted) return;
    _offlineShown = true;
    final String current = _lastMainFrame ?? widget.link;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LostSignalStage(
          onRetryBuild: (_) => PortalStage(
            link: current,
            locker: widget.locker,
            relay: widget.relay,
            pulse: widget.pulse,
          ),
        ),
      ),
    );
  }

  // Scrolls the focused field above the keyboard. Single delayed pass
  // with behavior:'auto' to avoid fighting the keyboard animator.
  void _tameKeyboard() {
    _web.runJavaScript(r'''
(function(){
  if (window.__coopKb) return; window.__coopKb = true;
  function isField(el){return el && (el.tagName==='INPUT' || el.tagName==='TEXTAREA' || el.isContentEditable);}
  function bring(){
    var el = document.activeElement; if(!isField(el)) return;
    var vp = window.visualViewport;
    if (vp) {
      var r = el.getBoundingClientRect(); var bottom = vp.offsetTop + vp.height;
      if (r.bottom > bottom - 20 || r.top < vp.offsetTop) { el.scrollIntoView({behavior:'auto', block:'nearest'}); }
    } else {
      el.scrollIntoView({behavior:'auto', block:'nearest'});
    }
  }
  document.addEventListener('focusin', function(e){ if(isField(e.target)) setTimeout(bring, 350); });
  if (window.visualViewport) {
    var prev = window.visualViewport.height;
    window.visualViewport.addEventListener('resize', function(){
      var h = window.visualViewport.height; if (h < prev) setTimeout(bring, 120); prev = h;
    });
  }
})();
''');
  }

  // Neutralizes site safe-area insets so notched Android shows no white
  // bands. Only touches CSS variables + narrow known top-spacer classes —
  // never html/body/#app/#root (see webview_safe_area_injection.mdc).
  void _sedateSafeArea() {
    _web.runJavaScript(r'''
(function(){
  if (window.__coopSa) return; window.__coopSa = true;
  var ID = '__coop_sa';
  var CSS = ':root{'+
    '--safe-area-inset-top:0px!important;--safe-area-inset-right:0px!important;'+
    '--safe-area-inset-bottom:0px!important;--safe-area-inset-left:0px!important;'+
    '--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;'+
    '--safe-top:0px!important;--safe-bottom:0px!important;'+
    '--safe-left:0px!important;--safe-right:0px!important;'+
  '}'+
  '.gameview-mobile-header,.app-header,.js-safe-top{'+
    'padding-top:0!important;margin-top:0!important;'+
  '}';
  function kbOpen(){ if (!window.visualViewport) return false; return window.visualViewport.height < window.innerHeight * 0.75; }
  function apply(){
    if (kbOpen()) return;
    var head = document.head || document.documentElement; if (!head) return;
    var m = document.querySelector('meta[name="viewport"]');
    if (m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content')||'')){
      var c = (m.getAttribute('content')||'').replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      m.setAttribute('content', c + (c ? ', ' : '') + 'viewport-fit=contain');
    }
    var s = document.getElementById(ID);
    if (!s){ s = document.createElement('style'); s.id = ID; head.appendChild(s); }
    if (s.textContent !== CSS) s.textContent = CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var o = history[fn]; history[fn] = function(){ var r = o.apply(this, arguments); setTimeout(apply, 80); setTimeout(apply, 400); return r; };
  });
  window.addEventListener('popstate', function(){ setTimeout(apply, 80); });
  setInterval(apply, 2500);
})();
''');
  }

  // ── Funnel instrumentation ─────────────────────────────────────────
  //
  // Session replay only sees the WebView RECTANGLE — the DOM inside is
  // invisible. Everything below emits Clarity custom events so the
  // dashboard can answer "did the user actually reach the offer, and
  // where did they drop off?".

  void _trackPage(String url) {
    final Uri? uri = Uri.tryParse(url);
    Trace.screenName(
      'web:${uri == null ? url : '${uri.host}${uri.path}'}',
    );
    Trace.event('web_page');
    Trace.tag('web_last_url', url);

    if (!_offerReached && !_pageHadError) {
      _offerReached = true;
      Trace.event('web_offer_reached');
      Trace.tag('offer_reached', 'true');
      if (uri?.host != null) Trace.tag('offer_host', uri!.host);
    }
    if (_depositRx.hasMatch(url)) {
      Trace.event('web_cashier_page');
      Trace.tag('reached_cashier', 'true');
    }
    _trackAuthPage(url);
  }

  void _trackAuthPage(String url) {
    if (_registerRx.hasMatch(url)) {
      Trace.event('web_register_page');
      Trace.tag('reached_register', 'true');
    } else if (_loginRx.hasMatch(url)) {
      Trace.event('web_login_page');
      Trace.tag('reached_login', 'true');
    }
  }

  void _reportError(WebResourceError err) {
    final String reason = _classifyError(err);
    final String failed = _lastMainFrame ?? widget.link;
    final String host = Uri.tryParse(failed)?.host ?? '';
    Trace.event('web_error');
    Trace.tag('web_error_reason', reason);
    Trace.tag('web_last_error', '${err.errorCode}:${err.description}');
    if (host.isNotEmpty) Trace.tag('web_error_host', host);
    if (!_offerReached) {
      Trace.event('web_offer_unreachable');
      Trace.tag('offer_reached', 'false');
      Trace.tag('offer_unreachable_reason', reason);
    } else {
      Trace.event('web_error_after_load');
    }
  }

  static String _classifyError(WebResourceError err) {
    final String d = err.description.toLowerCase();
    final int c = err.errorCode;
    if (d.contains('connection_refused') || d.contains('connection refused')) {
      return 'connection_refused';
    }
    if (d.contains('too_many_redirects') ||
        d.contains('too many redirects')) {
      return 'redirect_loop';
    }
    if (d.contains('name_not_resolved') ||
        d.contains('address_unreachable') ||
        d.contains('unknownhost') ||
        c == -2) {
      return 'dns_unresolved';
    }
    if (d.contains('timed out') || d.contains('timeout') || c == -8) {
      return 'timeout';
    }
    if (d.contains('internet_disconnected') ||
        d.contains('network_changed') ||
        c == -6) {
      return 'no_network';
    }
    if (d.contains('connection_reset')) return 'connection_reset';
    if (d.contains('connection_closed') || d.contains('empty_response')) {
      return 'connection_closed';
    }
    if (d.contains('ssl') || d.contains('cert') || c == -11) {
      return 'ssl_error';
    }
    if (d.contains('blocked')) return 'blocked';
    return 'other';
  }

  // In-page probe. Idempotent (window.__coopProbe guard) so it can be
  // re-injected on every navigation. Reports SPA route changes, deposit
  // / register / login clicks, and auth form submits over the
  // `CoopSignal` JavaScriptChannel.
  void _installProbe() {
    _web.runJavaScript(r'''
(function(){
  if (window.__coopProbe) return; window.__coopProbe = true;
  function send(t){ try { CoopSignal.postMessage(t); } catch(e){} }
  var DEP=/(deposit|cashier|top.?up|add funds|replenish|payment|pay now|checkout|withdraw|пополн|депозит|касс|оплат|внести|вывод|платеж)/i;
  var REG=/(sign.?up|regist|create.?account|регистрац|зарегистр)/i;
  var LOG=/(sign.?in|log.?in|log.?on|войти|вход|авториз)/i;
  var lastPath='';
  function reportPath(){ var p=location.pathname+location.search; if(p!==lastPath){ lastPath=p; send('path:'+p);} }
  reportPath();
  ['pushState','replaceState'].forEach(function(fn){ var o=history[fn]; history[fn]=function(){ var r=o.apply(this,arguments); setTimeout(reportPath,60); return r; }; });
  window.addEventListener('popstate',function(){ setTimeout(reportPath,60); });
  document.addEventListener('click',function(e){
    try{ var el=e.target;
      for(var i=0;i<4&&el;i++){
        var t=((el.innerText||el.value||(el.getAttribute&&el.getAttribute('aria-label'))||'')+'').trim();
        if(t){ if(DEP.test(t)){send('deposit_click:'+t.slice(0,60));return;}
               if(REG.test(t)){send('register_click:'+t.slice(0,60));return;}
               if(LOG.test(t)){send('login_click:'+t.slice(0,60));return;} }
        el=el.parentElement;
      }
    }catch(x){}
  },true);
  document.addEventListener('submit',function(e){
    try{ var f=e.target;
      var pw=f.querySelectorAll?f.querySelectorAll('input[type="password"]'):[];
      var blob=((f.innerText||'')+' '+(f.getAttribute('action')||'')+' '+(f.className||''));
      var confirm=f.querySelector&&(f.querySelector('input[name*="confirm" i]')||f.querySelector('input[name*="repeat" i]'));
      if(pw&&pw.length>=2){send('auth_submit:register');return;}
      if(pw&&pw.length===1){ send('auth_submit:'+((confirm||REG.test(blob))?'register':'login')); return; }
      if(REG.test(blob)){send('auth_submit:register');return;}
      if(LOG.test(blob)){send('auth_submit:login');return;}
      send('form_submit');
    }catch(x){ send('form_submit'); }
  },true);
})();
''');
  }

  void _onWebSignal(String raw) {
    final int i = raw.indexOf(':');
    final String type = i < 0 ? raw : raw.substring(0, i);
    final String data = i < 0 ? '' : raw.substring(i + 1);
    switch (type) {
      case 'path':
        Trace.event('web_spa_route');
        Trace.tag('web_last_path', data);
        if (_depositRx.hasMatch(data)) {
          Trace.event('web_cashier_page');
          Trace.tag('reached_cashier', 'true');
        }
        _trackAuthPage(data);
        break;
      case 'deposit_click':
        Trace.event('web_deposit_click');
        Trace.tag('deposit_intent', 'true');
        if (data.isNotEmpty) Trace.tag('deposit_label', data);
        break;
      case 'register_click':
        Trace.event('web_register_click');
        Trace.tag('register_intent', 'true');
        break;
      case 'login_click':
        Trace.event('web_login_click');
        Trace.tag('login_intent', 'true');
        break;
      case 'auth_submit':
        if (data == 'register') {
          Trace.event('web_register_submit');
          Trace.tag('attempted_register', 'true');
        } else {
          Trace.event('web_login_submit');
          Trace.tag('attempted_login', 'true');
        }
        break;
      case 'form_submit':
        Trace.event('web_form_submit');
        break;
    }
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connSub?.cancel();
    _offlineDebounce?.cancel();
    widget.relay.onTarget = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _back();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Camera cutout gutter in BOTH orientations (top in portrait,
            // sides in landscape). Bottom stays 0 because the keyboard is
            // handled by the JS scroll fix; adding a bottom inset would
            // fight the layout on tall content.
            SafeArea(
              bottom: false,
              child: WebViewWidget(controller: _web),
            ),
            if (_spinner && !landscape)
              const ColoredBox(
                color: Color(0x80000000),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Color(0xFFF29B1E)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
