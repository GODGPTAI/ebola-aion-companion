import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Android media playback volume, not OEM camera BLE volume or microphone gain.
class EbolaMediaVolume extends StatefulWidget {
  const EbolaMediaVolume({super.key, required this.active});
  final bool active;
  @override
  State<EbolaMediaVolume> createState() => _EbolaMediaVolumeState();
}

class _EbolaMediaVolumeState extends State<EbolaMediaVolume> {
  static const _channel = MethodChannel('ebola.aion/media_volume');
  static const _neon = Color(0xFF39FF93);
  int _level = 0, _min = 0, _max = 0;
  bool _available = false, _fixed = false, _reading = false;
  bool _writing = false, _dragging = false;
  int? _pending;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _startRefresh();
  }

  @override
  void didUpdateWidget(covariant EbolaMediaVolume oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _startRefresh();
  }

  void _startRefresh() {
    _refreshTimer?.cancel();
    if (!widget.active) { _pending = null; _dragging = false; return; }
    unawaited(_read());
    _refreshTimer = Timer.periodic(const Duration(seconds: 3), (_) => unawaited(_read()));
  }

  void _accept(Map<Object?, Object?>? response) {
    if (!mounted) return;
    if (response == null) { setState(() => _available = false); return; }
    final low = response['min'], high = response['max'], level = response['level'];
    if (low is! int || high is! int || level is! int || high < low) {
      setState(() => _available = false);
      return;
    }
    setState(() {
      _available = true;
      _min = low;
      _max = high;
      _fixed = response['fixed'] == true;
      if (_pending == null && !_dragging) _level = level.clamp(low, high).toInt();
    });
  }

  Future<void> _read() async {
    if (!mounted || !widget.active || _reading || _writing || _dragging) return;
    _reading = true;
    try {
      final state = await _channel.invokeMapMethod<Object?, Object?>('get');
      if (mounted && !_dragging && !_writing) _accept(state);
    } catch (_) {
      if (mounted) setState(() => _available = false);
    } finally {
      _reading = false;
    }
  }

  Future<void> _set(int level) async {
    if (!widget.active || !_available || _fixed || !mounted) return;
    level = level.clamp(_min, _max).toInt();
    if (_level == level) return;
    setState(() => _level = level);
    _pending = level;
    if (_writing) return;
    _writing = true;
    try {
      while (mounted && widget.active && _pending != null) {
        final desired = _pending!;
        _pending = null;
        final state = await _channel.invokeMapMethod<Object?, Object?>('set', {'level': desired});
        if (mounted) _accept(state);
      }
    } catch (_) {
      _pending = null;
      if (mounted) setState(() => _available = false);
    } finally {
      _writing = false;
      if (!_dragging) unawaited(_read());
    }
  }

  @override
  void dispose() {
    _pending = null;
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.active && _available && !_fixed && _max > _min;
    final percent = _available && _max > _min ? (100 * (_level - _min) / (_max - _min)).round() : null;
    return SizedBox(width: 62, child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.volume_up_rounded, size: 22, color: _neon),
      SizedBox(height: 126, width: 50, child: RotatedBox(quarterTurns: 3,
        child: Slider(
          min: _min.toDouble(), max: _max > _min ? _max.toDouble() : _min.toDouble() + 1.0,
          value: _level.clamp(_min, _max).toDouble(),
          divisions: _max > _min ? _max - _min : null,
          activeColor: _neon,
          label: percent == null ? null : '$percent%',
          semanticFormatterCallback: (value) => 'Media volume ${value.round()} of $_max',
          onChangeStart: enabled ? (_) => _dragging = true : null,
          onChanged: enabled ? (value) => unawaited(_set(value.round())) : null,
          onChangeEnd: enabled ? (_) { _dragging = false; unawaited(_read()); } : null,
        ))),
      Text(percent == null ? '—' : '$percent%', style: const TextStyle(color: _neon, fontSize: 12, fontWeight: FontWeight.bold)),
      Text(_fixed ? 'Fixed' : 'Media', style: const TextStyle(color: Colors.white70, fontSize: 10)),
      if (!_available) TextButton(onPressed: widget.active ? _read : null, child: const Text('Retry', style: TextStyle(fontSize: 10))),
    ]));
  }
}
