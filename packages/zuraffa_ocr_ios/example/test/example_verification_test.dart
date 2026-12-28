import 'package:test/test.dart';

import '../bin/zuraffa_ocr_ios_example.dart' as example;

void main() {
  test('example runner verifies REQ-06 offline', () async {
    await example.main();
  });
}
