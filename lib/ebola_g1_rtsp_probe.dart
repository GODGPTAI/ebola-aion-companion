// Local-only G1 diagnostic. A URL or RTSP handshake is NOT proof of decoded video.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:moyoung_glasses_ble_plugin/moyoung_glasses_ble.dart';
import 'package:url_launcher/url_launcher.dart';

/// Accept only numeric, private IPv4 addresses supplied by the connected glass.
/// Never connect to arbitrary Internet hosts or send stream URLs to the server.
Uri? ebolaPrivateRtspUri(String raw) {
  if (raw.length > 2048 || raw.contains('\r') || raw.contains('\n')) return null;
  final u = Uri.tryParse(raw.trim());
  if (u == null || u.scheme.toLowerCase() != 'rtsp' || !u.hasAuthority ||
      u.host.isEmpty || u.hasFragment) return null;
  final ip = InternetAddress.tryParse(u.host);
  if (ip == null || ip.type != InternetAddressType.IPv4) return null;
  final b = ip.rawAddress;
  if (!(b[0] == 10 || (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
      (b[0] == 192 && b[1] == 168) || (b[0] == 169 && b[1] == 254))) return null;
  final port = u.hasPort ? u.port : 554;
  if (port < 1 || port > 65535) return null;
  return u;
}

class EbolaG1RtspProbe extends StatefulWidget {
  const EbolaG1RtspProbe({super.key, required this.device, required this.allowed});
  final MoYoungGlassesBle device;
  final bool Function() allowed;
  @override
  State<EbolaG1RtspProbe> createState() => _EbolaG1RtspProbeState();
}

class _EbolaG1RtspProbeState extends State<EbolaG1RtspProbe> {
  StreamSubscription<String>? _urlSub;
  Timer? _sessionTimer;
  Timer? _connectionTimer;
  Uri? _uri;
  bool _active = false, _busy = false, _stopRequested = false, _disposeStarted = false;
  bool _urlEvent = false, _localUrl = false, _wifiRequest = false;
  bool _sdpVideo = false;
  bool _observed = false;
  String _status = 'Not started. Only start in a private location.';
  static const _limit = Duration(minutes: 3);
  void _say(String status) {
    if (mounted && !_disposeStarted) setState(() => _status = status);
  }

  Future<void> _start() async {
    if (_active || _busy || !widget.allowed()) return;
    try {
      if (!await widget.device.isWifiRadioEnabled().timeout(const Duration(seconds: 8))) {
        _say('Enable phone Wi-Fi before starting.');
        return;
      }
    } catch (_) {
      _say('Unable to check Wi-Fi. Check device permissions.');
      return;
    }
    if (!mounted || !widget.allowed() || _active || _busy) return;
    setState(() {
      _active = true; _busy = true; _stopRequested = false;
      _uri = null; _urlEvent = false; _localUrl = false; _wifiRequest = false;
      _sdpVideo = false; _observed = false;
      _status = 'Requesting OEM Wi-Fi live mode (type 3)…';
    });
    // Register listener BEFORE issuing enableWifi.
    _urlSub = widget.device.liveUrlEveStm.listen((raw) {
      if (!mounted || !_active || _stopRequested || !widget.allowed()) return;
      final safe = ebolaPrivateRtspUri(raw);
      setState(() {
        _urlEvent = true;
        _uri = safe;
        _localUrl = safe != null;
        _status = safe == null
            ? 'URL event received, but not a permitted private RTSP address. No connection made.'
            : 'Private RTSP URL received. Join glass Wi-Fi and test the stream.';
      });
    }, onError: (Object error) => _say('SDK live URL event error: ${error.runtimeType}'));
    _sessionTimer = Timer(_limit, () => unawaited(_stop('Test time limit reached.')));
    _connectionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!widget.allowed()) unawaited(_stop('Glass disconnected or permission ended.'));
    });
    try {
      await widget.device.enableWifi(wifiType: 3).timeout(const Duration(seconds: 25));
      if (!_urlEvent && !_stopRequested) {
        _say('Live mode requested. Wait for URL or tap Join glass Wi-Fi.');
      }
    } catch (error) {
      _say('Live-mode command failed: ${error.runtimeType}. Stop and retry.');
      _stopRequested = true;
    } finally {
      if (mounted && !_disposeStarted) setState(() => _busy = false);
      if (_stopRequested) await _stop('Live mode interrupted.');
    }
  }

  Future<void> _join() async {
    if (!_active || _busy || _stopRequested || !widget.allowed()) return;
    setState(() { _busy = true; _status = 'Requesting glass Wi-Fi connection…'; });
    try {
      await widget.device.connectToDeviceWifi().timeout(const Duration(seconds: 35));
      if (mounted && !_disposeStarted && _active && !_stopRequested) setState(() {
        _wifiRequest = true;
        _status = 'Wi-Fi join command returned. Test RTSP; join result alone is not proof.';
      });
    } catch (error) {
      _say('Wi-Fi join failed: ${error.runtimeType}. Check phone permissions and glass Wi-Fi.');
    } finally {
      if (mounted && !_disposeStarted) setState(() => _busy = false);
      if (_stopRequested) await _stop('Test interrupted.');
    }
  }

  Future<void> _describe() async {
    final uri = _uri;
    if (uri == null || !_active || _busy || _stopRequested || !widget.allowed()) return;
    setState(() { _busy = true; _status = 'Checking RTSP response and video track…'; });
    Socket? socket;
    StreamSubscription<List<int>>? sub;
    try {
      // No passwords are logged or sent to an unverified endpoint.
      // DESCRIBE discloses no user credentials; authenticated streams may need VLC.
      final target = uri.replace(userInfo: '');
      socket = await Socket.connect(uri.host, uri.hasPort ? uri.port : 554,
          timeout: const Duration(seconds: 6));
      final response = Completer<String>();
      final bytes = <int>[];
      sub = socket.listen((chunk) {
        if (response.isCompleted) return;
        bytes.addAll(chunk);
        if (bytes.length > 65536) {
          response.completeError(StateError('Response too large')); return;
        }
        final text = utf8.decode(bytes, allowMalformed: true);
        final end = text.indexOf('\r\n\r\n');
        if (end < 0) return;
        final header = text.substring(0, end);
        final length = RegExp(r'^Content-Length:\s*(\d+)', multiLine: true, caseSensitive: false).firstMatch(header);
        final expected = int.tryParse(length?.group(1) ?? '') ?? 0;
        final bodyBytes = bytes.length - (end + 4);
        if (bodyBytes >= expected) response.complete(text);
      }, onError: (Object error) {
        if (!response.isCompleted) response.completeError(error);
      }, onDone: () {
        if (!response.isCompleted) response.complete(utf8.decode(bytes, allowMalformed: true));
      });
      socket.write('DESCRIBE $target RTSP/1.0\r\nCSeq: 1\r\nAccept: application/sdp\r\n\r\n');
      final results = await Future.wait<Object?>([
        response.future.timeout(const Duration(seconds: 8)),
        socket.flush().timeout(const Duration(seconds: 8)).then<Object?>((_) => null),
      ], eagerError: true);
      final text = results.first as String;
      final valid = RegExp(r'^RTSP/1\.[01] 200\b').hasMatch(text);
      final video = valid && RegExp(r'^m=video\s', multiLine: true).hasMatch(text);
      if (mounted && !_disposeStarted && !_stopRequested) setState(() {
        _sdpVideo = video;
        _status = video ? 'RTSP video track detected. Open VLC to confirm moving camera frames.'
          : RegExp(r'^RTSP/1\.[01] 401\b').hasMatch(text)
          ? 'RTSP server requires authorization. Try the supplied URL in VLC locally.'
          : 'No confirmed RTSP video track. Try Join Wi-Fi or check firmware support.';
      });
    } catch (error) {
      _say('RTSP test did not confirm a video track: ${error.runtimeType}.');
    } finally {
      await sub?.cancel();
      socket?.destroy();
      if (mounted && !_disposeStarted) setState(() => _busy = false);
      if (_stopRequested) await _stop('Test interrupted.');
    }
  }

  Future<void> _openPlayer() async {
    final uri = _uri;
    if (uri == null || !_active || _busy || _stopRequested || !widget.allowed()) return;
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      _say(opened ? 'Player opened. Return here and confirm ONLY if live moving video is visible.'
          : 'No RTSP player opened. Use Copy private URL and open it in VLC manually.');
    } catch (_) {
      _say('External player unavailable. Install an RTSP-capable player (e.g. VLC), then copy the private URL.');
    }
  }
  Future<void> _copyUrl() async {
    if (_uri == null || !_active || _busy || _stopRequested || !widget.allowed()) return;
    await Clipboard.setData(ClipboardData(text: _uri.toString()));
    _say('Private URL copied locally. Paste in VLC Network Stream. Do not share it.');
  }

  Future<void> _stop(String reason) async {
    if (!_active) return;
    _stopRequested = true;
    _sessionTimer?.cancel();
    _connectionTimer?.cancel();
    if (_busy) {
      _say('Stop requested. Waiting for the current bounded operation.');
      return;
    }
    if (mounted && !_disposeStarted) setState(() => _busy = true);
    var stopped = true;
    try { await _urlSub?.cancel(); } catch (_) {}
    _urlSub = null;
    try {
      await widget.device.stopLive().timeout(const Duration(seconds: 8));
    } catch (_) { stopped = false; }
    try {
      await widget.device.disableWifi().timeout(const Duration(seconds: 8));
    } catch (_) { stopped = false; }
    if (mounted && !_disposeStarted) setState(() {
      _active = false; _busy = false; _uri = null;
      _status = stopped ? '$reason Stop commands returned. Check camera indicator.'
        : '$reason Stop not confirmed. Power off the glasses before leaving.';
    });
  }

  @override
  void dispose() {
    _disposeStarted = true;
    _sessionTimer?.cancel(); _connectionTimer?.cancel();
    unawaited(_urlSub?.cancel() ?? Future<void>.value());
    if (_active) {
      unawaited(widget.device.stopLive().timeout(const Duration(seconds: 8))
          .catchError((Object _) {}).whenComplete(() =>
          widget.device.disableWifi().timeout(const Duration(seconds: 8)).catchError((Object _) {})));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final available = _active && !_busy && !_stopRequested;
    return PopScope(
      canPop: !_active && !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('G1 · Live camera test')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Local diagnostics only. No image upload, AI charge, firmware update or recording. '
              'Viewing in a local player may keep the glass live for up to 3 minutes; stop explicitly.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: !_active && !_busy && widget.allowed() ? _start : null,
              child: const Text('START LIVE CAMERA TEST')),
          OutlinedButton(onPressed: available ? _join : null, child: const Text('Join glass Wi-Fi')),
          OutlinedButton(onPressed: available && _uri != null ? _describe : null,
              child: const Text('Test RTSP video track')),
          FilledButton(onPressed: available && _uri != null ? _openPlayer : null,
              child: const Text('Open live stream in VLC / player')),
          OutlinedButton(onPressed: available && _uri != null ? _copyUrl : null,
              child: const Text('Copy private RTSP URL')),
          OutlinedButton(onPressed: _active ? () => _stop('User stopped test.') : null,
              child: const Text('STOP LIVE CAMERA')),
          const Divider(),
          Text('SDK URL event: ${_urlEvent ? "RECEIVED" : "NOT RECEIVED"}'),
          Text('Private RTSP URL: ${_localUrl ? "VALIDATED" : "NOT VALIDATED"}'),
          Text('Wi-Fi join command: ${_wifiRequest ? "RETURNED" : "NOT RETURNED"}'),
          Text('RTSP SDP video track: ${_sdpVideo ? "DETECTED" : "NOT VERIFIED"}'),
          CheckboxListTile(
            value: _observed,
            onChanged: available && _uri != null ? (v) => setState(() => _observed = v == true) : null,
            title: const Text('I saw moving live camera video in the player'),
          ),
          Text('Camera video: ${_observed ? "USER OBSERVED" : "NOT VERIFIED"}'),
          const SizedBox(height: 16),
          Text(_status, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('For proof, move a non-sensitive object in front of the glasses and verify the picture changes without taking a photo. Screenshot this status, not the private URL.'),
        ]),
      ),
    );
  }
}
