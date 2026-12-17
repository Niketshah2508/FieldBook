import 'dart:async';
import 'dart:typed_data';
import 'dart:io';
import 'package:fieldbook/queue.dart';

class MemoryStore implements Store {
  final rows = <Row>[
    {'id': 1},
    {'id': 2},
  ];
  @override
  Future<List<Row>> pending() async => List.of(rows);
  @override
  Future<void> acknowledge(int id) async =>
      rows.removeWhere((r) => r['id'] == id);
  @override
  Future<List<Row>> today() => pending();
  @override
  Future<void> save(
    String shop,
    String outcome,
    String note,
    Uint8List? photo,
  ) async => throw UnimplementedError();
}

Future<void> main() async {
  final store = MemoryStore();
  final attempts = <int>[];
  final done = Completer<void>();
  final queue = SyncQueue(
    store,
    (row) async {
      attempts.add(row['id'] as int);
      if (attempts.length == 1) throw Exception('offline');
    },
    () async {
      if (store.rows.isEmpty && !done.isCompleted) done.complete();
    },
  );
  try {
    await queue.run();
    if (!queue.failed || store.rows.single['id'] != 1) {
      throw StateError('Failed visit lost or next visit blocked');
    }
    await done.future.timeout(const Duration(seconds: 8));
    if (queue.failed || attempts.join(',') != '1,2,1') {
      throw StateError('Unexpected attempts: $attempts');
    }
    await queue.run();
    if (attempts.length != 3) throw StateError('Sent acknowledged visit again');
    stdout.writeln(
      'PASS: failed item retained, next item sent, automatic retry succeeded, no duplicates.',
    );
  } finally {
    queue.dispose();
  }
}
