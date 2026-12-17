import 'dart:async';
import 'dart:typed_data';

typedef Row = Map<String, Object?>;

abstract interface class Store {
  Future<List<Row>> pending();
  Future<void> acknowledge(int id);
  Future<List<Row>> today();
  Future<void> save(String shop, String outcome, String note, Uint8List? photo);
}

class SyncQueue {
  SyncQueue(this.store, this.send, this.refresh);
  final Store store;
  final Future<void> Function(Row) send;
  final Future<void> Function() refresh;
  Timer? _timer;
  int _seconds = 5;
  bool failed = false, _closed = false, _running = false, _again = false;
  Future<void> run() async {
    if (_closed) return;
    if (_running) {
      _again = true;
      return;
    }
    _timer?.cancel();
    _running = true;
    var retry = false;
    try {
      for (final visit in await store.pending()) {
        if (_closed) return;
        try {
          await send(visit).timeout(const Duration(seconds: 10));
          await store.acknowledge(visit['id'] as int);
        } catch (_) {
          retry = true;
        }
      }
    } catch (_) {
      retry = true;
    } finally {
      failed = retry;
      _running = false;
      if (!_closed) {
        if (_again) {
          _again = false;
          _timer = Timer(Duration.zero, run);
        } else if (retry) {
          _timer = Timer(Duration(seconds: _seconds), run);
          _seconds = (_seconds * 2).clamp(5, 60);
        } else {
          _seconds = 5;
        }
        await refresh();
      }
    }
  }

  void dispose() {
    _closed = true;
    _timer?.cancel();
  }
}
