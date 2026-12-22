import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class EbolaGlassFloatingWorkspace extends StatefulWidget {
  const EbolaGlassFloatingWorkspace({super.key, required this.enabled,
    required this.saveAllowed, required this.ownerCode, required this.child,
    required this.onNotice});
  final bool enabled, saveAllowed;
  final String? ownerCode;
  final Widget child;
  final ValueChanged<String> onNotice;
  @override
  State<EbolaGlassFloatingWorkspace> createState() => EbolaGlassFloatingWorkspaceState();
}

class EbolaGlassFloatingWorkspaceState extends State<EbolaGlassFloatingWorkspace> {
  WebViewController? _web;
  bool _ready = false, _failed = false, _mini = false, _expanded = false;
  double _height = 230;
  Offset? _position;
  int _generation = 0;
  Future<void> _tail = Future<void>.value();
  final Set<String> _attempted = {};
  bool get _allowed => mounted && widget.enabled && widget.saveAllowed &&
      ModalRoute.of(context)?.isCurrent != false;
  bool _same(int generation) => mounted && generation == _generation && widget.enabled;

  @override
  void initState() { super.initState(); if (widget.enabled) _start(); }
  @override
  void didUpdateWidget(covariant EbolaGlassFloatingWorkspace old) {
    super.didUpdateWidget(old);
    if (old.ownerCode != widget.ownerCode) _attempted.clear();
    if (old.ownerCode != widget.ownerCode || old.enabled != widget.enabled) {
      final previous = _web;
      if (previous != null) {
        unawaited(previous.runJavaScript('window.AIONGlassNativeV11?.consent(null,false)').catchError((Object _) {}));
      }
      _generation++; _web = null; _ready = false; _expanded = false;
      if (widget.enabled) _start();
    } else if (old.saveAllowed != widget.saveAllowed && _ready) {
      unawaited(_consent());
    }
  }

  Future<String> _run(WebViewController web, String expression) async {
    final result = await web.runJavaScriptReturningResult(expression);
    var value = result.toString();
    if (value.startsWith('"')) {
      try { value = jsonDecode(value).toString(); } catch (_) {}
    }
    return value;
  }

  Future<void> _consent() async {
    final web = _web;
    if (web == null) return;
    try { await _run(web, 'window.AIONGlassNativeV11?.consent(${jsonEncode(widget.ownerCode)}, ${_allowed}) ?? false'); }
    catch (_) {}
  }

