import 'ebola_gatt_inspector.dart';
import 'ebola_media_preview.dart'; // EBOLA_CAMERA_MEDIA_V1
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:permission_handler/permission_handler.dart';
// EBOLA AION - V03 integrated diagnostic build 2026-11-21.
// EBOLA AION - development-only hardware camera probe.
// UI branding is EBOLA AION. Third-party dependency identity must remain in
// technical/legal notices and package manifests as its licence requires.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'ebola_camera_transfer_guard.dart';
import 'package:flutter/material.dart';
import 'package:moyoung_glasses_ble_plugin/moyoung_glasses_ble.dart';
import 'package:moyoung_glasses_ble_plugin/impl/moyoung_glasses_contants.dart' as mg;
import 'ebola_glass_status.dart';

class EbolaAionCameraProbe extends StatefulWidget {
  const EbolaAionCameraProbe({super.key});
  @override
  State<EbolaAionCameraProbe> createState() => _EbolaAionCameraProbeState();
}

class _EbolaAionCameraProbeState extends State<EbolaAionCameraProbe> with WidgetsBindingObserver {
  final MoYoungGlassesBle _device = MoYoungGlassesBle();
  final List<String> _events = <String>[];
  final Map<String, String> _found = <String, String>{};
  // Unfiltered raw BLE observations for troubleshooting only; not OEM connect targets.
  final Map<String, String> _rawNearby = <String, String>{};
  // EBOLA independent BLE inspector: advertisement metadata only.
  // Does not connect to a raw device and does not copy third-party scanner code.
  final Map<String, String> _rawMetadata = <String, String>{};
  String _rawInspectorStatus = 'Not scanned';
  // OEM SDK discoveries are the only connectable candidates.
  // Raw BLE advertisements are observations, not verified SDK targets.
  final Map<String, String> _oemFound = <String, String>{};
  // EBOLA_V03_SCAN_EVIDENCE_V1: diagnostic counts are not connection proof.
  int _oemScanEvents = 0;
  String _oemScanAcceptance = 'Not requested';
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  String? _selected;
  bool _ready = false;
  bool _connected = false;
  bool _requestedV03 = false;
  bool _unverifiedSdkConnection = false;

