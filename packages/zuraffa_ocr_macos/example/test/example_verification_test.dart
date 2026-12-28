import 'package:test/test.dart';

import '../bin/zuraffa_ocr_macos_example.dart' as example;

void main() {
  test('example runner verifies REQ-07 offline', () async {
    await example.main();
  });
}
