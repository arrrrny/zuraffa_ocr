import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:image/image.dart' as img;
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';
import 'package:zuraffa_ocr_android/zuraffa_ocr_android.dart';
import 'package:zuraffa_ocr_ios/zuraffa_ocr_ios.dart';
import 'package:zuraffa_ocr_macos/zuraffa_ocr_macos.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

void main() {
  runApp(const ZuraffaOcrExampleApp());
}

/// Interactive offline demo showcasing the v8 `zuraffa_ocr` API across the
/// domain archetypes, `OcrService`, `OcrModule`, `UnwiredOcrPort`, and the
/// federated OS adapters backed by scripted fake channels.
class ZuraffaOcrExampleApp extends StatelessWidget {
  const ZuraffaOcrExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: Color(0xFFF7F8FA),
        child: SafeArea(child: OcrDemoHomePage()),
      ),
    );
  }
}

class OcrDemoHomePage extends StatefulWidget {
  const OcrDemoHomePage({super.key});

  @override
  State<OcrDemoHomePage> createState() => _OcrDemoHomePageState();
}

class _OcrDemoHomePageState extends State<OcrDemoHomePage> {
  static const List<String> _backends = <String>[
    'android',
    'ios',
    'macos',
    'unwired',
  ];

  final List<String> _logs = <String>[];
  String _selectedBackend = 'android';
  bool _running = false;

  Uint8List _samplePngBytes() {
    final image = img.Image(width: 8, height: 8);
    return Uint8List.fromList(img.encodePng(image));
  }

  OcrPlatform _buildFakePlatform(String backend) {
    Future<Object?> fakeInvoke(String method, Map<String, Object?> args) async {
      if (method == OcrWire.methodRecognize) {
        return <String, Object?>{
          OcrWire.keyText: 'Invoice #1042\nTotal: \$42.00',
          OcrWire.keyLanguage: 'en-US',
          OcrWire.keyBlocks: <Map<String, Object?>>[
            <String, Object?>{
              OcrWire.keyText: 'Invoice #1042',
              OcrWire.keyConfidence: 0.98,
              OcrWire.keyLanguage: 'en-US',
              OcrWire.keyRect: <String, Object?>{
                OcrWire.keyLeft: 12,
                OcrWire.keyTop: 8,
                OcrWire.keyWidth: 180,
                OcrWire.keyHeight: 24,
              },
            },
            <String, Object?>{
              OcrWire.keyText: 'Total: \$42.00',
              OcrWire.keyConfidence: 0.95,
              OcrWire.keyLanguage: 'en-US',
              OcrWire.keyRect: <String, Object?>{
                OcrWire.keyLeft: 12,
                OcrWire.keyTop: 40,
                OcrWire.keyWidth: 160,
                OcrWire.keyHeight: 24,
              },
            },
          ],
        };
      }
      return null;
    }

    return switch (backend) {
      'android' => createAndroidOcrPlatform(
        channel: AndroidOcrChannel(invoke: fakeInvoke),
      ),
      'ios' => createIosOcrPlatform(channel: IosOcrChannel(invoke: fakeInvoke)),
      'macos' => createMacosOcrPlatform(
        channel: MacosOcrChannel(invoke: fakeInvoke),
      ),
      _ => const UnavailableOcrPlatform(),
    };
  }

  Future<void> _runScenario() async {
    setState(() {
      _running = true;
      _logs.clear();
    });

    final zfaContext = ZfaContext.root();
    final lines = <String>[];

    // 1. Domain value + companions (REQ-01).
    final request = OcrRequest(
      imageBytes: _samplePngBytes(),
      languages: const ['en-US'],
      fast: false,
    );
    final decodedRequest = OcrRequest.fromWire(request.toWire()).valueOrNull;
    lines.add(
      'REQ-01 wire round-trip: ${decodedRequest == request ? "OK" : "FAIL"} '
      '(${OcrRequestFields.all.length} fields, '
      'lens=${OcrRequest.lenses.fast.get(request)})',
    );

    // 2. UnwiredOcrPort typed failure (REQ-02).
    final unwired = OcrService(port: const UnwiredOcrPort());
    final unwiredResult = await unwired.recognize(request, context: zfaContext);
    lines.add(
      'UnwiredOcrPort: err=${unwiredResult.errorOrNull?.code ?? "none"}',
    );

    // 3. OcrModule over selected federated adapter channel (REQ-02).
    final platform = _buildFakePlatform(_selectedBackend);
    final module = OcrModule(platform: platform);
    await module.start(zfaContext);
    final recognition = await module.service!.recognize(
      request,
      context: zfaContext,
    );
    if (recognition.isOk) {
      final result = recognition.valueOrNull!;
      lines.add(
        'OcrModule($_selectedBackend): "${result.text.replaceAll('\n', ' / ')}" '
        '(${result.blocks.length} blocks, lang=${result.language})',
      );
    } else {
      lines.add(
        'OcrModule($_selectedBackend): err=${recognition.errorOrNull?.code}',
      );
    }
    await module.stop();
    await resetOcrPlatformForTesting();

    if (!mounted) return;
    setState(() {
      _logs.addAll(lines);
      _running = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'zuraffa_ocr (v8) Offline Demo',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final backend in _backends)
                GestureDetector(
                  onTap: () => setState(() => _selectedBackend = backend),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _selectedBackend == backend
                          ? const Color(0xFF3949AB)
                          : const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      backend,
                      style: TextStyle(
                        color: _selectedBackend == backend
                            ? const Color(0xFFFFFFFF)
                            : const Color(0xFF111827),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: _running ? null : _runScenario,
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: _running
                    ? const Color(0xFF9CA3AF)
                    : const Color(0xFF3949AB),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Run Offline OCR Demo',
                style: TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFFFF),
                border: Border.all(color: const Color(0xFFD1D5DB)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.builder(
                itemCount: _logs.length,
                itemBuilder: (context, index) => Text(
                  _logs[index],
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontFamily: 'monospace',
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
