import 'package:flutter_test/flutter_test.dart';
import '../tool/check_sync.dart' as check;

void main() {
  test('only failed visits retry automatically', check.main);
}
