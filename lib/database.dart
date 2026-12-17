import 'dart:io';
import 'dart:typed_data';
import 'package:sqflite/sqflite.dart';
import 'queue.dart';

class VisitDatabase implements Store {
  late final Future<Database> _db = openDatabase(
    'fieldbook.db',
    version: 1,
    onCreate: (db, version) async {
      await db.execute('''CREATE TABLE visits(
        id INTEGER PRIMARY KEY AUTOINCREMENT, shop TEXT NOT NULL,
        outcome TEXT NOT NULL, note TEXT NOT NULL, photo BLOB,
        created INTEGER NOT NULL, synced INTEGER NOT NULL DEFAULT 0)''');
      await db.execute('CREATE INDEX queue ON visits(synced, id)');
      await db.execute(
        'CREATE TABLE server(id INTEGER PRIMARY KEY,shop TEXT,outcome TEXT,note TEXT,photo BLOB,created INTEGER)',
      );
    },
  );
  @override
  Future<void> save(
    String shop,
    String outcome,
    String note,
    Uint8List? photo,
  ) async {
    await (await _db).insert('visits', {
      'shop': shop,
      'outcome': outcome,
      'note': note,
      'photo': photo,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
  }

  @override
  Future<List<Row>> today() async {
    final now = DateTime.now();
    return (await _db).query(
      'visits',
      where: 'created >= ? AND created < ?',
      whereArgs: [
        DateTime(now.year, now.month, now.day).millisecondsSinceEpoch,
        DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch,
      ],
      orderBy: 'created DESC, id DESC',
    );
  }

  @override
  Future<List<Row>> pending() async => (await _db).query(
    'visits',
    columns: ['id'],
    where: 'synced=0',
    orderBy: 'id',
  );
  @override
  Future<void> acknowledge(int id) async {
    await (await _db).update(
      'visits',
      {'synced': 1},
      where: 'id=?',
      whereArgs: [id],
    );
  }

  bool simulateFailure = false;
  Future<void> upload(Row visit) async {
    if (simulateFailure) throw const SocketException('Demo outage');
    // Probe reachability without sending any visit data.
    final socket = await Socket.connect(
      'example.com',
      443,
      timeout: const Duration(seconds: 4),
    );
    socket.destroy();
    await (await _db).execute(
      '''INSERT OR IGNORE INTO server
        SELECT id,shop,outcome,note,photo,created FROM visits WHERE id=?''',
      [visit['id']],
    );
  }
}
