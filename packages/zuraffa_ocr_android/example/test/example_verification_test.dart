import 'package:test/test.dart';

import '../bin/zuraffa_ocr_android_example.dart' as example;

void main() {
  test('example runner verifies REQ-05 offline', () async {
    await example.main();
  });
}
