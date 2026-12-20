import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class EbolaHealthSession {
  const EbolaHealthSession({required this.userCode, required this.fullName,
    this.token, this.binding, this.sponsorCode, this.shopName, this.panStatus, this.aadhaarStatus});
  final String userCode, fullName;
  final String? token, binding, sponsorCode, shopName, panStatus, aadhaarStatus;
  static EbolaHealthSession? parse(dynamic value, {required bool profileOnly}) {
    if (value is! Map || value['ok'] != true) return null;
    final code = value['user_code'], name = value['full_name'];
    if (code is! String || !RegExp(r'^EBOLA[A-Z0-9]+$').hasMatch(code) ||
        name is! String || name.trim().isEmpty || name.length > 300) return null;
    String? optional(String key) {
      final v = value[key];
      return v is String && v.length <= 300 ? v : null;
    }
    if (profileOnly) return EbolaHealthSession(userCode: code, fullName: name,
      sponsorCode:optional('sponsor_code'),shopName:optional('shop_name'),
      panStatus:optional('pan_status'),aadhaarStatus:optional('aadhaar_status'));
    final token = value['token'], binding = value['binding'];
    final expires = DateTime.tryParse(value['expires_at']?.toString() ?? '');
    if (token is! String || !RegExp(r'^sh_[0-9a-f]{32}$').hasMatch(token) ||
        binding is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(binding) ||
        expires == null || !expires.isAfter(DateTime.now())) return null;
    return EbolaHealthSession(userCode: code, fullName: name,
      token: token, binding: binding);
  }
}

enum EbolaAccountEntry { session, login, signup }

Uri ebolaAccountEntryUri(EbolaAccountEntry entry) {
  const host = 'ebolascan.online';
  switch (entry) {
    case EbolaAccountEntry.login:
      return Uri.https(host, '/login.php');
    case EbolaAccountEntry.signup:
      return Uri.https(host, '/signup.php', {'ref': 'EBOLA000001'});
    case EbolaAccountEntry.session:
      return Uri.https(host, '/relay/wearables/member_profile.php', {'view': 'account'});
  }
}