  void _start() {
    final generation = ++_generation;
    _ready = false; _failed = false; _mini = false; _expanded = false;
    _position = null; _height = 230;
    final owner = widget.ownerCode;
    if (owner == null || owner.isEmpty) { _failed = true; return; }
    final web = WebViewController();
    _web = web;
    unawaited(() async {
      try {
        await web.setJavaScriptMode(JavaScriptMode.unrestricted);
        await web.setBackgroundColor(Colors.transparent);
        await web.addJavaScriptChannel('EbolaGlassLayout', onMessageReceived: (message) {
          if (!_same(generation)) return;
          try {
            final data = jsonDecode(message.message) as Map;
            if (data['type'] == 'layout') {
              final h = data['height'];
              if (h is! num || !h.isFinite) return;
              setState(() { _height = h.toDouble().clamp(80.0, 600.0).toDouble();
                _mini = data['mini'] == true; _expanded = data['expanded'] == true; });
            }
          } catch (_) {}
        });
        await web.setNavigationDelegate(NavigationDelegate(
          onNavigationRequest: (request) {
            if (request.url == 'about:blank' && !request.isMainFrame) return NavigationDecision.navigate;
            final uri = Uri.tryParse(request.url);
            if (uri == null || uri.scheme != 'https' ||
                !['ebolascan.online','www.ebolascan.online'].contains(uri.host) ||
                uri.userInfo.isNotEmpty || uri.port != 443) return NavigationDecision.prevent;
            if (request.isMainFrame && (uri.path != '/dashboard.php' ||
                uri.queryParameters['ebola_glass_embed'] != '1')) {
              if (_same(generation)) setState(() { _ready = false; _failed = true; });
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageFinished: (_) async {
            if (!_same(generation)) return;
            try {
              final result = await _run(web, 'window.AIONGlassNativeV11?.ready(${jsonEncode(owner)}) ?? false');
              if (!_same(generation)) return;
              setState(() { _ready = result == 'true'; _failed = !_ready; });
              if (_ready) await _consent();
            } catch (_) {
              if (_same(generation)) setState(() => _failed = true);
            }
          },
        ));
        if (!_same(generation)) return;
        await web.loadRequest(Uri.https('ebolascan.online','/dashboard.php',{'ebola_glass_embed':'1'}));
        await Future<void>.delayed(const Duration(seconds: 35));
        if (_same(generation) && !_ready) setState(() => _failed = true);
      } catch (_) {
        if (_same(generation)) setState(() => _failed = true);
      }
    }());
  }

  // Serialize native transfers. No automatic retry after an ambiguous result.
  void enqueue(File file) {
    if (!_allowed || !_attempted.add(file.path)) return;
    final generation = _generation;
    _tail = _tail.then((_) async {
      if (!_same(generation) || !_allowed) return;
      try { await _transfer(file, generation); }
      catch (_) {
        if (_same(generation)) widget.onNotice('Secure save not confirmed. Inspect Secure Gallery before resending.');
      }
    });
  }

  Future<void> _transfer(File file, int generation) async {
    for (int i = 0; i < 60 && !_ready && !_failed && _same(generation) && _allowed; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    final web = _web;
    if (!_ready || web == null || !_allowed || !_same(generation)) {
      if (_same(generation)) widget.onNotice('Media stays local. Secure workspace unavailable.');
      return;
    }
    final ext = file.path.split('.').last.toLowerCase();
    const types = {'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png',
      'webp':'image/webp','mp4':'video/mp4','webm':'video/webm'};
    final mime = types[ext];
    final size = await file.length();
    if (!_same(generation) || !_allowed) return;
    if (mime == null || size <= 0 || size > 32 * 1024 * 1024) {
      widget.onNotice('Media stays local: unsupported format or exceeds 32 MB transfer limit.');
      return;
    }
    final rng = Random.secure();
    final id = List.generate(24, (_) => rng.nextInt(16).toRadixString(16)).join();
    final name = 'glass_${DateTime.now().millisecondsSinceEpoch}_$id.$ext';
    bool valid() => _same(generation) && _allowed;
    if (!valid()) return;
    await _consent();
    final args = [id, name, mime, size, widget.ownerCode].map(jsonEncode).join(',');
    if (await _run(web, 'window.AIONGlassNativeV11.begin($args)') != 'true') {
      widget.onNotice('Secure workspace busy or authorization unavailable. Media stays local.');
      return;
    }
    bool finished = false;
    try {
      int index = 0;
      final handle = await file.open();
      try {
        int offset = 0;
        while (offset < size) {
          if (!valid()) return;
          final bytes = await handle.read(min(48 * 1024, size - offset));
          if (bytes.isEmpty) throw StateError('File changed');
          final accepted = await _run(web, 'window.AIONGlassNativeV11.append("$id",$index,"${base64Encode(bytes)}")');
          if (accepted != 'true') throw StateError('Transfer rejected');
          offset += bytes.length; index++;
        }
      } finally { await handle.close(); }
      if (!valid()) return;
      finished = await _run(web, 'window.AIONGlassNativeV11.finish("$id")') == 'true';
      if (!finished) throw StateError('Finalize rejected');
      widget.onNotice('Saving to existing encrypted Vault…');
      for (int i = 0; i < 900 && _same(generation); i++) {
        await Future<void>.delayed(const Duration(seconds:1));
        if (!_same(generation)) return;
        final state = await _run(web, 'window.AIONGlassNativeV11.status("$id")');
        if (state == 'pending') continue;
        widget.onNotice(state == 'saved_attached' ? 'Encrypted Vault save verified; attached to Mainchatbar. Send only when ready.'
          : state == 'saved' ? 'Encrypted Vault save verified. Open Secure Gallery.'
          : state == 'duplicate' ? 'Already received in this workspace session. Check Secure Gallery.'
          : 'Secure save not confirmed. Check Secure Gallery before resending.');
        return;
      }
      if (_same(generation)) widget.onNotice('Save result unknown. Check Secure Gallery before resending.');
    } finally {
      if (!finished && _same(generation)) {
        try { await _run(web, 'window.AIONGlassNativeV11.abort("$id")'); } catch (_) {}
      }
    }
  }

  @override
  void dispose() { _generation++; super.dispose(); }
  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || _web == null) return widget.child;
    return LayoutBuilder(builder: (context, box) {
      final w = min(box.maxWidth, _expanded ? box.maxWidth : (_mini ? 105.0 : max(0.0, box.maxWidth - 16)));
      final h = min(box.maxHeight, _expanded ? box.maxHeight : (_failed ? 75.0 : _height + 35));
      final p = _position ?? Offset(8, max(0.0, box.maxHeight - h - 12));
      final left = _expanded ? 0.0 : p.dx.clamp(0.0,max(0.0,box.maxWidth-w)).toDouble();
      final top = _expanded ? 0.0 : p.dy.clamp(0.0,max(0.0,box.maxHeight-h)).toDouble();
      return Stack(children: [Positioned.fill(child: widget.child),
        Positioned(left:left,top:top,width:w,height:h,child: Material(
          color: _ready ? Colors.transparent : Colors.white,
          child: Column(children: [
            SizedBox(height:35,child: Row(children: [
              Expanded(child: GestureDetector(behavior:HitTestBehavior.opaque,
                onPanUpdate: _expanded ? null : (d) => setState(() => _position = Offset(left,top)+d.delta),
                child: const Center(child: Icon(Icons.drag_handle,color:Color(0xFFD00029))))),
              if (_expanded) IconButton(padding:EdgeInsets.zero,tooltip:'Close workspace',
                onPressed: () async { try { await _run(_web!, 'window.AIONGlassNativeV11.collapse()'); } catch (_) {} },
                icon:const Icon(Icons.close)),
              if (_failed) TextButton(onPressed:()=>setState(_start), child:const Text('Retry')),
            ])),
            if (!_failed) Expanded(child: Stack(children:[
              Positioned.fill(child: Opacity(opacity:_ready ? 1 : 0, child:WebViewWidget(controller:_web!))),
              if (!_ready) const Center(child:Text('Opening Mainchatbar…')),
            ])),
            if (_failed) const Expanded(child:Center(child:Text('Check session / server update',style:TextStyle(fontSize:11)))),
          ]))),
      ]);
    });
  }
}
