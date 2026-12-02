import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Transfers a real local glasses file into the authenticated, same-origin
/// Mainchatbar attachment queue. The user reviews and sends it to Krishna.
class EbolaKrishnaMediaSend extends StatefulWidget {
  const EbolaKrishnaMediaSend({super.key, required this.file, required this.isVideo, this.voicePrompt, this.voiceLocale});
  final File? file;
  final String? voicePrompt;
  final String? voiceLocale;
  final bool isVideo;
  @override
  State<EbolaKrishnaMediaSend> createState() => _EbolaKrishnaMediaSendState();
}

class _EbolaKrishnaMediaSendState extends State<EbolaKrishnaMediaSend> with WidgetsBindingObserver {
  static const int maxBytes = 32 * 1024 * 1024;
  static final Uri _entry = Uri.parse('https://www.ebolascan.online/mainchatbar.php');
  late final WebViewController _controller;
  bool _busy = false;
  bool _foreground = true;
  bool _attempted = false;
  String? _voiceId;
  final FlutterTts _tts = FlutterTts();
  bool get _voice => widget.voicePrompt != null;
  bool get _active => mounted && _foreground;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _attempted = true;
      _tts.stop();
    }
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tts.stop();
    super.dispose();
  }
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
    WidgetsBinding.instance.addObserver(this);
    if (_voice) _status = 'Explicit voice request • sign in if needed; sending uses normal credits.';
    _controller = WebViewController()
      ..addJavaScriptChannel('AionNativeReply', onMessageReceived: (message) async {
        if (!_active || !_voice || !_composer(Uri.tryParse(await _controller.currentUrl() ?? ''))) return;
        try {
          final data = jsonDecode(message.message) as Map<String, dynamic>;
          if (data['id'] != _voiceId || _voiceId == null || !_active) return;
          _voiceId = null;
          final reply = data['reply'] as String;
          final language = (data['language'] as String).replaceAll('_', '-');
          if (reply.isEmpty || language.isEmpty) return;
          if (mounted) setState(() => _status = reply);
          if (await _tts.isLanguageAvailable(language) != true || !_active) return;
          final ok = await _tts.setLanguage(language);
          if ((ok == true || ok == 1) && _active) await _tts.speak(reply);
        } catch (_) { /* Text remains on the website if speech is unavailable. */ }
      })
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (n) => !n.isMainFrame || _owned(Uri.tryParse(n.url))
            ? NavigationDecision.navigate : NavigationDecision.prevent,
        onPageStarted: (_) { if (mounted) setState(() { _ready = false; _queued = false; }); },
        onPageFinished: (url) {
          if (!mounted) return;
          setState(() { _ready = _composer(Uri.tryParse(url)); });
          if (_voice && _ready && !_attempted && _active) _attach();
        },
        onWebResourceError: (e) { if (mounted && e.isForMainFrame == true) setState(() => _status = 'Website connection failed.'); },
      ))
      ..loadRequest(_entry);
  }

  Future<bool> _call(String name, List<Object> args) async {
    if (!_active) return false;
    final url = await _controller.currentUrl();
    if (!_active || !_composer(Uri.tryParse(url ?? ''))) return false;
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
    final path = widget.file?.path.toLowerCase() ?? '';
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
    if (_busy || !_ready || _queued || !_active || (_voice && _attempted)) return;
    if (_voice) _attempted = true;
    setState(() { _busy = true; _status = 'Checking selected media…'; });
    try {
      final id = 'glass_' + DateTime.now().microsecondsSinceEpoch.toString() + '_' + Random.secure().nextInt(1<<30).toString();
      if (_voice) {
        // This request was explicitly opted into in the app. Never submit
        // manually selected attachments or overwrite a web draft.
        if (!await _call('voiceReady', [])) throw StateError('Sign in and update Mainchatbar; existing drafts must be empty.');
        _voiceId = id;
        if (widget.file == null) {
          if (!await _call('submitVoice', [id, widget.voicePrompt!, widget.voiceLocale ?? '', false])) throw StateError('Voice request not accepted; nothing automatically retried.');
          if (mounted) setState(() { _queued = true; _status = 'Voice request submitted • waiting for KRISHNA'; });
          return;
        }
      }
      final file = widget.file!;
      final size = await file.length();
      final mime = _mime();
      if (mime == null || size < 1 || size > maxBytes) {
        throw StateError('Unsupported media or exceeds 32 MB; use the website attachment picker.');
      }

      if (!await _call('begin', [{
        'id': id, 'mime': mime, 'size': size,
        'kind': widget.isVideo ? 'captured_video' : 'captured_image',
        'text': '', 'voice': _voice,
      }])) {
        throw StateError('Enable Connect device input on the website and update Mainchatbar first.');
      }
      var index = 0;
      var sent = 0;
      await for (final chunk in file.openRead()) {
        if (!mounted || !await _call('append', [id, index++, base64Encode(chunk)])) {
          throw StateError('Transfer interrupted. Please retry.');
        }
        sent += chunk.length;
        final percent = (100*sent/size).floor();
        if (mounted) setState(() => _status = 'Attaching $percent%…');
      }
      if (!mounted || !await _call('finish', [id])) throw StateError('Media was not added to the composer.');
      if (_voice) {
        if (!await _call('submitVoice', [id, widget.voicePrompt!, widget.voiceLocale ?? '', true])) throw StateError('Photo retained for review; auto-send not accepted.');
        if (mounted) setState(() { _queued = true; _status = 'Requested photo submitted • waiting for KRISHNA'; });
      } else if (mounted) setState(() { _queued = true; _status = 'Attached. Review preview and press red Send for KRISHNA reply.'; });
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
      Padding(padding: const EdgeInsets.all(10), child: Text(_status, maxLines: 4, overflow: TextOverflow.ellipsis)),
      if (!_voice) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: FilledButton.icon(
        onPressed: _busy || !_ready || _queued ? null : _attach,
        icon: const Icon(Icons.cloud_upload_outlined),
        label: Text(_busy ? 'Attaching…' : _queued ? 'Attached' : 'Attach selected glass media'),
      )),
      Expanded(child: WebViewWidget(controller: _controller)),
    ]),
  );
}
