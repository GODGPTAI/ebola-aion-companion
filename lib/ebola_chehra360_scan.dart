import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shenai_sdk/pigeon.dart' show InitializationResult, InitializationSettings, Screen;
import 'package:shenai_sdk/shenai_sdk.dart';
import 'package:shenai_sdk/shenai_view.dart';

/// Private native SDK pilot. No embedded credentials, reports, or mock readings.
/// A mobile SDK key or mobile-scoped short-lived token is required.
class EbolaChehra360Scan extends StatefulWidget {
  const EbolaChehra360Scan({super.key});

  @override
  State<EbolaChehra360Scan> createState() => _EbolaChehra360ScanState();
}

class _EbolaChehra360ScanState extends State<EbolaChehra360Scan>
    with WidgetsBindingObserver {
  final _credential = TextEditingController();
  String _mode = 'face';
  bool _parked = false;
  bool _consent = false;
  String get _modeTitle => _mode == 'driver' ? 'DRIVE360' :
      _mode == 'mirror' ? 'MIRROR360' : 'CHEHRA360';
  bool get _canStart => _consent && !_busy && !_active &&
      (_mode != 'driver' || _parked);
  bool _busy = false;
  bool _active = false;
  bool _cancelled = false;
  bool _ownsSession = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  // Use a fresh opaque profile so disabling history cannot erase a shared
  // user's previous measurements.
  String _profile() {
    final random = Random.secure();
    return List.generate(24, (_) => random.nextInt(256).toRadixString(16)
        .padLeft(2, '0')).join();
  }

  Future<void> _release() async {
    if (!_ownsSession) return;
    _ownsSession = false;
    try {
      await ShenaiSdk.deinitialize();
    } catch (_) {
      // Do not log credentials or health data.
    }
  }

  Future<void> _start() async {
    if (!_canStart) return;
    final key = _credential.text.trim();
    if (key.isEmpty || key.startsWith('ska_')) {
      setState(() => _message = 'Enter a Mobile SDK key or mobile scan token, not an Admin API key.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _cancelled = false;
      _message = 'Checking camera and scan license…';
    });
    try {
      final permission = await Permission.camera.request();
      if (!mounted || _cancelled) return;
      if (!permission.isGranted) {
        setState(() => _message = 'Camera permission denied. Enable it in Android app settings and retry.');
        return;
      }
      _credential.clear();
      _ownsSession = true;
      final result = await ShenaiSdk.initialize(key, _profile(),
        settings: InitializationSettings(
          localMemoryEnabled: false,
          uiFlowScreens: [
            Screen.disclaimer.index, Screen.measurement.index, Screen.results.index,
          ],
        ),
      );
      if (!mounted || _cancelled) return;
      if (result != InitializationResult.success) {
        setState(() => _message = 'Scan license or initialization failed. Check mobile key and internet; retry.');
        return;
      }
      setState(() {
        _active = true;
        _message = '';
      });
    } catch (_) {
      if (mounted) setState(() => _message = 'Unable to initialize face scan. Check device support and internet.');
    } finally {
      if (!_active || _cancelled || !mounted) await _release();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stop() async {
    _cancelled = true;
    if (_busy) return; // initialization owns cleanup until it returns
    if (!_active && !_ownsSession) return;
    setState(() { _active = false; _busy = true; });
    await _release();
    if (mounted) setState(() {
      _busy = false;
      _message = 'Scan closed. Enter a valid credential to start again.';
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(_stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelled = true;
    if (!_busy) unawaited(_release());
    _credential.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy && !_active,
    child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('$_modeTitle • HEALTH AI'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close scan',
          onPressed: _busy ? null : () async {
            await _stop();
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ),
      body: SafeArea(
        child: _active
          ? Column(children: [
              const Padding(padding: EdgeInsets.all(10),
                child: Text('Keep your face still with light in front. Follow SDK instructions. Not a diagnosis.')),
              Expanded(child: ShenaiView()),
              Padding(padding: const EdgeInsets.all(12),
                child: OutlinedButton(onPressed: _busy ? null : _stop,
                  child: const Text('END SCAN / CLOSE CAMERA'))),
            ])
          : ListView(padding: const EdgeInsets.all(22), children: [
              const Icon(Icons.face_retouching_natural, size: 82, color: Color(0xFFE9002E)),
              const SizedBox(height: 12),
              Text('$_modeTitle private scan', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Text('Use your phone camera. The licensed SDK guides positioning, signal quality and shows available results. Not for diagnosis or treatment.'),
              const SizedBox(height: 16),
              const Text('Choose scan mode'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final entry in const {'face': 'Face AI', 'driver': 'Drive360', 'mirror': 'Mirror360'}.entries)
                  ChoiceChip(label: Text(entry.value), selected: _mode == entry.key,
                    onSelected: _busy ? null : (selected) {
                      if (!selected || _mode == entry.key) return;
                      setState(() { _mode = entry.key; _consent = false; _parked = false; _message = ''; });
                    }),
              ]),
              if (_mode == 'driver') ...[
                const Text('Pre-trip wellness check only. Park safely and switch off the vehicle before scanning. No fatigue, alertness or fitness-to-drive determination.'),
                CheckboxListTile(value: _parked, onChanged: _busy ? null : (value) => setState(() => _parked = value ?? false),
                  title: const Text('Vehicle is parked and switched off')),
              ],
              if (_mode == 'mirror')
                const Text('Use a supported phone or tablet mounted at eye level beside the mirror. Look directly into its camera, not the reflection. Dedicated smart-mirror hardware is not yet verified.'),
              const SizedBox(height: 16),
              TextField(controller: _credential, enabled: !_busy,
                obscureText: true, enableSuggestions: false, autocorrect: false,
                decoration: const InputDecoration(border: OutlineInputBorder(),
                  labelText: 'Mobile SDK key / scan token', helperText: 'Private pilot only; not saved by this app.')),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _consent,
                onChanged: _busy ? null : (value) => setState(() => _consent = value ?? false),
                title: const Text('I consent to camera processing for this scan.'),
                subtitle: const Text('The SDK requires an internet license check. No report is uploaded by this app.'),
              ),
              FilledButton(onPressed: _canStart ? _start : null,
                child: Text(_busy ? 'PLEASE WAIT…' : 'START EASY SCAN')),
              if (_busy) const LinearProgressIndicator(),
              if (_message.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 16),
                child: Text(_message)),
              TextButton(onPressed: _busy ? null : openAppSettings,
                child: const Text('Android camera settings')),
            ]),
      ),
    ),
  );
}
