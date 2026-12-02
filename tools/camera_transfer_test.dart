import 'dart:async';
import 'dart:typed_data';

import '../lib/ebola_camera_transfer_guard.dart';

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> main() async {
  final running = StreamController<Map<String, dynamic>>.broadcast(sync: true);
  final actions = StreamController<Map<String, dynamic>>.broadcast(sync: true);
  final calls = <String>[];
  final guard = EbolaCameraTransferGuard(
    running.stream,
    actions.stream,
    timeout: const Duration(milliseconds: 150),
  );
  final task = guard.connect(
    enable: () async {
      calls.add('enable');
    },
    join: () async {
      calls.add('join');
    },
  );
  await Future<void>.delayed(Duration.zero);
  check(calls.join(',') == 'enable', 'must wait for fileSync before join');
  running.add({'fileSync': true});
  await Future<void>.delayed(Duration.zero);
  check(calls.join(',') == 'enable,join', 'join after readiness');
  var finished = false;
  final completion = task.then((_) {
    finished = true;
  });
  actions.add({'action': 'wifi_connection', 'status': 'prompt'});
  await Future<void>.delayed(Duration.zero);
  check(!finished, 'prompt is not success');
  actions.add({'action': 'wifi_connection', 'status': 'success'});
  await completion;
  check(finished, 'confirmed wifi completes');
  final task2 = guard.connect(
    enable: () async {
      running.add({'fileSync': true});
    },
    join: () async {
      actions.add({'action': 'wifi_connection', 'status': 'failed'});
    },
  );
  bool failed = false;
  try {
    await task2;
  } on StateError {
    failed = true;
  }
  check(failed, 'failed Wi-Fi must stop import');
  bool timedOut = false;
  try {
    await guard.connect(enable: () async {}, join: () async {});
  } on TimeoutException {
    timedOut = true;
  }
  check(timedOut, 'missing fileSync must time out');
  check(
    EbolaCameraTransferGuard.imageExtension(
          Uint8List.fromList([255, 216, 255, 224]),
        ) ==
        'jpg',
    'JPEG signature',
  );
  check(
    EbolaCameraTransferGuard.imageExtension(Uint8List.fromList([1, 2, 3])) ==
        null,
    'reject unknown bytes',
  );
  check(
    EbolaCameraTransferGuard.redactDevice('AA:BB:CC:DD:EE:FF') == '[device]',
    'redact device MAC',
  );
  await running.close();
  await actions.close();
  print('PASS camera transfer guard: 8 checks');
}
