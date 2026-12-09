import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// Read-only GATT diagnostic. Does not send camera commands, write
/// characteristics, request pairing PINs, or expose MAC addresses in logs.
class EbolaGattInspectorPage extends StatefulWidget {
  const EbolaGattInspectorPage({super.key, this.g2Only = false});
  final bool g2Only;

  @override
  State<EbolaGattInspectorPage> createState() => _EbolaGattInspectorPageState();
}

class _EbolaGattInspectorPageState extends State<EbolaGattInspectorPage> {
  final Map<String, ScanResult> _found = {};
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  BluetoothDevice? _connected;
  List<BluetoothService> _services = [];
  String _status = 'Ready — scanning is read-only';
  bool _busy = false;
  String _batteryLabel = 'Not checked';
  String _selectedName = '';
  String _report = '';
  bool _closed = false;

  Future<void> _requirePermissions() async {
    final scan = await Permission.bluetoothScan.request();
    final connect = await Permission.bluetoothConnect.request();
    if (!scan.isGranted || !connect.isGranted) {
      final location = await Permission.locationWhenInUse.request();
      if (scan.isPermanentlyDenied || connect.isPermanentlyDenied || !location.isGranted) {
        throw StateError('Bluetooth permissions unavailable');
      }
    }
    final state = await FlutterBluePlus.adapterState
        .firstWhere((value) => value != BluetoothAdapterState.unknown)
        .timeout(const Duration(seconds: 8));
    if (state != BluetoothAdapterState.on) throw StateError('Turn Bluetooth on');
  }

  String _uuid(String value) => value.toLowerCase();

  bool _isStandardUuid(String value, String short) {
    final v = _uuid(value);
    return v == short || v == '0000$short-0000-1000-8000-00805f9b34fb';
  }

