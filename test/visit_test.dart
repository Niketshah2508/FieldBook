import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fieldbook/main.dart';
import 'package:fieldbook/database.dart';

class DemoDatabase extends VisitDatabase {
  final rows = <Map<String, Object?>>[];
  @override
  Future<List<Map<String, Object?>>> today() async => List.of(rows.reversed);
  @override
  Future<List<Map<String, Object?>>> pending() async =>
      rows.where((r) => r['synced'] == 0).toList();
  @override
  Future<void> acknowledge(int id) async {
    rows[id - 1]['synced'] = 1;
  }

  @override
  Future<void> upload(Map<String, Object?> visit) async {
    if (simulateFailure) throw Exception('offline');
  }

  @override
  Future<void> save(
    String shop,
    String outcome,
    String note,
    Uint8List? photo,
  ) async {
    rows.add({
      'id': rows.length + 1,
      'shop': shop,
      'outcome': outcome,
      'note': note,
      'photo': photo,
      'synced': 0,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
  }
}

void main() {
  testWidgets('log offline, reopen and sync', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final db = DemoDatabase()..simulateFailure = true;
    Widget app() => Fieldbook(db: db);
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    await t.tap(find.text('Log visit'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, 'Sunrise Market');
    await t.pumpAndSettle();
    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Follow up').last);
    await t.pumpAndSettle();
    await t.enterText(
      find.byType(TextFormField).last,
      'Return Friday with samples.',
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Save visit'));
    await t.pumpAndSettle();
    expect(find.text('Pending'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    expect(find.text('Sunrise Market'), findsOneWidget);
    await t.tap(find.byType(PopupMenuButton<bool>));
    await t.pumpAndSettle();
    await t.tap(find.text('Restore sync'));
    await t.pumpAndSettle();
    expect(find.text('Synced'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
