import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Transfers a real local glasses file into the authenticated, same-origin
/// Mainchatbar attachment queue. The user reviews and sends it to Krishna.
class EbolaKrishnaMediaSend extends StatefulWidget {
  const EbolaKrishnaMediaSend({super.key, required this.file, required this.isVideo});
  final File file;
  final bool isVideo;
  @override
  State<EbolaKrishnaMediaSend> createState() => _EbolaKrishnaMediaSendState();
}

class _EbolaKrishnaMediaSendState extends State<EbolaKrishnaMediaSend> {
  static const int maxBytes = 32 * 1024 * 1024;
  static final Uri _entry = Uri.parse('https://www.ebolascan.online/mainchatbar.php');
  late final WebViewController _controller;
  bool _busy = false;
  bool _ready = false;
  bool _queued = false;
  String _status = 'Sign in if required, enable Connect device input, then attach the file.';
  bool _owned(Uri? uri) => uri != null && uri.scheme == 'https' &&
      (uri.host == 'ebolascan.online' || uri.host == 'www.ebolascan.online') &&
      uri.port == 443 && uri.userInfo.isEmpty;
  bool _composer(Uri? uri) => _owned(uri) && uri!.path == '/mainchatbar.php';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (n) => !n.isMainFrame || _owned(Uri.tryParse(n.url))
            ? NavigationDecision.navigate : NavigationDecision.prevent,
        onPageStarted: (_) { if (mounted) setState(() { _ready = false; _queued = false; }); },
        onPageFinished: (url) { if (mounted) setState(() { _ready = _composer(Uri.tryParse(url)); }); },
        onWebResourceError: (e) { if (mounted && e.isForMainFrame == true) setState(() => _status = 'Website connection failed.'); },
      ))
      ..loadRequest(_entry);
  }

  Future<bool> _call(String name, List<Object> args) async {
    final url = await _controller.currentUrl();
    if (!_composer(Uri.tryParse(url ?? ''))) return false;
    final method = jsonEncode(name);
    final arguments = jsonEncode(args);
    // Check again inside the actual page at dispatch.
    final script = """(() => {
      if(location.protocol !== 'https:' ||
        !['ebolascan.online','www.ebolascan.online'].includes(location.hostname) ||
        location.port || location.pathname !== '/mainchatbar.php') return false;
      const bridge=window.AIONGlassMediaTransfer;
      return !!bridge && bridge[$method](...$arguments)===true;
    })()""";
    final value = await _controller.runJavaScriptReturningResult(script);
    return value == true || value.toString() == 'true';
  }

  String? _mime() {
    final path = widget.file.path.toLowerCase();
    if (widget.isVideo) {
      if (path.endsWith('.mp4')) return 'video/mp4';
      if (path.endsWith('.webm')) return 'video/webm';
      return null;
    }
    if (path.endsWith('.jpg') || path.endsWith('.jpeg')) return 'image/jpeg';
    if (path.endsWith('.png')) return 'image/png';
    if (path.endsWith('.webp')) return 'image/webp';
    return null;
  }

  Future<void> _attach() async {
    if (_busy || !_ready || _queued) return;
    setState(() { _busy = true; _status = 'Checking selected media…'; });
    try {
      final size = await widget.file.length();
      final mime = _mime();
      if (mime == null || size < 1 || size > maxBytes) {
        throw StateError('Unsupported media or exceeds 32 MB; use the website attachment picker.');
      }
      final id = 'glass_' + DateTime.now().microsecondsSinceEpoch.toString() + '_' + Random.secure().nextInt(1<<30).toString();
      if (!await _call('begin', [{
        'id': id, 'mime': mime, 'size': size,
        'kind': widget.isVideo ? 'captured_video' : 'captured_image',
        'text': '',
      }])) {
        throw StateError('Enable Connect device input on the website and update Mainchatbar first.');
      }
      var index = 0;
      var sent = 0;
      await for (final chunk in widget.file.openRead()) {
        if (!mounted || !await _call('append', [id, index++, base64Encode(chunk)])) {
          throw StateError('Transfer interrupted. Please retry.');
        }
        sent += chunk.length;
        final percent = (100*sent/size).floor();
        if (mounted) setState(() => _status = 'Attaching $percent%…');
      }
      if (!mounted || !await _call('finish', [id])) throw StateError('Media was not added to the composer.');
      if (mounted) setState(() { _queued = true; _status = 'Attached. Review preview and press red Send for KRISHNA reply.'; });
    } catch (e) {
      if (mounted) {
        try { await _call('abort', []); } catch (_) {}
        if (mounted) setState(() => _status = e is StateError ? e.message.toString() : 'Transfer failed. Local file preserved.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('KRISHNA • Glass Media'), actions: [
      IconButton(onPressed: _busy ? null : () => _controller.loadRequest(Uri.parse('https://www.ebolascan.online/')),
        icon: const Icon(Icons.account_circle_outlined), tooltip: 'Open account sign-in'),
      IconButton(onPressed: _busy ? null : () => _controller.loadRequest(_entry),
        icon: const Icon(Icons.refresh), tooltip: 'Open Mainchatbar'),
    ]),
    body: Column(children: [
      Padding(padding: const EdgeInsets.all(10), child: Text(_status)),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: FilledButton.icon(
        onPressed: _busy || !_ready || _queued ? null : _attach,
        icon: const Icon(Icons.cloud_upload_outlined),
        label: Text(_busy ? 'Attaching…' : _queued ? 'Attached' : 'Attach selected glass media'),
      )),
      Expanded(child: WebViewWidget(controller: _controller)),
    ]),
  );
}