  Future<void> _copyReport() async {
    if (_report.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _report));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Diagnostic report copied. No MAC address or personal media included.')));
  }

  Future<void> _openManualImport(String mode) async {
    final uri = Uri.https('ebolascan.online', '/relay/secure/camera_vault.php', {'mode': mode});
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open the private Vault.')));
  }
  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;

  @override
  void dispose() {
    _closed = true;
    _scanSubscription?.cancel();
    _connectionSubscription?.cancel();
    FlutterBluePlus.stopScan().catchError((Object _) {});
    final connected = _connected;
    if (connected != null) {
      connected.disconnect().catchError((Object _) {});
    }
    super.dispose();
  }

  /// BLE advertisements can omit the name even if the same glass was named
  /// in an earlier scan. This is a *candidate*, never OEM authentication.
  String _candidateName(ScanResult result) {
    final adv = result.advertisementData.advName.trim();
    if (adv.isNotEmpty) return adv;
    return result.device.platformName.trim();
  }

  bool _isG2Name(String name) => RegExp(
    r'^aimbg2(?:pro)?(?:[0-9a-f]{4})?$',
  ).hasMatch(name.toLowerCase().replaceAll(RegExp(r'[ _-]'), ''));

  bool _isV03Candidate(ScanResult result) {
    final name = _candidateName(result).toLowerCase();
    final normalized = name.replaceAll(RegExp(r'[ _-]'), '');
    if (widget.g2Only) return _isG2Name(result.advertisementData.advName) ||
        _isG2Name(result.device.platformName);
    final nameMatches = normalized == 'v03pro';
    if (normalized.startsWith('aimbg2')) return false;
    // 61679 was OBSERVED on this user's V03 Pro, not a universal vendor ID.
    // It only marks a provisional candidate. GATT is still inspected safely.
    return nameMatches || result.advertisementData.manufacturerData.containsKey(61679);
  }

  String _candidateLabel(ScanResult result) {
    final name = _candidateName(result);
    if (name.isNotEmpty) return name;
    if (result.advertisementData.manufacturerData.containsKey(61679)) {
      return 'Possible V03 Pro (unverified)';
    }
    return '(unknown)';
  }

  /// One action: scan, uniquely identify V03 Pro, connect, read GATT and battery.
  /// Never connects to an unnamed or ambiguous device automatically.
  Future<void> _oneTapConnect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = widget.g2Only ? 'Scanning for EBOLA G2 Pro…' : 'Scanning V03 name + observed manufacturer marker…';
      _report = '';
      _found.clear();
      _services = [];
      _batteryLabel = 'Not checked';
    });
    ScanResult? match;
    try {
      await _requirePermissions();
      if (_closed) return;
      await FlutterBluePlus.stopScan();
      await _scanSubscription?.cancel();
      _scanSubscription = FlutterBluePlus.scanResults.listen((results) {
        if (!mounted) return;
        setState(() {
          for (final result in results) {
            final key = result.device.remoteId.str;
            final previous = _found[key];
            // Preserve a named candidate when subsequent packets omit its name.
            if (previous == null || !_isV03Candidate(previous) || _isV03Candidate(result)) {
              _found[key] = result;
            }
          }
        });
      });
      if (_closed) return;
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 12));
      await Future<void>.delayed(const Duration(seconds: 12, milliseconds: 250));
      await FlutterBluePlus.stopScan();
      final matches = _found.values.where(_isV03Candidate).toList();
      if (matches.length == 1) {
        match = matches.single;
      } else if (mounted) {
        setState(() => _status = matches.isEmpty
            ? 'Selected glass not found. Wake it, disconnect other apps, and retry.'
            : '${matches.length} possible glasses found. Select the correct glass below; auto-connect blocked.');
      }
    } catch (e) {
      if (mounted) setState(() => _status = 'Auto scan failed: ${e.runtimeType}');
    } finally {
      try { await FlutterBluePlus.stopScan(); } catch (_) {}
      if (mounted) setState(() => _busy = false);
    }
    if (match != null && mounted) await _inspect(match);
  }

  Future<void> _scan() async {
    if (_busy) return;
    setState(() { _busy = true; _status = 'Scanning nearby BLE advertisements…'; _found.clear(); _services = []; _report = ''; });
    try {
      await _requirePermissions();
      if (_closed) return;
      await FlutterBluePlus.stopScan();
      await _scanSubscription?.cancel();
      _scanSubscription = FlutterBluePlus.scanResults.listen((results) {
        if (!mounted) return;
        setState(() {
          for (final result in results) {
            final key = result.device.remoteId.str;
            final previous = _found[key];
            // Preserve a named candidate when subsequent packets omit its name.
            if (previous == null || !_isV03Candidate(previous) || _isV03Candidate(result)) {
              _found[key] = result;
            }
          }
        });
      });
      if (_closed) return;
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 12));
      await Future<void>.delayed(const Duration(seconds: 12, milliseconds: 250));
      await FlutterBluePlus.stopScan();
      if (mounted) setState(() => _status = 'Scan complete: ${_found.length} BLE advertisers, ${_found.values.where(_isV03Candidate).length} matching candidates. Select your glass to inspect GATT.');
    } catch (e) {
      if (mounted) setState(() => _status = 'Scan error: ${e.runtimeType}');
    } finally {
      try { await FlutterBluePlus.stopScan(); } catch (_) {}
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _inspect(ScanResult candidate) async {
    if (_busy || !_isV03Candidate(candidate)) return;
    setState(() { _busy = true; _services = []; _report = ''; _selectedName = _candidateName(candidate); _batteryLabel = 'Not checked'; _status = 'Connecting to selected BLE device…'; });
    final device = candidate.device;
    try {
      await FlutterBluePlus.stopScan();
      await _scanSubscription?.cancel();
      if (_closed) return;
      if (_connected != device) {
        if (_connected != null) await _connected!.disconnect();
        if (_closed) return;
        await device.connect(timeout: const Duration(seconds: 15), autoConnect: false);
      }
      if (_closed || !mounted) { await device.disconnect(); return; }
      _connected = device;
      await _connectionSubscription?.cancel();
      if (_closed) { await device.disconnect(); return; }
      _connectionSubscription = device.connectionState.listen((state) {
        if (!mounted || _connected != device) return;
        if (state == BluetoothConnectionState.disconnected) {
          setState(() {
            _connected = null;
            _services = [];
            _batteryLabel = 'Not connected';
            _status = 'GATT disconnected. Reconnect to inspect again.';
          });
        }
      });
      if (mounted) setState(() => _status = 'GATT connected. Discovering services…');
      final services = await device.discoverServices();
      String battery = 'Battery service unavailable';
      for (final service in services) {
        if (!_isStandardUuid(service.uuid.str, '180f')) continue;
        for (final characteristic in service.characteristics) {
          if (_isStandardUuid(characteristic.uuid.str, '2a19') && characteristic.properties.read) {
            try {
              final data = await characteristic.read();
              battery = data.length == 1 && data.first <= 100 ? '${data.first}%' : 'Invalid or empty standard battery response';
            } catch (error) {
              battery = 'Battery read failed: ${error.runtimeType}';
            }
          }
        }
      }
      if (!mounted || _closed || _connected != device) return;
      final report = StringBuffer('EBOLA GATT TEST\nModel: $_selectedName\nBattery: $battery\nCamera protocol: NOT VERIFIED\n');
      for (final service in services) {
        report.writeln('Service ${service.uuid}');
        for (final c in service.characteristics) {
          report.writeln('  ${c.uuid} read=${c.properties.read} notify=${c.properties.notify} indicate=${c.properties.indicate} write=${c.properties.write} writeWithoutResponse=${c.properties.writeWithoutResponse}');
        }
      }
      if (mounted) setState(() {
        _report = report.toString();
        _services = services;
        _batteryLabel = battery;
        _status = 'GATT CONNECTED — ${services.length} services discovered. BLE only; OEM camera NOT connected.';
      });
    } catch (e) {
      try { await device.disconnect(); } catch (_) {}
      _connected = null;
      if (mounted) setState(() => _status = 'GATT connection/discovery failed: ${e.runtimeType}. OEM compatibility not proven.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show only named V03 candidates / the observed V03 manufacturer marker.
    // Do not present unrelated phones, earbuds or watches as glasses.
    final found = _found.values.where(_isV03Candidate).toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    return Scaffold(
      appBar: AppBar(title: Text(widget.g2Only ? 'EBOLA G2 PRO · \$500' : 'EBOLA G1 PRO · \$250'), backgroundColor: const Color(0xFFD00016), foregroundColor: Colors.white),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Built-in BLE diagnostics · read only', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('No OEM authentication, camera capture, characteristic writes or pairing bypass. Disconnects on exit.'),
        Text(widget.g2Only ? 'G2 name filter supports device suffixes. Manufacturer ID 3001 is a diagnostic hint only. Direct photo/video commands remain disabled.' : 'V03 candidate filter. Other BLE devices hidden.'),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _busy ? null : _oneTapConnect, icon: const Icon(Icons.link), label: Text(widget.g2Only ? 'SCAN & CONNECT G2 PRO' : 'ONE TAP CONNECT V03 PRO')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _busy ? null : _scan, icon: const Icon(Icons.bluetooth_searching), label: const Text('MANUAL BLE SCAN')),
        const SizedBox(height: 12),
        SelectableText(_status),
        Text('Glass battery: $_batteryLabel'),
        if (_report.isNotEmpty) OutlinedButton.icon(onPressed: _busy ? null : _copyReport, icon: const Icon(Icons.copy), label: const Text('COPY HARDWARE REPORT')),
        if (widget.g2Only) ...[
          const Divider(),
          const Text('Manual media import (temporary alternative): capture on your glasses using its supported app, export to your phone, then select the file in EBOLA Private Vault. This is not direct glass extraction. Check the signed-in account and save receipt. Existing phone copies are not automatically encrypted.'),
          OutlinedButton.icon(onPressed: _busy ? null : () => _openManualImport('photo'), icon: const Icon(Icons.photo_library_outlined), label: const Text('IMPORT SAVED PHOTO TO VAULT')),
          OutlinedButton.icon(onPressed: _busy ? null : () => _openManualImport('video'), icon: const Icon(Icons.video_library_outlined), label: const Text('IMPORT SAVED VIDEO TO VAULT')),
        ],
        const Divider(),
        ...found.map((result) {
          final name = _candidateLabel(result);
          final ids = result.advertisementData.manufacturerData.keys.join(', ');
          return Card(child: ListTile(
            title: Text(name),
            subtitle: Text('RSSI ${result.rssi} dBm · manufacturer IDs: ${ids.isEmpty ? 'none' : ids}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _busy ? null : () => _inspect(result),
          ));
        }),
        if (_services.isNotEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('GATT SERVICES / CHARACTERISTICS', style: TextStyle(fontWeight: FontWeight.bold))),
        ..._services.map((service) => Card(child: ExpansionTile(
          title: SelectableText('Service ${service.uuid}'),
          children: service.characteristics.map((c) => ListTile(
            title: SelectableText('${c.uuid}'),
            subtitle: Text('read=${c.properties.read} · notify=${c.properties.notify} · write=${c.properties.write}'),
          )).toList(),
        ))),
      ]),
    );
  }
}
