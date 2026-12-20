import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'ebola_spatial_bridge.dart';

enum EbolaSpatialDestination { studio, classroom, marketplace }

Uri ebolaSpatialUri(EbolaSpatialDestination destination) {
  const host = 'ebolascan.online';
  switch (destination) {
    case EbolaSpatialDestination.studio:
      return Uri.https(host, '/3dworkspace.php');
    case EbolaSpatialDestination.classroom:
      return Uri.https(host, '/xreducation.php');
    case EbolaSpatialDestination.marketplace:
      return Uri.https(host, '/arvrmarketplace.php');
  }
}

/// Use the full browser for XR. Browser cookies are never copied from the app.
Future<void> openEbolaSpatialBrowser(BuildContext context,
    EbolaSpatialDestination destination) async {
  try {
    if (await launchUrl(ebolaSpatialUri(destination),
        mode: LaunchMode.externalApplication)) return;
  } catch (_) {}
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Browser unavailable. Open ebolascan.online in Chrome.')));
  }
}

/// Select a captured photo locally. All provider approval, billing and storage
/// remain under the existing workspace; this screen cannot submit a paid job.
class EbolaGlassSpatialStudio extends StatefulWidget {
  const EbolaGlassSpatialStudio({super.key, required this.photo,
    required this.ownerCode});
  final File photo;
  final String ownerCode;

  @override
  State<EbolaGlassSpatialStudio> createState() => _EbolaGlassSpatialStudioState();
}

class _EbolaGlassSpatialStudioState extends State<EbolaGlassSpatialStudio>
    with WidgetsBindingObserver {
  static const _maxBytes = 6 * 1024 * 1024;
  static const _chunkBytes = 48 * 1024;
  late final WebViewController _controller;
  bool _busy = false, _ready = false, _attached = false, _foreground = true;
  int _epoch = 0;
  String? _transferId;
  String _status = 'Sign in if needed. Check the account, then use this Glass photo.';

  Uri get _entry => ebolaSpatialUri(EbolaSpatialDestination.studio);
  bool _owned(Uri? u) => u != null && u.scheme == 'https' &&
      const ['ebolascan.online', 'www.ebolascan.online'].contains(u.host) &&
      u.userInfo.isEmpty && u.port == 443;
  bool _workspace(Uri? u) => _owned(u) && u!.path == '/3dworkspace.php';
  bool _active(int epoch) => mounted && _foreground && _epoch == epoch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) => !request.isMainFrame ||
            _owned(Uri.tryParse(request.url))
            ? NavigationDecision.navigate : NavigationDecision.prevent,
        onPageStarted: (_) {
          _epoch++;
          if (mounted) setState(() { _ready = false; _attached = false; });
        },
        onPageFinished: (url) {
          if (mounted) setState(() { _ready = _workspace(Uri.tryParse(url)); });
        },
        onWebResourceError: (error) {
          if (mounted && error.isForMainFrame == true) {
            _epoch++;
            setState(() { _ready = false; _status = 'Website could not load. Check your connection.'; });
          }
        },
      ))
      ..loadRequest(_entry);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _epoch++;
      final id = _transferId;
      if (id != null) { _discard(id); }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String? _mime() {
    final path = widget.photo.path.toLowerCase();
    if (path.endsWith('.jpg') || path.endsWith('.jpeg')) return 'image/jpeg';
    if (path.endsWith('.png')) return 'image/png';
    if (path.endsWith('.webp')) return 'image/webp';
    return null;
  }

  Future<bool> _call(String method, List<Object> args, int epoch) async {
    if (!_active(epoch)) return false;
    final url = await _controller.currentUrl();
    if (!_active(epoch) || !_workspace(Uri.tryParse(url ?? ''))) return false;
    final script = '$ebolaSpatialSelectionScript(${jsonEncode(method)},${jsonEncode(args)})';
    final value = await _controller.runJavaScriptReturningResult(script);
    return _active(epoch) && (value == true || value.toString() == 'true');
  }

  Future<void> _discard(String id) async {
    try {
      final url = await _controller.currentUrl();
      if (!_workspace(Uri.tryParse(url ?? ''))) return;
      await _controller.runJavaScriptReturningResult(
        '$ebolaSpatialSelectionScript("abort",${jsonEncode([widget.ownerCode, id])})');
    } catch (_) {}
  }

  Future<void> _attach() async {
    if (_busy || !_ready || _attached || !_foreground) return;
    final epoch = _epoch;
    final id = 'spatial_${DateTime.now().microsecondsSinceEpoch}';
    _transferId = id;
    setState(() { _busy = true; _status = 'Checking local photo and workspace…'; });
    RandomAccessFile? handle;
    try {
      final size = await widget.photo.length();
      final mime = _mime();
      if (mime == null || size < 1 || size > _maxBytes) {
        throw StateError('Select a JPEG, PNG or WebP photo up to 6 MiB.');
      }
      final args = <Object>[widget.ownerCode, id];
      if (!await _call('begin', [...args, mime, size], epoch)) {
        throw StateError('Open an empty Simple Mode project in the same member account. Check pending requests first.');
      }
      final reader = await widget.photo.open();
      handle = reader;
      var sent = 0;
      var seq = 0;
      while (sent < size) {
        if (!_active(epoch)) throw StateError('Selection interrupted. Check your project before retrying.');
        final remaining = size - sent;
        final chunk = await reader.read(remaining < _chunkBytes ? remaining : _chunkBytes);
        if (chunk.isEmpty || !await _call('append', [...args, seq++, base64Encode(chunk)], epoch)) {
          throw StateError('Local selection interrupted. No automatic generation.');
        }
        sent += chunk.length;
        if (_active(epoch)) setState(() => _status = 'Preparing local preview… ${100*sent~/size}%');
      }
      if (await widget.photo.length() != size ||
          !await _call('finish', args, epoch)) {
        throw StateError('Photo selection not confirmed. Check the project before retrying.');
      }
      if (_active(epoch)) setState(() {
        _attached = true;
        _status = 'Photo selected. Review preparation, quote and choose 3D, image or 360° video below.';
      });
    } catch (error) {
      await _discard(id);
      if (mounted) setState(() => _status = error is StateError ?
          error.message.toString() : 'Unable to prepare photo. Original remains on your phone.');
    } finally {
      try { await handle?.close(); } catch (_) {}
      _transferId = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Glass to 3D'), actions: [
      IconButton(tooltip: 'Open workspace after login', icon: const Icon(Icons.refresh),
        onPressed: _busy ? null : () => _controller.loadRequest(_entry)),
    ]),
    body: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Text(_status, textAlign: TextAlign.center)),
      Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: FilledButton.icon(
          onPressed: _busy || !_ready || _attached ? null : _attach,
          icon: const Icon(Icons.view_in_ar),
          label: Text(_busy ? 'Preparing…' : _attached ? 'Photo selected' : 'USE GLASS PHOTO'))),
      if (_busy) const LinearProgressIndicator(),
      Expanded(child: WebViewWidget(controller: _controller)),
    ]),
  );
}