/// Existing EBOLA login cookie; never accepts a public SDK key.
/// Owns a finite loading/error state instead of a silent white WebView.
class EbolaHealthAuth extends StatefulWidget {
  const EbolaHealthAuth({super.key, this.profileOnly = false,
    this.session, this.report, this.entry = EbolaAccountEntry.session,
    this.profileHost});
  final bool profileOnly;
  final EbolaAccountEntry entry;
  final String? profileHost;
  final EbolaHealthSession? session;
  final Map<String, Object?>? report;
  @override
  State<EbolaHealthAuth> createState() => _EbolaHealthAuthState();
}
class _EbolaHealthAuthState extends State<EbolaHealthAuth> {
  static const _root = 'https://ebolascan.online';
  String get _path => widget.profileOnly && !_saving
      ? '/relay/wearables/member_profile.php' : '/ai/health/sdk_token.php';
  bool get _saving => widget.report != null;
  Uri get _endpoint {
    final requested = widget.profileHost;
    final base = widget.profileOnly &&
        (requested == 'www.ebolascan.online' || requested == 'ebolascan.online')
      ? 'https://$requested' : _root;
    return Uri.parse('$base$_path').replace(queryParameters:
      {'view': _saving ? 'save' : widget.profileOnly ? 'account' : 'authorize'});
  }
  late final WebViewController _web;
  Timer? _timer;
  bool _done = false, _reading = false, _submitted = false, _loading = true;
  String? _error;
  String _status = 'Connecting to your EBOLA account…';
  int _attempt = 0;
  int _dashboardRedirects = 0;
  String? _pendingFinishedUrl;
  bool _trusted(String url) {
    final u = Uri.tryParse(url);
    return u != null && u.scheme == 'https' &&
      (u.host == 'www.ebolascan.online' || u.host == 'ebolascan.online') &&
      u.port == 443 && u.userInfo.isEmpty;
  }
  bool _isEndpoint(String url) => _trusted(url) && Uri.parse(url).path == _path &&
    Uri.parse(url).queryParameters['view'] == _endpoint.queryParameters['view'];
  void _fail(String message) {
    _timer?.cancel();
    if (!mounted || _done) return;
    setState(() { _error = message; _loading = false; });
  }
  void _arm() {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 45), () {
      _fail('Server did not respond in time. Check internet, login and server setup. No success confirmed.');
    });
  }
  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setBackgroundColor(Colors.white)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          if (_trusted(r.url)) return NavigationDecision.navigate;
          _fail('A redirect outside EBOLA was blocked. Use EBOLA account login and retry.');
          return NavigationDecision.prevent;
        },
        onPageStarted: (_) {
          if (!mounted || _done) return;
          setState(() { _loading = true; _error = null; });
          _arm();
        },
        onPageFinished: _finished,
        onWebResourceError: (e) {
          if (e.isForMainFrame != false) {
            _fail('EBOLA page failed to load (error ${e.errorCode}). Check the connection or server.');
          }
        },
      ));
    _load(initial: true);
  }
  Future<void> _load({bool initial = false}) async {
    if (!mounted || _done) return;
    _attempt++;
    _dashboardRedirects = 0;
    _pendingFinishedUrl = null;
    _submitted = false;
    setState(() { _loading = true; _error = null;
      _status = 'Connecting to your EBOLA account…'; });
    _arm();
    final target = initial && widget.profileOnly && widget.entry != EbolaAccountEntry.session
        ? ebolaAccountEntryUri(widget.entry) : _endpoint;
    try { await _web.loadRequest(target); }
    catch (_) { _fail('Unable to open the EBOLA service. Retry.'); }
  }
  Future<void> _finished(String url) async {
    if (!mounted || _done || !_trusted(url)) return;
    // A POST response can finish before the first onPageFinished handler returns.
    // Queue it instead of silently dropping the authorization result.
    if (_reading) { _pendingFinishedUrl = url; return; }
    _reading = true;
    final attempt = _attempt;
    try {
      if (await _web.currentUrl() != url) return;
      if (!_isEndpoint(url)) {
        if (widget.profileOnly && Uri.parse(url).path == '/dashboard.php') {
          if (++_dashboardRedirects > 1) {
            _fail('Member profile verification is unavailable. Return to your website dashboard.');
            return;
          }
          await _web.loadRequest(Uri.https(Uri.parse(url).host, _path,
            _endpoint.queryParameters));
          return;
        }
        if (Uri.parse(url).path == _path) {
          _fail('The server authorization route is outdated or redirected incorrectly. Deploy the matching server files.');
          return;
        }
        _timer?.cancel();
        if (!mounted || attempt != _attempt) return;
        setState(() { _loading = false;
          _status = widget.profileOnly
            ? 'Complete login or registration on the EBOLA website, then press ENTER EBOLAVERSE.'
            : 'Sign in with your EBOLA account, then press Continue.'; });
        return;
      }
      final raw = await _web.runJavaScriptReturningResult(
        'JSON.stringify({form:!!document.getElementById("ebola-token-form"),'
        'ready:!!document.getElementById("ebola-save-ready"),'
        'result:document.getElementById("ebola-token-result")?.textContent||"",'
        'error:document.getElementById("ebola-health-error")?.textContent||"",'
        'body:document.body?.innerText?.slice(0,16000)||""})');
      dynamic data = jsonDecode(raw.toString());
      if (data is String) data = jsonDecode(data);
      if (!mounted || _done || attempt != _attempt || await _web.currentUrl() != url) return;
      if (data is! Map) { _fail('Invalid server response.'); return; }
      final message = data['error'];
      if (message is String && message.isNotEmpty) {
        _fail(message.length > 300 ? 'Health service unavailable.' : message); return;
      }
      if (_saving && data['ready'] == true && !_submitted) {
        final session = widget.session;
        if (session?.binding == null) { _fail('Scan account expired.'); return; }
        _submitted = true;
        setState(() { _loading = true; _status = 'Saving encrypted report…'; });
        _arm();
        final fields = jsonEncode({'health_binding':session!.binding,
          'consent':'1','report':jsonEncode(widget.report)});
        // Same-origin POST; never put health data or binding in a URL.
        await _web.runJavaScript('''(() => {
          const form=document.createElement('form');form.method='POST';
          form.action=location.href;
          const fields=$fields;
          for(const [k,v] of Object.entries(fields)){
            const e=document.createElement('input');e.type='hidden';e.name=k;e.value=v;form.append(e);
          }document.body.append(form);form.submit();
        })()''');
        return;
      }
      if (!_saving && !widget.profileOnly && data['form'] == true && !_submitted) {
        _submitted = true;
        setState(() { _loading = true; _status = 'Requesting secure mobile scan authorization…'; });
        _arm();
        await _web.runJavaScript('document.getElementById("ebola-token-form").submit()');
        return;
      }
      if (_saving && _submitted) {
        dynamic receipt;
        try { receipt = jsonDecode(data['body']?.toString() ?? ''); } catch (_) {}
        if (receipt is Map && receipt['ok'] == true && receipt['file_id'] is String) {
          _complete(true); return;
        }
        _fail('Encrypted save not confirmed. Check login and Vault setup before retrying.'); return;
      }
      final result = data['result'];
      if (result is String && result.isNotEmpty) {
        final parsed = EbolaHealthSession.parse(jsonDecode(result), profileOnly:widget.profileOnly);
        if (parsed != null) { _complete(parsed); return; }
        _fail('Invalid or expired account authorization.'); return;
      }
      dynamic failure;
      try { failure = jsonDecode(data['body']?.toString() ?? ''); } catch (_) {}
      // A deployed member endpoint can return a JSON body instead of the
      // HTML result element. Trust only the exact HTTPS endpoint already checked.
      if (widget.profileOnly && !_saving) {
        final parsed = EbolaHealthSession.parse(failure, profileOnly: true);
        if (parsed != null) { _complete(parsed); return; }
      }
      final detail = failure is Map ? failure['error'] : null;
      _fail(detail is String && detail.length <= 300 ? detail :
        'The authorization endpoint returned a blank or unexpected page. Check server deployment.');
    } catch (_) { if (attempt == _attempt) _fail('Unable to read the EBOLA service response.'); }
    finally {
      _reading = false;
      final pending = _pendingFinishedUrl;
      _pendingFinishedUrl = null;
      if (mounted && !_done && pending != null) unawaited(_finished(pending));
    }
  }
  void _complete(Object result) {
    if (!mounted || _done) return;
    _done = true; _timer?.cancel();
    Navigator.of(context).pop(result);
  }
  @override
  void dispose() { _timer?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(title: Text(_saving ? 'Save private health report' :
      widget.profileOnly ? 'EBOLA member account' : 'Secure scan authorization')),
    body: SafeArea(child: Column(children: [
      if (_loading) const LinearProgressIndicator(),
      Padding(padding: const EdgeInsets.all(14), child: Text(_error ?? _status,
        style: TextStyle(color: _error == null ? Colors.black87 : const Color(0xffb60025)))),
      if (!_loading || _error != null) Padding(padding: const EdgeInsets.symmetric(horizontal:12),
        child: Wrap(spacing:8, children:[
          FilledButton(onPressed: _submitted ? null : () => _load(),
            child: Text(widget.profileOnly ? 'ENTER EBOLAVERSE' : 'Continue / reload')),
          if (_submitted && !_saving && _error != null)
            OutlinedButton(onPressed: () => _load(), child: const Text('Request authorization again')),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Back')),
        ])),
      // Never display a JSON token or sensitive Vault response.
      Expanded(child: Stack(children: [
        WebViewWidget(controller: _web),
        if (_loading || _error != null || _submitted)
          Positioned.fill(child: ColoredBox(color: Colors.white, child: Center(
            child: _loading && _error == null ? const CircularProgressIndicator() :
              const Icon(Icons.info_outline, size:48, color:Color(0xffb60025))))),
      ])),
    ])),
  );
}