  bool _isV03Name(String name) {
    final normalized = name.trim().toLowerCase().replaceAll(' ', '');
    return normalized == 'v03pro';
  }
  // EBOLA_V03_DEVICE_DASH_V1 - local diagnostic state, not OEM authentication.
  String _batteryReport = 'Not queried';
  String _lastBleCandidate = 'None detected';
  int _rawBleCount = 0;
  bool _busy = false;
  bool _cameraConsent = false;
  bool _showDiagnostics = false;
  String? _userNotice;
  int _galleryFilter = 0;
  // Imported photos remain local to the phone; no server upload.
  final List<File> _importedPhotos = <File>[];
  final List<File> _importedVideos = <File>[];
  String _mediaStatus = 'No photos imported yet';
  // EBOLA_V03_VOICE_VIDEO_V1: local UI state, NOT device capture acknowledgement.
  final SpeechToText _speech = SpeechToText();
  bool _voiceListening = false;
  bool _videoCommandSent = false;
  DateTime? _aiPhotoDeadline;
  int _imageEventsReceived = 0;
  int _actionResultsReceived = 0;
  String _connectionPhase = 'Not connected';
  String _signalReport = '-- dBm';
  String _scanPhase = 'Idle';
  StreamSubscription<BluetoothAdapterState>? _adapterWatch;
  bool _autoScanRequested = false;
  bool _rawScanCompleted = false;
  DateTime? _lastResumedScan;
  String _scanHint = 'Turn on both glasses and keep them close to your phone.';
  // The 100% bar represents DISCOVERY FINISHED, never connected/verified.


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Device discovery is read-only. Camera use still requires consent.
    _adapterWatch = FlutterBluePlus.adapterState.listen((state) {
      if (state == BluetoothAdapterState.on && !_autoScanRequested) {
        _autoScanRequested = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _autoDiscover();
        });
      } else if (state != BluetoothAdapterState.on) {
        _autoScanRequested = false;
        if (mounted) setState(() {
          _connectionPhase = 'Bluetooth off';
          _connected = false;
          ebolaGlassStatus.value = ebolaGlassStatus.value.copyWith(
            connected: false, connection: 'Bluetooth off', discoveryPercent: 0);

        });
      }
    }, onError: (Object error) => _log('Bluetooth monitor error: $error'));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted || _busy || _connected) return;
    final now = DateTime.now();
    if (_lastResumedScan != null &&
        now.difference(_lastResumedScan!) < const Duration(seconds: 35)) return;
    _lastResumedScan = now;
    // Rescan only when discovery has no usable candidate. Do not auto-connect.
    if (_found.isEmpty && _ready) {
      _log('APP RESUMED: retrying BLE discovery (no camera command)');
      _scan();
    }
  }

  Future<void> _autoDiscover() async {
    if (_busy) return;
    setState(() => _scanPhase = 'Initializing SDK');
    ebolaGlassStatus.value = ebolaGlassStatus.value.copyWith(
      phase: 'Initializing SDK', discoveryPercent: 10);
    if (!_ready) await _initialize();
    if (!mounted || !_ready) {
      if (mounted) setState(() => _scanPhase = 'SDK initialization failed');
      return;
    }
    await _discoverAndConnect();
  }

  // OEM discovery is authoritative for camera BLE. Do not overlap a generic
  // Bluetooth scan with an active SDK connection attempt.
  Future<void> _discoverAndConnect() async {
    if (!mounted || !_ready || _busy || _connected ||
        _connectionPhase.startsWith('Connecting')) return;
    setState(() {
      _scanPhase = 'Searching V03 Pro through OEM SDK';
      _scanHint = 'SDK scanning first; RAW BLE is diagnostic fallback only.';
      _found.clear();
      _oemFound.clear();
      _oemScanEvents = 0;
      _oemScanAcceptance = 'Not requested';
      _selected = null;
      _rawNearby.clear();
      _rawMetadata.clear();
      _rawBleCount = 0;
    });
    ebolaGlassStatus.value = ebolaGlassStatus.value.copyWith(
      phase: 'OEM SDK scanning', discoveryPercent: 40);
    await _sdkDiscoveryFallback();
    if (!mounted) return;
    _log('DISCOVERY RESULT: OEM candidates=${_oemFound.length}; OEM events=$_oemScanEvents; scan request=$_oemScanAcceptance');
    if (_oemFound.isNotEmpty) {
      // Scan has finished, so the busy guard no longer suppresses connect().
      await _connectKnownV03();
      if (!mounted) return;
      if (_connectionPhase.startsWith('Connecting') ||
          _connectionPhase.startsWith('Awaiting') || _connected) {
        setState(() => _scanPhase = _connectionPhase);
        _log('RAW diagnostic scan skipped: SDK connection is in progress');
        return;
      }
      setState(() => _scanPhase =
          'SDK candidate found - select and tap Connect Glass');
      _log('SDK device available for manual connection; RAW scan skipped');
      return;
    }
    // RAW scan is only useful when the OEM scan returned no devices.
    _log('OEM SDK returned zero devices; beginning independent RAW BLE diagnostic');
    await _rawBleScan();
    if (!mounted) return;
    setState(() => _scanPhase = _rawScanCompleted
        ? 'OEM 0; RAW BLE devices=$_rawBleCount - inspect diagnostics'
        : 'BLE scanning failed - inspect diagnostics');
    ebolaGlassStatus.value = ebolaGlassStatus.value.copyWith(
      phase: _scanPhase, discoveryPercent: _rawScanCompleted ? 100 : 40);
  }

  void _log(String message) {
    if (!mounted) return;
    setState(() {
      if (message.contains('VOICE recognizer unavailable')) {
        _userNotice = 'Voice recognition is unavailable on this phone.';
      } else if (message.contains('FAILED:') || message.contains('receive failed:')) {
        _userNotice = 'Action could not be completed. Check device support.';
      } else if (message.startsWith('AI PHOTO RECEIVED AND DECODED')) {
        _userNotice = 'AI photo received.';
      } else if (message.startsWith('VIDEO STOP COMMAND SENT')) {
        _userNotice = 'Video stop requested. Sync media to check the file.';
      } else if (message.startsWith('LOCAL MEDIA FILES PRESENT')) {
        _userNotice = 'Media sync finished. Open an item to preview.';
      }
      _events.insert(0, '${DateTime.now().toIso8601String()} $message');
      if (_events.length > 120) _events.removeLast();
    });
  }

  Future<void> _run(String title, Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (error) {
      _log('$title FAILED: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _initialize() async {
    await _run('Initialize', () async {
      final scanPerm = await Permission.bluetoothScan.request();
      final connectPerm = await Permission.bluetoothConnect.request();
      // EBOLA_V03_RUNTIME_DISCOVERY_V2: optional BLE location permission; never read GPS.
      final locPerm = await Permission.locationWhenInUse.request();
      _log('SDK PREFLIGHT locationPermission=$locPerm (Android 12+ may scan without it)');
      _log('SDK PREFLIGHT bluetoothScan=$scanPerm bluetoothConnect=$connectPerm');
      if (!scanPerm.isGranted || !connectPerm.isGranted) {
        _log('SDK initialization blocked: allow Nearby Devices permission');
        throw StateError('Nearby Devices permission denied');
      }
      _subscriptions.add(_device.bleScanEveStm.listen((dynamic found) {
        final id = '${found.address}';
        final name = '${found.name}';
        if (!mounted || id.isEmpty || id == 'null') return;
        if (!_isV03Name(name)) {
          _log('OEM scan: ignored non-V03 advertiser');
          return;
        }
        setState(() {
          _oemScanEvents++;
          _oemFound[id] = name;
          _found[id] = name;
          _selected ??= id;
        });
        _log('OEM SDK DEVICE: $name (connectable candidate, not yet connected)');
      }, onError: (Object err) => _log('Scan stream error: $err')));
      // SDK 1.4.0 ConnectStateBean.connectState is an INT, not the word
      // "connected". Compare to the OEM constants, never a guessed bool.
      _subscriptions.add(_device.connStateEveStm.listen((dynamic state) {
        final dynamic rawCode = state.connectState;
        final int? code = rawCode is int ? rawCode : int.tryParse('$rawCode');
        final success = code != null && code == mg.ConnectionState.connected;
        final lost = code == mg.ConnectionState.disconnected ||
            code == mg.ConnectionState.disconnecting;
        final phase = success ? 'Connected (SDK event)' :
            code == mg.ConnectionState.connecting ? 'Connecting (SDK event)' :
            code == mg.ConnectionState.disconnecting ? 'Disconnecting' :
            code == mg.ConnectionState.disconnected ? 'Disconnected' :
            'Unknown SDK state $code';
        if (!mounted) return;
        if (success && !_requestedV03) {
          setState(() {
            _connected = false;
            _unverifiedSdkConnection = true;
            _connectionPhase = 'SDK link exists; V03 identity not verified. Reset SDK link.';
          });
          _log('Cached SDK connection not accepted as V03 without a matching request');
          return;
        }
        if (code == mg.ConnectionState.connecting && !_requestedV03) return;
        setState(() {
          _connectionPhase = phase;
          if (success) { _connected = true; _unverifiedSdkConnection = false; }
          if (lost || code == mg.ConnectionState.connecting) {
            _connected = false;
            if (lost) { _batteryReport = 'Not queried'; _requestedV03 = false; _unverifiedSdkConnection = false; }
          }
        });
        ebolaGlassStatus.value = ebolaGlassStatus.value.copyWith(
          connected: _connected,
          connection: phase,
          battery: _connected ? _batteryReport : 'Not queried');
        _log('OEM connection state=$code phase=$phase; sdkConnected=$success');
      }, onError: (Object err) => _log('Connection stream error: $err')));
      _subscriptions.add(_device.batteryEveStm.listen((dynamic battery) {
        final value = battery is Map ? battery['battery'] : null;
        final charging = battery is Map ? battery['charging'] : null;
        if (!_connected) return; // Never show a disconnected glass as live.
        final report = value == null ? 'Response: $battery' :
            '$value%${charging == true ? ' (charging)' : ''}';
        if (mounted) setState(() => _batteryReport = report);
        ebolaGlassStatus.value = ebolaGlassStatus.value.copyWith(battery: report);
        _log('OEM battery event received; percentage=${value ?? "unknown"}, charging=${charging ?? "unknown"}');
      }, onError: (Object err) => _log('Battery stream error: $err')));
      // Diagnostic SDK logging - no raw device addresses in the user log.
      _subscriptions.add(_device.sdkLogEveStm.listen((String message) {
        final safe = EbolaCameraTransferGuard.redactDevice(message);
        _log('OEM NATIVE: $safe');
      }, onError: (Object err) => _log('OEM native log error: $err')));
      _subscriptions.add(_device.ackErrorEveStm.listen((Map<String, dynamic> event) {
        _log('OEM ACK ERROR: code=${event['code']} action=${event['action']}');
      }, onError: (Object err) => _log('OEM ACK stream error: $err')));
      _subscriptions.add(_device.actionResultEveStm.listen((dynamic event) {
        _actionResultsReceived++;
        _log('OEM action result #$_actionResultsReceived: ${event['action']} code=${event['code']} (not capture proof)');
      }, onError: (Object err) => _log('Action stream error: $err')));
      _subscriptions.add(_device.aiImageDataEveStm.listen((AIImageData image) async {
        _imageEventsReceived++;
        final deadline = _aiPhotoDeadline;
        if (!mounted || !_connected || !_cameraConsent || deadline == null ||
            DateTime.now().isAfter(deadline)) {
          _log('Image event ignored: no current consented AI-photo request');
          return;
        }
        _aiPhotoDeadline = null;
        try {
          final bytes = await image.getDisplayableData();
          final extension = EbolaCameraTransferGuard.imageExtension(bytes);
          if (extension == null || bytes.length > 25 * 1024 * 1024) {
            throw StateError('Unsupported or oversized image data');
          }
          final codec = await ui.instantiateImageCodec(bytes);
          try {
            final frame = await codec.getNextFrame();
            frame.image.dispose();
          } finally {
            codec.dispose();
          }
          if (!mounted || !_cameraConsent || !_connected) return;
          final dir = await Directory.systemTemp.createTemp('ebola_ai_photo_');
          final file = await File('${dir.path}/glass_photo.$extension')
              .writeAsBytes(bytes, flush: true);
          if (!mounted || !_cameraConsent || !_connected) {
            await dir.delete(recursive: true);
            return;
          }
          setState(() {
            _importedPhotos.insert(0, file);
            _mediaStatus = 'AI photo received and decoded: ${bytes.length} bytes';
          });
          _log('AI PHOTO RECEIVED AND DECODED: ${bytes.length} bytes');
        } catch (error) {
          _log('AI photo receive failed: ${error.runtimeType}');
        }
      }, onError: (Object err) => _log('AI image stream error: $err')));
      final result = await _device.initialize();
      final btEnabled = await _device.checkBluetoothEnable;
      if (result != true || btEnabled != true) {
        _log('NOT READY: initialization=$result, bluetooth=$btEnabled');
        for (final subscription in _subscriptions) { await subscription.cancel(); }
        _subscriptions.clear();
        throw StateError('OEM SDK init failed (initialize=$result bluetooth=$btEnabled)');
      }
      setState(() => _ready = true);
      _log('EBOLA AION device bridge initialized; MoYoung scan listener attached');
    });
  }

  // Find Glasses runs OEM discovery first; Android raw discovery is diagnostics only.
  // Scan itself never sends a camera command. Auto-connect requires OEM V03 discovery.
  // Auto-connect only to a V03 address reported by the OEM SDK.
  // Raw scanner results are never accepted as connection credentials.
  Future<void> _connectKnownV03() async {
    if (!mounted || _connected || !_ready) return;
    if (_busy) {
      _log('AUTO CONNECT BLOCKED: SDK scan still busy; finish scan first');
      return;
    }
    String? v03;
    for (final entry in _oemFound.entries) {
      if (_isV03Name(entry.value)) {
        v03 = entry.key;
        break;
      }
    }
    if (v03 == null) {
      _log('AUTO CONNECT: OEM candidates exist but none advertise V03; select the correct OEM device manually');
      return;
    }
    setState(() => _selected = v03);
    _log('AUTO CONNECT: V03 discovered by OEM SDK; requesting connection');
    await _connect();
  }

  Future<void> _scan() async {
    if (_busy || !_ready) {
      _log('SCAN BLOCKED: SDK not ready or another operation is running');
      return;
    }
    await _discoverAndConnect();
  }

  Future<void> _connect() async {
    if (_connected || _connectionPhase.startsWith('Connecting')) {
      _log('Connect skipped: SDK connection already active or pending');
      return;
    }
    await _run('Connect', () async {
      if (!_ready || _selected == null || !_oemFound.containsKey(_selected)) {
        throw StateError('Select a glass discovered by the OEM SDK');
      }
        final model = (_oemFound[_selected] ?? '').toLowerCase();
        if (!_isV03Name(model)) {
          throw StateError('Only the V03 Pro camera is supported in this test');
        }
      _requestedV03 = true;
      if (mounted) setState(() { _connected = false; _connectionPhase = 'Connecting - waiting for SDK confirmation'; });
      ebolaGlassStatus.value = ebolaGlassStatus.value.copyWith(
        connected: false, connection: 'Awaiting SDK confirmation');
      try {
        await _device.connect(ConnectBean(address: _selected!));
        _log('Connection request submitted; waiting for asynchronous SDK confirmation');
        // Diagnostic watchdog only: never asserts a connection or disconnects.
        Future<void>.delayed(const Duration(seconds: 12), () {
          if (!mounted || _connected ||
              !_connectionPhase.startsWith('Connecting')) return;
          _log('SDK CONNECT TIMEOUT: no Connected event after 12 seconds; '
              'check SDK/device compatibility and native logs');
          setState(() { _requestedV03 = false; _connectionPhase = 'No SDK Connected event received'; });
        });
      } catch (error) {
        _requestedV03 = false;
        if (mounted) setState(() {
          _unverifiedSdkConnection = error.toString().contains('DEVICE_IS_CONNECTED');
          _connectionPhase = _unverifiedSdkConnection
              ? 'SDK link already exists. Tap RESET SDK LINK.'
              : 'SDK connect request failed';
        });
        _log('OEM CONNECT REQUEST ERROR: $error');
        rethrow;
      }
    });
  }

  Future<void> _resetSdkLink() async {
    await _run('Reset SDK link', () async {
      _requestedV03 = false;
      setState(() {
        _connected = false;
        _unverifiedSdkConnection = false;
        _connectionPhase = 'Disconnecting current SDK link';
        _batteryReport = 'Not queried';
      });
      try {
        await _device.disconnect();
      } catch (error) {
        if (!error.toString().contains('DEVICE_NOT_CONNECTED')) rethrow;
      }
      if (mounted) setState(() {
        _connectionPhase = 'SDK disconnect requested; tap Find Glasses when V03 is available';
        _scanPhase = 'Ready to scan V03 Pro';
      });
      ebolaGlassStatus.value = ebolaGlassStatus.value.copyWith(connected: false,
        connection: 'SDK disconnect requested', battery: 'Not queried');
      _log('SDK disconnect requested; no camera command or factory reset sent');
    });
  }

  Future<void> _sdkDiscoveryFallback() async {
    await _run('OEM SDK discovery fallback', () async {
      _log('Requesting 10-second OEM SDK scan (separate from raw BLE)');
      if (mounted) setState(() => _scanHint =
          'Scanning for OEM-compatible glasses using the device SDK.');
      try {
        // Prevent the Android generic scanner from competing with the OEM scanner.
        await FlutterBluePlus.stopScan();
        // Android ScanDeviceHandler uses milliseconds (official demo: 10000).
        final started = await _device.startScan(10000);
        if (mounted) setState(() => _oemScanAcceptance = '$started');
        _log('OEM SDK SCAN request=$started; listener attached=$_ready');
        if (started != true) {
          _log('OEM SDK SCAN DID NOT START: SDK returned $started');
        }
        await Future<void>.delayed(const Duration(seconds: 11));
        _log('OEM SDK SCAN finished; OEM candidates=${_oemFound.length}; '
            'callbacks=$_oemScanEvents; request=$_oemScanAcceptance');
        if (started == true && _oemScanEvents == 0) {
          _log('OEM DIAGNOSIS: scan accepted but zero discovery events. '
              'V03 protocol compatibility unverified; RAW advertisements '
              'are not OEM devices. No camera command sent.');
        }
      } catch (error) {
        _log('OEM SDK SCAN ERROR: $error');
      }
    });
  }

  // Independent BLE inspector works even when OEM initialization fails.
  // It uses the existing FlutterBluePlus package, not an external app.
  Future<void> _inspectBleAdvertisements() async {
    if (_busy) {
      _log('BLE INSPECTOR: another operation is in progress');
      return;
    }
    if (mounted) setState(() => _rawInspectorStatus = 'Scanning nearby BLE devices');
    await _rawBleScan();
  }

  Future<void> _rawBleScan() async {
    _rawScanCompleted = false;
    await _run('Raw BLE scan', () async {
      final seen = <String>{};
      if (mounted) setState(() {
        _rawNearby.clear();
        _rawMetadata.clear();
        _rawBleCount = 0;
        _rawInspectorStatus = 'Scanning nearby BLE devices';
      });
      StreamSubscription<List<ScanResult>>? subscription;
      try {
        setState(() {
          _scanPhase = 'Checking Bluetooth, location services and permissions';
          _scanHint = 'Looking for BLE advertisements (not Classic audio pairing).';
        });
        final scanPermission = await Permission.bluetoothScan.request();
        final connectPermission = await Permission.bluetoothConnect.request();
        final locationService = await Permission.locationWhenInUse.serviceStatus;
        var locationPermission = await Permission.locationWhenInUse.status;
        if (!locationPermission.isGranted && !locationPermission.isPermanentlyDenied) {
          locationPermission = await Permission.locationWhenInUse.request();
        }
        _log('PREFLIGHT scan=$scanPermission connect=$connectPermission '
            'locationService=$locationService locationPermission=$locationPermission');
        final adapter = await FlutterBluePlus.adapterState.first;
        _log('PREFLIGHT adapter=$adapter');
        if (scanPermission != PermissionStatus.granted ||
            connectPermission != PermissionStatus.granted ||
            adapter != BluetoothAdapterState.on) {
          setState(() => _scanHint = 'Turn Bluetooth ON and allow Nearby devices permission in Android Settings.');
          throw StateError('BLE blocked: Bluetooth or Nearby devices permission');
        }
        if (locationService != ServiceStatus.enabled) {
          _log('LOCATION SERVICE OFF: Some phones suppress BLE discovery. '
              'Turn Android Location ON, then retry. No coordinates are accessed.');
          setState(() => _scanHint =
              'Enable Android Location switch (GPS) and retry. No GPS coordinates are collected.');
        } else if (!locationPermission.isGranted) {
          _log('LOCATION PERMISSION NOT GRANTED: scan will still run. '
              'Some Android devices need Location permission for BLE discovery.');
        }
        // Subscribe before starting the scan; do not filter out advertisers.
        subscription = FlutterBluePlus.onScanResults.listen((results) {
          for (final result in results) {
            final id = result.device.remoteId.toString();
            if (id.isEmpty) continue;
            final adv = result.advertisementData;
            final name = adv.advName.isNotEmpty ? adv.advName :
                (result.device.platformName.isNotEmpty ?
                    result.device.platformName : '(unnamed)');
            final isFirstSight = seen.add(id);
            // Repeated advertisements may gain a name later: update the record.
            // Display ALL advertisements, even unnamed ones. This list is
            // diagnostic only; never auto-connect to these raw addresses.
            // Show only advertised metadata (not MACs or advertising payload bytes).
            // Device keys are internal to the view; they are never printed to logs.
            final services = adv.serviceUuids.map((uuid) => uuid.toString()).toList();
            final companyIds = adv.manufacturerData.keys.toList()..sort();
            final metadata = 'Services: ${services.isEmpty ? "none advertised" : services.take(8).join(", ")} '
                '| Manufacturer IDs: ${companyIds.isEmpty ? "none" : companyIds.take(8).join(", ")}';
            if (mounted) {
              setState(() {
                _rawNearby[id] = '$name  |  ${result.rssi} dBm';
                _rawMetadata[id] = metadata;
                _rawBleCount = seen.length;
              });
            }
            final lower = name.toLowerCase();
            if (lower.contains('v03') || lower.contains('aimb') ||
                lower.contains('g2pro') || lower.contains('glass')) {
              if (!mounted) continue;
              setState(() {
                _lastBleCandidate = '$name / RSSI ${result.rssi}';
                _signalReport = '${result.rssi} dBm (scan RSSI)';
              });
              ebolaGlassStatus.value = ebolaGlassStatus.value.copyWith(
                candidate: name, rssi: '${result.rssi} dBm (scan)',
                phase: 'Discovered $name', discoveryPercent: 75);
              if (isFirstSight) {
                _log('GLASS ADVERTISEMENT FOUND: $name RSSI=${result.rssi}; '
                    'camera protocol NOT verified');
              }
            } else {
              if (isFirstSight) {
                _log('BLE ADVERTISEMENT: $name RSSI=${result.rssi}');
              }
            }
          }
        }, onError: (Object error) => _log('RAW BLE STREAM ERROR: $error'));

        // Scan 1, then a second fresh scan only when the first returns nothing.
        // Avoid simultaneous OEM/FlutterBluePlus scans.
        for (var pass = 1; pass <= 2; pass++) {
          if (pass == 2 && seen.isNotEmpty) break;
          _log('RAW BLE PASS $pass STARTED (12 seconds)');
          if (mounted) setState(() => _scanPhase = 'BLE scan pass $pass of 2');
          await FlutterBluePlus.stopScan();
          await Future<void>.delayed(const Duration(milliseconds: 500));
          await FlutterBluePlus.startScan(timeout: const Duration(seconds: 12));
          await Future<void>.delayed(const Duration(milliseconds: 12400));
          _log('RAW BLE PASS $pass COMPLETE: unique devices=${seen.length}');
        }
        if (mounted) {
          setState(() {
            _rawBleCount = seen.length;
            if (seen.isEmpty) {
              _scanHint = '0 BLE advertisements. Turn both glasses ON, '
                  'close their OEM apps, enable Android Location, and retry nearby.';
            } else if (_found.isEmpty) {
              _scanHint = '${seen.length} BLE advertisers found; compare with OEM candidates. '
                  'Check that the glasses advertise in pairing mode.';
            } else {
              _scanHint = '${_oemFound.length} OEM candidates available. Select a glass. '
                  'Camera connection not yet authenticated.';
            }
          });
        }
        _rawScanCompleted = true;
        if (mounted) setState(() => _rawInspectorStatus =
            'Scan finished: ${seen.length} unique BLE advertisers');
        _log('RAW BLE SCAN COMPLETE uniqueDevices=${seen.length} '
            'OEMCandidates=${_oemFound.length}');
      } catch (error) {
        if (mounted) setState(() => _rawInspectorStatus = 'Scan failed: $error');
        _log('RAW BLE ERROR: $error');
        if (mounted) setState(() => _scanHint = 'Raw BLE failed; OEM scan was attempted separately. Check SDK diagnostics.');
        rethrow;
      } finally {
        await subscription?.cancel();
        try { await FlutterBluePlus.stopScan(); } catch (_) {}
      }
    });
  }

  // Device ACK and actual saved media must be verified separately.
  Future<void> _startGlassVideo() async {
    await _run('Start glasses video', () async {
      if (!_connected || !_cameraConsent) {
        throw StateError('Connect glasses and enable camera consent first');
      }
      await _device.startVideo(duration: 60);
      if (mounted) setState(() => _videoCommandSent = true);
      _log('VIDEO START COMMAND SENT; firmware recording NOT yet confirmed');
    });
  }

  Future<void> _stopGlassVideo() async {
    await _run('Stop glasses video', () async {
      if (!_connected || !_cameraConsent) {
        throw StateError('Connect glasses and enable camera consent first');
      }
      await _device.stopVideo();
      if (mounted) setState(() => _videoCommandSent = false);
      _log('VIDEO STOP COMMAND SENT; imported file NOT yet verified');
    });
  }

  Future<void> _voiceCommand() async {
    if (_busy || _voiceListening) return;
    if (!_connected || !_cameraConsent) {
      _log('VOICE: first connect camera-capable BLE device and allow consent');
      return;
    }
    try {
      final available = await _speech.initialize(
        onError: (error) {
          _log('VOICE ERROR: $error');
          if (mounted) setState(() => _voiceListening = false);
        },
        onStatus: (status) {
          _log('VOICE STATUS: $status');
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _voiceListening = false);
          }
        },
      );
      if (!available) { _log('VOICE recognizer unavailable on this phone'); return; }
      if (mounted) setState(() => _voiceListening = true);
      _log('VOICE: say take photo / start video / stop video');
      await _speech.listen(
        listenFor: const Duration(seconds: 12),
        pauseFor: const Duration(seconds: 3),
        onResult: (result) {
          if (!result.finalResult) return;
          final words = result.recognizedWords.toLowerCase().trim();
          _log('VOICE heard: $words');
          _speech.stop();
          if (mounted) setState(() => _voiceListening = false);
          if (words.contains('photo') || words.contains('picture') || words.contains('फोटो')) {
            _photo();
          } else if (words.contains('stop') && (words.contains('video') || words.contains('record')) || words.contains('वीडियो बंद')) {
            _stopGlassVideo();
          } else if ((words.contains('start') || words.contains('record') || words.contains('shoot')) && words.contains('video') || words.contains('वीडियो चालू')) {
            _startGlassVideo();
          } else if (words.contains('camera on') || words.contains('camera open')) {
            _log('Camera ready only after BLE connect; no continuous preview API verified');
          } else if (words.contains('led') || words.contains('light off')) {
            _log('Hardware privacy LED is firmware-controlled; no LED override');
          } else {
            _log('Voice command not recognized as photo/video action');
          }
        },
      );
    } catch (error) {
      _log('VOICE COMMAND FAILED: $error');
      if (mounted) setState(() => _voiceListening = false);
    }
  }
  Future<void> _refreshGlassBattery() async {
    await _run('Read glass battery', () async {
      if (!_connected) {
        _log('BATTERY: Camera BLE connection is not ready; Android audio battery is separate');
        if (mounted) setState(() => _batteryReport = 'Camera BLE not connected');
        return;
      }
      try {
        final battery = await _device.queryBattery();
        if (mounted) setState(() => _batteryReport = battery.toString());
        ebolaGlassStatus.value = ebolaGlassStatus.value.copyWith(
          battery: battery.toString());
        _log('OEM BATTERY RESPONSE: $battery');
      } catch (error) {
        if (mounted) setState(() => _batteryReport = 'Read failed');
        _log('OEM BATTERY READ FAILED: $error');
      }
    });
  }
  Future<void> _photo() async {
    await _run('Glass photo', () async {
      if (!_connected || !_cameraConsent) {
        throw StateError('Glass must be connected and camera consent enabled');
      }
      _log('Sending physical glass photo command');
      await _device.takePhoto(photoMode: 0);
      // A phone shutter click misrepresents an unconfirmed glasses capture.
      _log('PHOTO COMMAND SENT TO OEM SDK; await action ACK and actual imported file');
    });
  }

  Future<void> _photoAi() async {
    await _run('Glass AI photo', () async {
      if (!_connected || !_cameraConsent) {
        throw StateError('Connect glasses and enable camera consent first');
      }
      _aiPhotoDeadline = DateTime.now().add(const Duration(seconds: 45));
      try {
        await _device.takePhoto(photoMode: 1);
        _log('AI PHOTO REQUEST SENT; awaiting actual image event');
      } catch (_) {
        _aiPhotoDeadline = null;
        rethrow;
      }
    });
  }

  Future<void> _importMedia() async {
    await _run('Media import', () async {
      if (!_connected || !_cameraConsent) throw StateError('Connect and consent first');
      // Local app-cache output only; do not send data to server from this probe.
      final dir = await Directory.systemTemp.createTemp('ebola_aion_glass_');
      _log('Starting glass Wi-Fi media sync');
      try {
        final wifi = await _device.isWifiRadioEnabled();
        _log('Phone Wi-Fi radio enabled: $wifi');
        if (wifi != true) throw StateError('Enable phone Wi-Fi');
        final guard = EbolaCameraTransferGuard(
            _device.runningStatusEveStm, _device.actionResultEveStm);
        await guard.connect(
          enable: () => _device.enableWifi(wifiType: 1),
          join: () async {
            _log('FILE SYNC CONFIRMED; waiting for hotspot readiness');
            await Future<void>.delayed(const Duration(seconds: 5));
            if (!mounted || !_connected || !_cameraConsent) {
              throw StateError('Media permission or connection ended');
            }
            await _device.connectToDeviceWifi();
          },
        );
        _log('GLASS WIFI CONNECTION CONFIRMED; starting media download');
        final result = await _device.downloadMediaFilesToDir(targetDir: dir.path);
        _log('MEDIA IMPORT: success=${result['success']}, partial=${result['partial']}, '
            'count=${result['successCount']}, failures=${result['failCount']}');
        // The OEM transfer result alone is not evidence of a valid JPEG.
        // Inspect actual files and show only images physically downloaded.
        final files = await dir.list(recursive: true, followLinks: false)
            .where((item) => item is File)
            .cast<File>()
            .toList();
        final photos = <File>[];
        final videos = <File>[];
        for (final file in files) {
          final lower = file.path.toLowerCase();
          final photo = lower.endsWith('.jpg') || lower.endsWith('.jpeg') ||
              lower.endsWith('.png') || lower.endsWith('.webp');
          final video = lower.endsWith('.mp4') || lower.endsWith('.mov') ||
              lower.endsWith('.m4v') || lower.endsWith('.3gp');
          if (!photo && !video) continue;
          if (await file.length() == 0) continue;
          if (photo) photos.add(file);
          if (video) videos.add(file);
        }
        photos.sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
        videos.sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
        if (mounted) {
          setState(() {
            _importedPhotos
              ..clear()
              ..addAll(photos);
            _importedVideos
              ..clear()
              ..addAll(videos);
            _mediaStatus = photos.isEmpty && videos.isEmpty
                ? 'Transfer finished; no nonempty supported photo/video files found'
                : '${photos.length} photo(s), ${videos.length} video(s) found in local app cache';
          });
        }
        _log('LOCAL MEDIA FILES PRESENT: photos=${photos.length}, videos=${videos.length}; decoding not yet guaranteed');
        _log('Media remains in temporary app storage and may be deleted by Android; no upload performed');
      } catch (error) {
        _log('Media import failure: $error');
        rethrow;
      } finally {
        try { await _device.disableWifi(); } catch (_) {}
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _speech.cancel();
    _adapterWatch?.cancel();
    for (final subscription in _subscriptions) { subscription.cancel(); }
    super.dispose();
  }

  static const _neon = Color(0xFF39FF93);
  static const _night = Color(0xFF090B12);
  static const _panel = Color(0xFF151A26);
  static const _muted = Color(0xFF9BA8BA);

  int? get _batteryPercent {
    if (!_connected) return null;
    final match = RegExp(r'^(\d{1,3})%').firstMatch(_batteryReport);
    final value = int.tryParse(match?.group(1) ?? '');
    return value != null && value >= 0 && value <= 100 ? value : null;
  }

  Widget _batteryRing() {
    final percent = _batteryPercent;
    final tone = percent != null && percent <= 15 ? Colors.orangeAccent : _neon;
    return SizedBox(width: 88, height: 88, child: Stack(alignment: Alignment.center, children: [
      Container(decoration: BoxDecoration(shape: BoxShape.circle,
        boxShadow: percent == null ? [] : [BoxShadow(color: tone.withOpacity(.15), blurRadius: 18)])),
      SizedBox(width: 80, height: 80, child: CircularProgressIndicator(value: percent == null ? 0.0 : percent / 100,
        strokeWidth: 5, backgroundColor: const Color(0xFF303A48), color: tone)),
      Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(percent == null ? Icons.battery_unknown : Icons.battery_charging_full, color: tone, size: 19),
        Text(percent == null ? '—' : '$percent%', style: TextStyle(color: tone, fontSize: 20, fontWeight: FontWeight.w800)),
        const Text('GLASS', style: TextStyle(color: _muted, fontSize: 8, letterSpacing: 1.2)),
      ]),
    ]));
  }

  Widget _captureTile(String label, IconData icon, VoidCallback? action) => Expanded(child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3), child: Material(color: _panel,
    borderRadius: BorderRadius.circular(18), child: InkWell(onTap: action,
      borderRadius: BorderRadius.circular(18), child: Padding(padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 2),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 28, color: action == null ? _muted : _neon),
        const SizedBox(height: 7), Text(label, textAlign: TextAlign.center,
          style: TextStyle(color: action == null ? _muted : Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
      ]))))));

  Widget _neonGallery() {
    final media = <(File, bool)>[
      if (_galleryFilter != 2) for (final photo in _importedPhotos) (photo, false),
      if (_galleryFilter != 1) for (final video in _importedVideos) (video, true),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Expanded(child: Text('Gallery', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
        Text('${_importedPhotos.length} photos • ${_importedVideos.length} videos', style: const TextStyle(color: _muted, fontSize: 12))]),
      const SizedBox(height: 10),
      Wrap(spacing: 8, children: [for (final entry in ['All', 'Photos', 'Videos'].asMap().entries)
        ChoiceChip(label: Text(entry.value), selected: _galleryFilter == entry.key,
          onSelected: (_) => setState(() => _galleryFilter = entry.key))]),
      const SizedBox(height: 12),
      if (media.isEmpty) Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(20)), child: const Column(children: [
          Icon(Icons.photo_library_outlined, size: 46, color: _neon), SizedBox(height: 12),
          Text('Your memories start here', style: TextStyle(fontWeight: FontWeight.bold)),
          SizedBox(height: 4), Text('Capture or sync media from your glasses.', textAlign: TextAlign.center, style: TextStyle(color: _muted))]))
      else GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        itemCount: media.length, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8), itemBuilder: (context, i) {
          final item = media[i];
          return Material(color: _panel, borderRadius: BorderRadius.circular(14), clipBehavior: Clip.antiAlias,
            child: InkWell(onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => EbolaMediaPreview(file: item.$1, isVideo: item.$2))),
              child: Stack(fit: StackFit.expand, children: [
                if (item.$2) const Center(child: Icon(Icons.play_circle_fill, color: _neon, size: 38))
                else Image.file(item.$1, fit: BoxFit.cover, cacheWidth: 360,
                  errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, color: _muted))),
                Positioned(right: 6, bottom: 6, child: Container(padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(7)),
                  child: Icon(item.$2 ? Icons.videocam : Icons.photo, color: Colors.white, size: 14))),
              ])));
        }),
      const SizedBox(height: 12),
      Text(_mediaStatus, style: const TextStyle(color: _muted, fontSize: 11)),
      const Text('Local session media • not uploaded or permanently stored', style: TextStyle(color: _muted, fontSize: 10)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (_showDiagnostics) return _diagnosticScreen(context);
    final canCapture = !_busy && _connected && _cameraConsent;
    return Theme(data: ThemeData(useMaterial3: true, brightness: Brightness.dark,
      scaffoldBackgroundColor: _night, colorScheme: ColorScheme.fromSeed(seedColor: _neon, brightness: Brightness.dark),
      appBarTheme: const AppBarTheme(backgroundColor: _night, foregroundColor: Colors.white)),
      child: Scaffold(appBar: AppBar(title: const Text('EBOLA AION'), actions: [
        IconButton(tooltip: 'Device support', icon: const Icon(Icons.settings_outlined),
          onPressed: () => setState(() => _showDiagnostics = true)),
      ]), body: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 28), children: [
        Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF18282A), Color(0xFF151421)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(25), border: Border.all(color: _neon.withOpacity(.24))), child: Column(children: [
            Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('EBOLA AION G1', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8), Row(children: [Icon(Icons.circle, size: 10, color: _connected ? _neon : _muted), const SizedBox(width: 7),
                Expanded(child: Text(_connected ? 'Connected' : 'Not connected', style: TextStyle(color: _connected ? _neon : _muted, fontWeight: FontWeight.bold)))]),
              const SizedBox(height: 4), Text(_connected ? 'Camera link • ready for consent' : _scanPhase, style: const TextStyle(color: _muted, fontSize: 12)),
            ])), _batteryRing()]),
            const SizedBox(height: 12), Image.asset('assets/images/g3.png', height: 120, fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(Icons.visibility, color: _neon, size: 80)),
            if (!_connected) FilledButton.icon(onPressed: _busy || _connectionPhase.startsWith('Connecting') ? null : _autoDiscover,
              icon: const Icon(Icons.bluetooth_searching), label: const Text('Connect glasses')),
            if (_connected) TextButton.icon(onPressed: _busy ? null : _refreshGlassBattery, icon: const Icon(Icons.refresh, size: 16), label: const Text('Refresh battery')),
          ])),
        const SizedBox(height: 12), SwitchListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: const Text('Allow camera & media'), subtitle: const Text('Your permission is required for this session', style: TextStyle(fontSize: 11)),
          value: _cameraConsent, onChanged: _busy || _videoCommandSent ? null : (value) => setState(() => _cameraConsent = value)),
        Row(children: [_captureTile('Photo', Icons.camera_alt_outlined, canCapture ? _photo : null),
          _captureTile('AI photo', Icons.auto_awesome, canCapture ? _photoAi : null),
          _captureTile(_videoCommandSent ? 'Stop video' : 'Video', _videoCommandSent ? Icons.stop_circle_outlined : Icons.videocam_outlined,
            canCapture ? (_videoCommandSent ? _stopGlassVideo : _startGlassVideo) : null),
          _captureTile('Voice', Icons.mic_none, canCapture ? _voiceCommand : null)]),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: canCapture && !_videoCommandSent ? _importMedia : null,
          icon: const Icon(Icons.cloud_download_outlined), label: Text(_busy ? 'Working…' : 'Sync glass media'))),
        if (_videoCommandSent) const Text('Video start requested • recording not confirmed', style: TextStyle(color: _muted)),
        if (_userNotice != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_userNotice!, style: const TextStyle(color: _muted))),
        const SizedBox(height: 22), _neonGallery(),
      ])));
  }

  Widget _diagnosticScreen(BuildContext context) {
    return Theme(
      data: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFFFFFFF),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB71C1C),
          brightness: Brightness.light,
        ),
        textTheme: ThemeData.light().textTheme.apply(
          bodyColor: const Color(0xFF161616),
          displayColor: const Color(0xFF161616),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB71C1C),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFE5E5E5),
            disabledForegroundColor: const Color(0xFF555555),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFB71C1C),
          foregroundColor: Colors.white,
        ),
      ),
      child: Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'ebola-gatt-inspector-launch',
        backgroundColor: const Color(0xFFD00016),
        foregroundColor: Colors.white,
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const EbolaGattInspectorPage()),
        ),
        icon: const Icon(Icons.bluetooth_searching),
        label: const Text('GATT INSPECT'),
      ),

      appBar: AppBar(leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _showDiagnostics = false)), title: const Text('Device support')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Physical smart-glasses camera only - no laptop or phone camera.'),
        const Text('Development test. Photo command sent is NOT proof of media receipt.'),
        Card(color: const Color(0xFFFFF4F4), child: Padding(
          padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('EBOLA AI | AUTO DEVICE TEST', style: TextStyle(
              color: Color(0xFFB71C1C), fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(_scanPhase, style: const TextStyle(color: Color(0xFF161616))),
            const SizedBox(height: 5),
            Text(_scanHint, style: const TextStyle(
              color: Color(0xFF5B3333), fontSize: 12)),
            const SizedBox(height: 6),
            Text('Connection: $_connectionPhase', style: const TextStyle(color: Color(0xFF161616))),
            Text('Signal: $_signalReport', style: const TextStyle(color: Color(0xFF161616))),
            const Text('No automatic camera recording or upload. Capture requires consent.',
              style: TextStyle(color: Color(0xFF555555), fontSize: 11)),
          ]))),
        SwitchListTile(title: const Text('Allow camera test for this session'),
          value: _cameraConsent, onChanged: (value) => setState(() => _cameraConsent = value)),
        FilledButton(onPressed: _busy || _ready ? null : _initialize, child: const Text('1. Initialize Device SDK')),
        FilledButton(onPressed: _busy || !_ready || _connected || _connectionPhase.startsWith('Connecting') ? null : _scan, child: const Text('2. Find Glasses')),
        DropdownButton<String>(isExpanded: true,
          dropdownColor: Colors.white,
          style: const TextStyle(color: Color(0xFF161616), fontSize: 16),
          hint: const Text('Select glass', style: TextStyle(color: Color(0xFF161616))),
          value: _selected,
          items: _found.entries.map((e) => DropdownMenuItem(value: e.key,
            child: Text(e.value.toLowerCase().contains('v03') ? 'EBOLA AION G1' : (e.value.isEmpty ? 'Unknown BLE device' : e.value)))).toList(),
          onChanged: _connected || _connectionPhase.startsWith('Connecting') ? null : (v) => setState(() => _selected = v)),
        Card(
          color: const Color(0xFFFFF7F7),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('EBOLA AION  |  DEVICE COMMAND CENTRE',
                style: TextStyle(color: Color(0xFFB71C1C), fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Camera BLE: ${_connected ? "Connected (SDK report)" : "Not connected"}'),
              Text('Nearby BLE devices: $_rawBleCount'),
              Text('Candidate (not authenticated): $_lastBleCandidate'),
              Text('Camera BLE battery: $_batteryReport'),
              const Text('Phone Bluetooth audio and Camera BLE are separate connections.',
                style: TextStyle(fontSize: 12, color: Color(0xFF666666))),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy || !_connected ? null : _refreshGlassBattery,
                icon: const Icon(Icons.battery_full),
                label: const Text('READ GLASSES BATTERY'),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        const Divider(),
        const Text('EBOLA AI - INDEPENDENT BLE INSPECTOR',
          style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFB71C1C), fontSize: 16)),
        const Text('Built into EBOLA AI. Shows BLE advertisements only; no other app required.',
          style: TextStyle(fontSize: 12, color: Color(0xFF444444))),
        FilledButton.icon(
          onPressed: _busy ? null : _inspectBleAdvertisements,
          icon: const Icon(Icons.bluetooth_searching),
          label: const Text('SCAN ALL NEARBY BLE DEVICES')),
        Text(_rawInspectorStatus, style: const TextStyle(color: Color(0xFF161616))),
        Text('ALL BLE ADVERTISEMENTS (${_rawNearby.length})',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF161616))),
        if (_rawNearby.isEmpty)
          const Text('No BLE advertisements yet. Scan with Glass ON and Bluetooth/Nearby Devices enabled.'),
        for (final entry in _rawNearby.entries)
          Card(color: const Color(0xFFFFF7F7), child: Padding(
            padding: const EdgeInsets.all(10), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(entry.value, style: const TextStyle(
                  fontWeight: FontWeight.w600, color: Color(0xFF161616))),
                Text(_rawMetadata[entry.key] ?? 'No advertising metadata',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF444444))),
              ]))),
        Text('V03 Pro SDK candidates: ${_oemFound.length}'),
        const Text('SDK scan is authoritative. Raw advertisements do not prove SDK compatibility.'),
        FilledButton(onPressed: _busy || !_ready || _connected || _connectionPhase.startsWith('Connecting') ? null : _scan,
          child: const Text('RETRY FULL BLE DISCOVERY (raw + OEM)')),
        FilledButton(onPressed: _busy || _connected || _connectionPhase.startsWith('Connecting') || _selected == null ? null : _connect, child: const Text('3. Connect Glass')),
        if (!_connected && _ready) OutlinedButton(onPressed: _busy ? null : _resetSdkLink,
          child: Text(_unverifiedSdkConnection ? 'RESET SDK LINK — already connected' : 'RESET SDK LINK')),
        FilledButton(onPressed: _busy || !_connected || !_cameraConsent ? null : _photo,
          child: const Text('4. SHOOT PHOTO - GLASS CAMERA')),
        FilledButton(onPressed: _busy || !_connected || !_cameraConsent ? null : _photoAi,
          child: const Text('4B. AI PHOTO - RECEIVE DIRECT IMAGE')),
        FilledButton(onPressed: _busy || !_connected || !_cameraConsent ? null : _importMedia,
          child: const Text('5. Download Glass Photo / Video')),
        const SizedBox(height: 12),
        Text('GLASS PHOTO / VIDEO GALLERY  |  $_mediaStatus',
          style: const TextStyle(color: Color(0xFF161616), fontWeight: FontWeight.bold)),
        const Text('Only real nonempty transferred files are listed. Videos are validated by the phone player on opening. Temporary app cache is not permanent storage.',
          style: TextStyle(fontSize: 12)),
        if (_importedPhotos.isEmpty && _importedVideos.isEmpty)
          const Text('Connect a camera-compatible glass, grant consent, capture media, then import. A GATT connection alone does not enable OEM camera commands.'),
        for (final photo in _importedPhotos.take(20))
          Card(child: ListTile(
            leading: const Icon(Icons.photo),
            title: Text(photo.uri.pathSegments.last),
            subtitle: const Text('Local photo · tap to preview'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => EbolaMediaPreview(file: photo, isVideo: false))),
          )),
        for (final video in _importedVideos.take(20))
          Card(child: ListTile(
            leading: const Icon(Icons.videocam),
            title: Text(video.uri.pathSegments.last),
            subtitle: const Text('Local video · tap to play'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => EbolaMediaPreview(file: video, isVideo: true))),
          )),
        FilledButton(onPressed: _busy || !_connected || !_cameraConsent ? null : _voiceCommand,
          child: Text(_voiceListening ? 'VOICE LISTENING...' : 'VOICE: TAKE PHOTO / START VIDEO / STOP VIDEO')),
        FilledButton(onPressed: _busy || !_connected || !_cameraConsent || _videoCommandSent ? null : _startGlassVideo,
          child: const Text('START GLASS VIDEO (up to 60 s request)')),
        FilledButton(onPressed: _busy || !_connected || !_cameraConsent || !_videoCommandSent ? null : _stopGlassVideo,
          child: const Text('STOP GLASS VIDEO')),        const SizedBox(height: 12),
        Text(_videoCommandSent ? 'Video START requested; firmware recording not yet confirmed' : 'Video command inactive'),
        Text('OEM camera: ${_connected ? 'SDK Connected event received' : 'NOT CONNECTED'}; SDK candidates=${_oemFound.length}; image events=$_imageEventsReceived; action results=$_actionResultsReceived',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFB71C1C))),
        const Text('Voice/photo/video are OEM device commands, not proof of capture. GATT-only connections do not enable OEM camera support. Production Vault upload NOT ENABLED. LED is firmware controlled.'),
        const Divider(),
        const Text('Device diagnostics', style: TextStyle(fontWeight: FontWeight.bold)),
        for (final event in _events) SelectableText(event, style: const TextStyle(fontSize: 12)),
      ]),
      ),
    );
  }
}
