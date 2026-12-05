import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Uses the existing EBOLA web login, never accepts a user-entered SDK key.
class EbolaHealthAuth extends StatefulWidget {
  const EbolaHealthAuth({super.key});
  @override
  State<EbolaHealthAuth> createState() => _EbolaHealthAuthState();
}
class _EbolaHealthAuthState extends State<EbolaHealthAuth> {
  static final endpoint = Uri.parse('https://www.ebolascan.online/ai/health/sdk_token.php');
  late final WebViewController _web;
  bool _done = false;
  bool _reading = false;
  bool _submitted = false;
  bool _trusted(String url) {
    final u = Uri.tryParse(url);
    return u != null && u.scheme == 'https' && u.host == endpoint.host && u.port == 443 && u.userInfo.isEmpty;
  }
  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) => _trusted(r.url) ? NavigationDecision.navigate : NavigationDecision.prevent,
        onPageFinished: _finished,
      ))..loadRequest(endpoint);
  }
  Future<void> _finished(String url) async {
    if (!mounted || _done || _reading || !_trusted(url) || Uri.parse(url).path != endpoint.path) return;
    _reading = true;
    try {
      if (await _web.currentUrl() != url) return;
      final raw = await _web.runJavaScriptReturningResult('JSON.stringify({form:!!document.getElementById("ebola-token-form"),result:document.getElementById("ebola-token-result")?.textContent||""})');
      dynamic data = jsonDecode(raw.toString());
      if (data is String) data = jsonDecode(data);
      if (data is! Map || !mounted || await _web.currentUrl() != url) return;
      if (data['form'] == true && !_submitted) {
        _submitted = true;
        await _web.runJavaScript('document.getElementById("ebola-token-form").submit()');
      } else if (data['result'] is String && (data['result'] as String).isNotEmpty) {
        final result = jsonDecode(data['result'] as String);
        final token = result['token'];
        if (token is String && RegExp(r'^sh_[0-9a-f]{32}$').hasMatch(token) && mounted) {
          _done = true;
          Navigator.of(context).pop(token);
        }
      }
    } catch (_) { /* No credentials or personal data in logs. */ }
    finally { _reading = false; }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('EBOLA secure scan authorization')),
    body: SafeArea(child: WebViewWidget(controller: _web)),
  );
}
