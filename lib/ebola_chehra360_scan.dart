import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shenai_sdk/pigeon.dart' show InitializationResult, InitializationSettings, Screen, MeasurementPreset;
import 'package:shenai_sdk/shenai_sdk.dart';
import 'package:shenai_sdk/shenai_view.dart';
import 'ebola_health_auth.dart';
import 'ebola_health_report.dart';

/// Private native SDK pilot. No embedded credentials, reports, or mock readings.
/// A mobile SDK key or mobile-scoped short-lived token is required.
class EbolaChehra360Scan extends StatefulWidget {
  const EbolaChehra360Scan({super.key, this.initialMode = 'face'});
  final String initialMode;

  @override
  State<EbolaChehra360Scan> createState() => _EbolaChehra360ScanState();
}

class _EbolaChehra360ScanState extends State<EbolaChehra360Scan>
    with WidgetsBindingObserver {
  Timer? _poll;
  bool _polling = false;
  double? _progress;
  DateTime? _started;
  Map<String, num> _report = {};
  String _mode = 'face';
  EbolaHealthSession? _scanSession;
  bool _saved = false;
  bool _savingReport = false;
  Future<void> _saveReport() async {
    if (_busy || _active || _savingReport || _saved || _scanSession == null || _report.isEmpty) return;
    final metrics = <String,Object?>{};
    const fields = <String,List<String>>{
      'Heart rate':['heart_rate','bpm'], 'Systolic BP estimate':['systolic_bp','mmHg'],
      'Diastolic BP estimate':['diastolic_bp','mmHg'], 'HRV SDNN':['hrv_sdnn','ms'],
      'HRV lnRMSSD':['hrv_lnrmssd',''], 'Breathing rate':['breathing_rate','breaths/min'],
      'Stress index':['stress_index',''], 'Parasympathetic activity':['parasympathetic_activity',''],
      'Cardiac workload':['cardiac_workload','mmHg/s'],
    };
    for(final e in fields.entries) {
      final value = _report[e.key];
      if(value != null && value.isFinite && value >= 0 && value < 100000) {
        metrics[e.value[0]] = {'value':value,'unit':e.value[1],'source':'camera estimate'};
      }
    }
    if(metrics.isEmpty) return;
    final agree = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Save to my encrypted Health Vault?'),
      content:Text('Save ${metrics.length} supported final readings to ${_scanSession!.userCode}. '
        'Only these numeric measurements are sent to EBOLA. No face photo or video.'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Consent & save')),
      ]));
    if (agree != true || !mounted) return;
    setState(()=>_savingReport = true);
    try {
      final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder:(_)=>
        EbolaHealthAuth(session:_scanSession,report:{'metrics':metrics})));
      if (mounted) setState((){_saved = saved == true; _message = _saved ?
        'Saved to your private Health Vault.' : 'Encrypted save not confirmed; verify account and server.';});
    } finally { if(mounted) setState(()=>_savingReport=false); }
  }
  bool _parked = false;
  bool _consent = false;
  String get _modeTitle => _mode == 'driver' ? 'DRIVE360' :
      _mode == 'mirror' ? 'MIRROR360' : 'CHEHRA360';
  bool get _canStart => _consent && !_busy && !_active && !_polling && !_savingReport &&
      (_mode != 'driver' || _parked);
  bool _busy = false;
  bool _active = false;
  bool _cancelled = false;
  bool _ownsSession = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    _mode = const ['face','driver','mirror'].contains(widget.initialMode) ? widget.initialMode : 'face';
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
    _poll?.cancel();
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
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _report = {};
      _scanSession = null; _saved = false;
      _cancelled = false;
      _message = 'Checking camera and scan license…';
    });
    var stage = 'camera permission';
    try {
      final permission = await Permission.camera.request();
      if (!mounted || _cancelled) return;
      if (!permission.isGranted) {
        setState(() => _message = permission.isPermanentlyDenied
          ? 'Camera permission blocked. Open Android camera settings below, allow Camera, then retry.'
          : 'Camera permission denied. Allow access to the phone camera and retry.');
        return;
      }
      stage = 'secure server authorization';
      setState(() => _message = 'Camera permission granted. Verifying EBOLA login and scan authorization…');
      final auth = await Navigator.of(context).push<EbolaHealthSession>(MaterialPageRoute(builder: (_) => const EbolaHealthAuth()));
      final key = auth?.token;
      if (!mounted || _cancelled) return;
      if (auth == null || key == null) { setState(() => _message = 'Authorization cancelled. Please sign in and retry.'); return; }
      stage = 'licensed camera SDK initialization';
      setState(() => _message = 'Authorization received. Starting the licensed phone-camera SDK…');
      _scanSession = EbolaHealthSession(userCode:auth.userCode, fullName:auth.fullName, binding:auth.binding);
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
        setState(() => _message = 'SDK initialization did not succeed (${result.toString().split('.').last}). Check mobile license, internet and device support.');
        return;
      }
      stage = 'measurement setup';
      await ShenaiSdk.setMeasurementPreset(MeasurementPreset.oneMinuteAllMetrics);
      if (!mounted || _cancelled) return;
      setState(() {
        _report = {};
        _progress = null;
        _active = true;
        _message = 'Camera ready. Follow the SDK instructions and press its Start button.';
      });
      _started = DateTime.now();
      _poll = Timer.periodic(const Duration(seconds: 1), (_) => unawaited(_tick()));
    } catch (_) {
      if (mounted) setState(() => _message = 'Unable to complete $stage. Check device support and internet, then retry.');
    } finally {
      if (!_active || _cancelled || !mounted) await _release();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stop() async {
    _cancelled = true;
    _poll?.cancel();
    if (_busy) return; // initialization owns cleanup until it returns
    if (!_active && !_ownsSession) return;
    setState(() { _active = false; _busy = true; });
    await _release();
    if (mounted) setState(() {
      _busy = false;
      _message = 'Scan closed. Start again when ready.'; _consent=false; _parked=false;
    });
  }

  Future<void> _tick() async {
    if (!_active || _polling || _cancelled || !mounted) return;
    _polling = true;
    try {
      if (DateTime.now().difference(_started!) > const Duration(minutes: 4)) {
        await _finishWith('Scan timed out. Improve front lighting and retry.', {});
        return;
      }
      final state = await ShenaiSdk.getMeasurementState();
      if (!_active || _cancelled || !mounted) return;
      if (state?.name == 'finished') {
        final r = await ShenaiSdk.getMeasurementResults();
        if (!_active || _cancelled || !mounted) return;
        if (r == null) return; // allow SDK result delivery until timeout
        final values = <String, num>{};
        void add(String name, num? v) { if (v != null && v.isFinite && v > 0) values[name] = v; }
        add('Heart rate', r.heart_rate_bpm);
        add('HRV SDNN', r.hrv_sdnn_ms);
        final ln = r.hrv_lnrmssd_ms;
        if (ln != null && ln.isFinite) values['HRV lnRMSSD'] = ln;
        add('Breathing rate', r.breathing_rate_bpm);
        add('Stress index', r.stress_index);
        final pa = r.parasympathetic_activity;
        if (pa != null && pa.isFinite && pa >= 0 && pa <= 100) values['Parasympathetic activity'] = pa;
        add('Systolic BP estimate', r.systolic_blood_pressure_mmhg);
        add('Diastolic BP estimate', r.diastolic_blood_pressure_mmhg);
        add('Cardiac workload', r.cardiac_workload_mmhg_per_sec);
        add('Estimated age', r.age_years);
        add('Estimated BMI', r.bmi_kg_per_m2);
        if (values.containsKey('Heart rate')) {
          final sbp = values['Systolic BP estimate'], dbp = values['Diastolic BP estimate'];
          if (sbp != null && dbp != null && sbp > dbp) add('Pulse pressure estimate', sbp-dbp);
          await _finishWith('Completed SDK measurement. Confirm important findings clinically.', values);
        } else { await _finishWith('No usable final result. Retry.', {}); }
        return;
      }
      if (state?.name == 'failed') { await _finishWith('Measurement failed. Retry with better conditions.', {}); return; }
      final progress = await ShenaiSdk.getMeasurementProgressPercentage();
      if (!_active || _cancelled || !mounted) return;
      setState(() {
        _progress = progress is num && progress.isFinite ? (progress / 100).clamp(0.0, 1.0).toDouble() : null;
        _message = switch (state?.name) {
          'notStarted' => 'Follow the SDK consent and START instructions.',
          'waitingForFace' => 'Look at the camera, uncover forehead.',
          'runningSignalBad' => 'Poor signal: improve front lighting and keep still.',
          'runningSignalBadDeviceUnstable' => 'Keep the phone stable.',
          'finalizing' => 'Final calculation in progress…',
          _ => 'Measuring — keep still and breathe normally.',
        };
      });
    } catch (_) {
      if (_active && !_cancelled && mounted) await _finishWith('SDK result unavailable. Retry.', {});
    } finally { _polling = false; if (mounted && !_active) setState(() {}); }
  }
  Future<void> _finishWith(String message, Map<String, num> values) async {
    _poll?.cancel();
    if (!mounted || _cancelled) return;
    setState(() { _active = false; _busy = true; _report = values; _message = message; _consent=false; _parked=false; });
    await _release();
    if (mounted) setState(() => _busy = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_ownsSession && (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden)) {
      unawaited(_stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelled = true;
    if (!_busy) unawaited(_release());
    _poll?.cancel();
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
              LinearProgressIndicator(value: _progress),
              Padding(padding: const EdgeInsets.all(8), child: Text(_message)),
              Padding(padding: const EdgeInsets.all(12),
                child: OutlinedButton(onPressed: _busy ? null : _stop,
                  child: const Text('END SCAN / CLOSE CAMERA'))),
            ])
          : ListView(padding: const EdgeInsets.all(22), children: [
              const Icon(Icons.face_retouching_natural, size: 82, color: Color(0xFFD00029)),
              const SizedBox(height: 12),
              Text('$_modeTitle private scan', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Text('Use your FRONT phone camera (not the glasses camera). Allow camera permission, sign in to your EBOLA account, then follow the licensed camera instructions. Not for diagnosis or treatment.'),
              const SizedBox(height: 16),
              const Text('Choose scan mode'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final entry in const {'face': 'Face AI', 'driver': 'Drive360', 'mirror': 'Mirror360'}.entries)
                  ChoiceChip(label: Text(entry.value), selected: _mode == entry.key,
                    onSelected: _busy ? null : (selected) {
                      if (!selected || _mode == entry.key) return;
                      setState(() { _mode = entry.key; _consent = false; _parked = false; _message = ''; _report = {}; _scanSession = null; _saved = false; });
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
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _consent,
                onChanged: _busy ? null : (value) => setState(() => _consent = value ?? false),
                title: const Text('I consent to camera processing for this scan.'),
                subtitle: const Text('The SDK requires an internet license check. Report stays on screen unless you explicitly consent to encrypted saving.'),
              ),
              FilledButton(onPressed: _canStart ? _start : null,
                child: Text(_busy ? 'PLEASE WAIT…' : 'START HEALTH SCAN')),
              if (_busy) const LinearProgressIndicator(),
              if (_message.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 16),
                child: Text(_message)),
              if (_scanSession != null) Text('Verified member: ${_scanSession!.fullName} • ${_scanSession!.userCode}'),
              if (_report.isNotEmpty && _scanSession != null)
                FilledButton.icon(onPressed: _busy || _saved || _savingReport ? null : _saveReport,
                  icon: const Icon(Icons.lock_outline),label: Text(_saved ? 'SAVED PRIVATELY' : 'SAVE MY ENCRYPTED REPORT')),
              EbolaHealthReport(values: _report),
              TextButton(onPressed: _busy ? null : openAppSettings,
                child: const Text('OPEN ANDROID CAMERA SETTINGS')),
            ]),
      ),
    ),
  );
}
