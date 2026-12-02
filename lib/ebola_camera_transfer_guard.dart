import 'dart:async';
import 'dart:typed_data';

/// Coordinates the hardware events required before downloading recorded media.
class EbolaCameraTransferGuard {
  final Stream<Map<String, dynamic>> runningStatus;
  final Stream<Map<String, dynamic>> actionResults;
  final Duration timeout;
  const EbolaCameraTransferGuard(
    this.runningStatus,
    this.actionResults, {
    this.timeout = const Duration(seconds: 45),
  });

  Future<void> connect({
    required Future<void> Function() enable,
    required Future<void> Function() join,
  }) async {
    await _wait(
      runningStatus,
      enable,
      (event) => event['fileSync'] == true ? 1 : 0,
      'file-sync mode',
    );
    await _wait(actionResults, join, (event) {
      if (event['action'] != 'wifi_connection') return 0;
      final status = event['status'];
      if (status == 'success') return 1;
      if (status == 'failed' || status == 'error' || status == 'disconnected') {
        return -1;
      }
      return 0;
    }, 'glass Wi-Fi connection');
  }

  Future<void> _wait(
    Stream<Map<String, dynamic>> stream,
    Future<void> Function() command,
    int Function(Map<String, dynamic>) classify,
    String stage,
  ) async {
    final done = Completer<void>();
    final sub = stream.listen(
      (event) {
        if (done.isCompleted) return;
        final status = classify(event);
        if (status > 0) done.complete();
        if (status < 0) done.completeError(StateError('$stage rejected'));
      },
      onError: (Object error, StackTrace trace) {
        if (!done.isCompleted) done.completeError(error, trace);
      },
      onDone: () {
        if (!done.isCompleted)
          done.completeError(StateError('$stage stream closed'));
      },
    );
    try {
      // Attach both futures before issuing the command so synchronous events
      // cannot be missed and terminal failures cannot become unhandled errors.
      await Future.wait<void>([
        done.future,
        Future<void>.sync(command),
      ], eagerError: true).timeout(
        timeout,
        onTimeout: () =>
            throw TimeoutException('$stage not confirmed', timeout),
      );
    } finally {
      await sub.cancel();
    }
  }

  static String? imageExtension(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255)
      return 'jpg';
    if (bytes.length >= 8 &&
        bytes[0] == 137 &&
        bytes[1] == 80 &&
        bytes[2] == 78 &&
        bytes[3] == 71 &&
        bytes[4] == 13 &&
        bytes[5] == 10 &&
        bytes[6] == 26 &&
        bytes[7] == 10)
      return 'png';
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP')
      return 'webp';
    return null;
  }

  static String redactDevice(String message) => message.replaceAll(
    RegExp(r'\b(?:[0-9a-f]{2}:){5}[0-9a-f]{2}\b', caseSensitive: false),
    '[device]',
  );
}
