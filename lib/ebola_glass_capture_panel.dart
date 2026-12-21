// Persistent controls for the existing OEM camera owner. No SDK calls here.
import 'package:flutter/material.dart';

class EbolaGlassCapturePanel extends StatelessWidget {
  const EbolaGlassCapturePanel({
    super.key,
    required this.connected,
    required this.consent,
    required this.busy,
    required this.videoRequested,
    required this.voiceActive,
    required this.onConsent,
    required this.onPhoto,
    required this.onAiPhoto,
    required this.onStartVideo,
    required this.onStopVideo,
    required this.onSync,
    required this.onVoice,
  });

  final bool connected, consent, busy, videoRequested, voiceActive;
  final ValueChanged<bool>? onConsent;
  final VoidCallback onPhoto, onAiPhoto, onStartVideo, onStopVideo, onSync, onVoice;

  static const red = Color(0xFFD00029);

  @override
  Widget build(BuildContext context) {
    final ready = connected && consent && !busy;
    final idle = ready && !videoRequested;
    final status = !connected
        ? 'Connect G1 camera SDK to enable capture.'
        : !consent
            ? 'Enable camera & media to capture.'
            : busy
                ? 'Glass operation in progress…'
                : videoRequested
                    ? 'Video start requested • stop, then sync media.'
                    : 'Camera connected • ready to capture.';
    Widget action(String id, String text, IconData icon, VoidCallback? callback,
        {bool primary = false}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          child: OutlinedButton(
            key: ValueKey(id),
            onPressed: callback,
            style: OutlinedButton.styleFrom(
              backgroundColor: primary && callback != null ? red : Colors.white,
              foregroundColor: primary ? Colors.white : red,
              disabledForegroundColor: const Color(0xFF756B70),
              side: BorderSide(color: callback == null ? const Color(0xFFE0D9DC) : red),
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 18),
              const SizedBox(width: 4),
              Flexible(child: Text(text, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
            ]),
          ),
        ),
      );
    }
    return Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Expanded(child: Text('GLASS CAMERA', style: TextStyle(
                color: red, fontWeight: FontWeight.w900, fontSize: 14))),
              const Text('Allow camera', style: TextStyle(fontSize: 12)),
              SizedBox(height: 34, child: Switch(
                key: const ValueKey('glass-consent'), value: consent, onChanged: onConsent)),
            ]),
            Text(status, key: const ValueKey('glass-capture-status'),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 11)),
            const SizedBox(height: 4),
            Row(children: [
              action('glass-photo', 'Capture Photo', Icons.photo_camera, idle ? onPhoto : null, primary: true),
              action('glass-ai-photo', 'AI Photo', Icons.auto_awesome, idle ? onAiPhoto : null),
            ]),
            Row(children: [
              action('glass-start-video', 'Start Video', Icons.videocam, idle ? onStartVideo : null, primary: true),
              action('glass-stop-video', 'Stop Video', Icons.stop_circle_outlined, ready && videoRequested ? onStopVideo : null),
            ]),
            Row(children: [
              action('glass-sync', 'Sync Media', Icons.cloud_download_outlined, idle ? onSync : null),
              action('glass-voice', voiceActive ? 'Voice ON' : 'Voice', Icons.mic, (ready || voiceActive) && !busy ? onVoice : null),
            ]),
          ]),
        ),
      ),
    );
  }
}
