import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'ebola_krishna_media_send.dart';
import 'ebola_spatial_intelligence.dart';
import 'ebola_contextual_workspace.dart';

/// Local playback and explicit private Vault save; no background upload.
class EbolaMediaPreview extends StatefulWidget {
  const EbolaMediaPreview({super.key, required this.file, required this.isVideo, this.ownerCode});
  final String? ownerCode;
  final File file;
  final bool isVideo;

  @override
  State<EbolaMediaPreview> createState() => _EbolaMediaPreviewState();
}

class _EbolaMediaPreviewState extends State<EbolaMediaPreview> {
  VideoPlayerController? _player;
  String? _error;
  int _quarterTurns = 0;

  @override
  void initState() {
    super.initState();
    if (widget.isVideo) _loadVideo();
  }

  Future<void> _loadVideo() async {
    final controller = VideoPlayerController.file(widget.file);
    _player = controller;
    try {
      await controller.initialize();
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) setState(() => _error =
          'This file cannot be decoded by the phone video player: ${error.runtimeType}');
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _player;
    return Scaffold(
      appBar: AppBar(title: Text(widget.isVideo ? 'Glass Video' : 'Glass Photo'),
          backgroundColor: const Color(0xFF151A26), foregroundColor: Colors.white,
          actions: [IconButton(tooltip: 'Contextual functions', icon: const Icon(Icons.auto_awesome), onPressed: () async {
            await _player?.pause();
            if (!context.mounted) return;
            Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => EbolaContextualWorkspace(initialGroup: widget.isVideo ? 'video' : 'photo')));
          }), IconButton(tooltip: 'Save media to encrypted private Vault', icon: const Icon(Icons.lock_person_outlined),
            onPressed: () async {
              await _player?.pause();
              if (!context.mounted) return;
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => EbolaKrishnaMediaSend(file: widget.file, isVideo: widget.isVideo)));
            }), if (!widget.isVideo) IconButton(tooltip: 'Rotate photo', icon: const Icon(Icons.rotate_right),
            onPressed: () => setState(() => _quarterTurns = (_quarterTurns + 1) % 4))]),
      bottomNavigationBar: !widget.isVideo && widget.ownerCode != null
          ? SafeArea(child: Padding(padding: const EdgeInsets.all(12),
              child: FilledButton.icon(
                icon: const Icon(Icons.view_in_ar),
                label: const Text('CREATE 3D FOR EBOLAVERSE'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => EbolaGlassSpatialStudio(photo: widget.file,
                    ownerCode: widget.ownerCode!))),
              ))) : null,
      backgroundColor: const Color(0xFF090B12),
      body: Center(child: Padding(
        padding: const EdgeInsets.all(16),
        child: widget.isVideo
            ? Column(mainAxisSize: MainAxisSize.min, children: [
                if (_error != null) Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                if (_error == null && (controller == null || !controller.value.isInitialized))
                  const CircularProgressIndicator(),
                if (_error == null && controller != null && controller.value.isInitialized) ...[
                  AspectRatio(aspectRatio: controller.value.aspectRatio,
                      child: VideoPlayer(controller)),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () async {
                      if (controller.value.isPlaying) {
                        await controller.pause();
                      } else {
                        await controller.play();
                      }
                      if (mounted) setState(() {});
                    },
                    icon: Icon(controller.value.isPlaying ? Icons.pause : Icons.play_arrow),
                    label: Text(controller.value.isPlaying ? 'Pause' : 'Play'),
                  ),
                ],
              ])
            : RotatedBox(quarterTurns: _quarterTurns, child: Image.file(widget.file, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const Text('Photo file could not be decoded', style: TextStyle(color: Colors.white))),),
      )),
    );
  }
}
