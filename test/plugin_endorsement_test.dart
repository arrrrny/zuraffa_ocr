// Regression test for arrrrny/zuraffa_ocr#30.
//
// `zuraffa_ocr` used to declare
// `flutter.plugin.platforms.{android,ios,macos}.default_package` pointing at
// `zuraffa_ocr_android` / `_ios` / `_macos`. Those siblings are intentionally
// pure-Dart adapters (registry-based runtime selection, no Flutter plugin
// metadata), so Flutter's resolver emitted three missing-plugin warnings.
//
// Invariant: any `default_package` that zuraffa_ocr endorses must name a
// workspace package that is itself a Flutter plugin for the same OS. A dangling
// default_package is exactly the #30 defect; removing the endorsement (or
// making the sibling a real plugin) must keep this test green.
import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

/// Workspace member package names, relative to the repository root.
const _members = <String>[
  'zuraffa_ocr',
  'zuraffa_ocr_platform_interface',
  'zuraffa_ocr_android',
  'zuraffa_ocr_ios',
  'zuraffa_ocr_macos',
];

YamlMap _pubspec(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: 'missing pubspec: $path');
  final doc = loadYaml(file.readAsStringSync());
  return doc as YamlMap;
}

/// Resolves a workspace package name to its pubspec path; fails when the name
/// is not a workspace member (a dangling endorsement to an unknown package is
/// itself a defect, not something to guess about).
String _memberPubspec(String root, String name) {
  for (final member in _members) {
    final candidate = '$root/packages/$member/pubspec.yaml';
    if ((_pubspec(candidate)['name'] as String?) == name) return candidate;
  }
  return fail(
    'zuraffa_ocr endorses "$name" as a default plugin, but it is not a '
    'workspace member — refusing to guess whether it is a real plugin.',
  );
}

void main() {
  test('#30: zuraffa_ocr default_package targets are plugins for that OS', () {
    final root = Directory.current.path;
    final endorser =
        _pubspec('$root/packages/zuraffa_ocr/pubspec.yaml')['flutter']
            as YamlMap?;
    if (endorser == null) return; // not a plugin package — nothing to dangle

    final plugin = endorser['plugin'];
    if (plugin is! YamlMap) return;
    final platforms = plugin['platforms'];
    if (platforms is! YamlMap) return;

    for (final entry in platforms.entries) {
      final os = entry.key as String;
      final platformDef = entry.value as YamlMap;
      final defaultPackage = platformDef['default_package'];
      if (defaultPackage == null) continue;

      final targetName = defaultPackage as String;
      final targetPubspec = _memberPubspec(root, targetName);

      final targetFlutter = _pubspec(targetPubspec)['flutter'];
      final targetPlugin = targetFlutter is YamlMap
          ? targetFlutter['plugin']
          : null;
      final targetPlatforms = targetPlugin is YamlMap
          ? targetPlugin['platforms']
          : null;
      expect(
        targetPlatforms is YamlMap && targetPlatforms.containsKey(os),
        isTrue,
        reason:
            'zuraffa_ocr references "$targetName" as the default $os plugin, '
            'but $targetName is not a Flutter plugin for $os '
            '(no flutter.plugin.platforms.$os) — the #30 dangling default_package.',
      );
    }
  });
}
