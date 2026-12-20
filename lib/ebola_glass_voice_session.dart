// V07: one explicitly authorized conversation through the existing dashboard.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:webview_flutter/webview_flutter.dart';

class EbolaGlassVoiceSession {
  EbolaGlassVoiceSession(this.owner);
  final String owner;
  WebViewController? _web;
  int _generation = 0;
  bool _closed = false;
  bool get closed => _closed;
  void bind(WebViewController web) { if (!_closed) { _web = web; _generation++; } }
  void invalidate() { _web = null; _generation++; }
  void close() { _closed = true; invalidate(); }

  bool _dashboard(String? value) {
    final u = Uri.tryParse(value ?? '');
    return u != null && u.scheme == 'https' && u.port == 443 &&
        u.host == 'ebolascan.online' && u.userInfo.isEmpty && u.path == '/dashboard.php';
  }
  Future<dynamic> _call(String method, List<Object?> args) async {
    final web = _web;
    final generation = _generation;
    if (_closed || web == null || !_dashboard(await web.currentUrl())) {
      throw StateError('Dashboard unavailable');
    }
    if (_closed || generation != _generation) throw StateError('Page changed');
    final encoded = args.map(jsonEncode).join(',');
    final raw = await web.runJavaScriptReturningResult(
        'JSON.stringify(window.AIONNativeVoiceV3?.$method($encoded) ?? false)');
    if (_closed || generation != _generation || !_dashboard(await web.currentUrl())) {
      throw StateError('Page changed');
    }
    if (_closed || generation != _generation) throw StateError('Page changed');
    dynamic value = raw;
    for (var i=0; i<2 && value is String; i++) {
      try { value = jsonDecode(value); } catch (_) { break; }
    }
    return value;
  }
  Future<bool> _waitReady() async {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (!_closed && DateTime.now().isBefore(deadline)) {
      try { if (await _call('ready',[owner]) == true) return true; } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return false;
  }
  String _id() {
    final random = Random.secure();
    return 'glass_${List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2,'0')).join()}';
  }
  Future<bool> _attach(File photo, String id) async {
    final size = await photo.length();
    final ext = photo.path.split('.').last.toLowerCase();
    if (!['jpg','jpeg','png','webp'].contains(ext) || size<1 || size>25*1024*1024) return false;
    if (await _call('begin',[owner,id,{'name':'glass_photo.$ext','size':size}]) != true) return false;
    var index=0;
    final handle = await photo.open();
    try {
      for (var left=size; left>0;) {
        final bytes=await handle.read(min(left,48*1024));
        if (bytes.isEmpty || await _call('append',[owner,id,index++,base64Encode(bytes)]) != true) return false;
        left-=bytes.length;
      }
      return await _call('finish',[owner,id]) == true;
    } finally {
      await handle.close();
      try { await _call('abortTransfer',[owner,id]); } catch (_) {}
    }
  }

  Future<bool> attach(File file) async {
    if (!await _waitReady()) return false;
    return _attach(file,_id());
  }

  Future<Map<String,dynamic>> send(String text,String locale,{File? photo}) async {
    if (!await _waitReady()) return {'status':'not_ready'};
    final id=_id();
    if (photo!=null && !await _attach(photo,id)) return {'status':'attachment_failed'};
    if (_closed) return {'status':'unknown'};
    // Once submit is attempted never replay, even if the WebView response is lost.
    if (await _call('submit',[owner,id,text,locale]) != true) return {'status':'not_ready'};
    final deadline=DateTime.now().add(const Duration(minutes: 3));
    while (!_closed && DateTime.now().isBefore(deadline)) {
      final result=await _call('take',[owner,id]);
      if (result is Map) {
        final answer=Map<String,dynamic>.from(result);
        if (answer['status']!='pending') return answer;
      } else { break; }
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
    return {'status':'unknown'};
  }
}
