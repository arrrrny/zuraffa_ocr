// The federated blueprint is a release contract: this test pins the member
// layout, the lockstep family version, the endorsements, the kernel-only
// interface and the hardened launch CI, so a rename or a dropped platform
// cannot regress silently between releases.
import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

List<String> _scopeManifestFiles(String path) => RegExp(
      r'<file>([^<]+)</file>',
    )
        .allMatches(File(path).readAsStringSync())
        .map((match) => match.group(1)!)
        .toList()
      ..sort();

const String appName = 'zuraffa_ocr';
const String interfaceName = 'zuraffa_ocr_platform_interface';
const List<String> platformNames = ['android', 'ios', 'macos'];

Map<String, YamlMap> _members() {
  final members = <String, YamlMap>{};
  for (final entity in Directory('packages').listSync()) {
    if (entity is! Directory) continue;
    final pubspec = File('${entity.path}/pubspec.yaml');
    if (!pubspec.existsSync()) continue;
    final doc = loadYaml(pubspec.readAsStringSync()) as YamlMap;
    members['${doc['name']}'] = doc;
  }
  return members;
}

Map<String, String> _endorsements(YamlMap app) {
  final flutter = app['flutter'];
  final plugin = flutter is YamlMap ? flutter['plugin'] : null;
  final platforms = plugin is YamlMap ? plugin['platforms'] : null;
  if (platforms is! YamlMap) return const {};
  return {
    for (final entry in platforms.entries)
      if (entry.value is YamlMap && entry.value['default_package'] is String)
        '${entry.key}': '${entry.value['default_package']}',
  };
}

void main() {
  final members = _members();

  group('federated blueprint', () {
    test('every family member is present', () {
      expect(members.keys, contains(appName));
      expect(members.keys, contains(interfaceName));
      for (final platform in platformNames) {
        expect(members.keys, contains('${appName}_$platform'));
      }
    });

    test('the family is in lockstep', () {
      final versions = members.values.map((doc) => doc['version']).toSet();
      expect(versions, hasLength(1), reason: 'members publish together');
      expect(versions.single, isNotNull);
    });

    test('the app-facing package endorses every platform member', () {
      expect(_endorsements(members[appName]!), {
        for (final platform in platformNames) platform: '${appName}_$platform',
      });
    });

    test('no member commits dependency_overrides', () {
      for (final entry in members.entries) {
        final overrides = entry.value['dependency_overrides'];
        expect(
          overrides,
          anyOf(isNull, isEmpty),
          reason: '${entry.key} pins a workspace member to one machine',
        );
      }
    });

    test('the platform interface is kernel-only and carries a token', () {
      final dependencies = members[interfaceName]!['dependencies'];
      expect(dependencies, isA<YamlMap>());
      expect((dependencies as YamlMap).keys, ['zuraffa_core']);

      final sources = Directory('packages/$interfaceName/lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .map((file) => file.readAsStringSync())
          .join('\n');
      expect(
        sources.contains('verifyToken') && sources.contains('_interfaceToken'),
        isTrue,
        reason: 'the interface must carry its contract token and verify it',
      );
    });

    test('the launch CI is a SHA-pinned caller of the reusable gates', () {
      final ci = File('.github/workflows/ci.yml').readAsStringSync();
      expect(
        ci,
        contains(
          'arrrrny/zuraffa_ci/.github/workflows/'
          'reusable-federated-plugin.yml@',
        ),
      );
      final unpinned = RegExp(r'uses:\s*([^\s#]+)')
          .allMatches(ci)
          .map((match) => match.group(1)!)
          .where((action) => !RegExp(r'@[0-9a-f]{40}$').hasMatch(action));
      expect(unpinned, isEmpty);

      final mutation = File('.github/workflows/mutation.yml')
          .readAsStringSync();
      expect(
        mutation,
        contains(
          'arrrrny/zuraffa_mutation_gate/.github/workflows/'
          'reusable-mutation.yml@',
        ),
      );
      expect(mutation, contains('mode: diff'));
      expect(File('scripts/local_ci.sh').existsSync(), isTrue);
    });

    test('the workspace declares the mutation engine the gate executes', () {
      final root = loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
      final dev = root['dev_dependencies'] as YamlMap;
      expect(
        dev.keys,
        contains('zuraffa_mutation_test'),
        reason: 'the reusable workflow runs `dart run zuraffa_mutation_test`',
      );
      expect(
        dev.keys,
        isNot(contains('mutation_test')),
        reason: 'the maintained fork replaces the abandoned mutation_test',
      );
    });

    test('the curated scope manifest matches --auto-scope discovery', () async {
      final result = await Process.run('dart', <String>[
        'run',
        'zuraffa_mutation_gate:zmutation_gate',
        '--auto-scope',
        '--auto-workspace',
        '--list-scope',
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      final discovered = (result.stdout as String)
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.endsWith('.dart'))
          .toList()
        ..sort();
      expect(discovered, isNotEmpty);
      expect(_scopeManifestFiles('mutation-scope.xml'), discovered);
    });

    test('the workspace resolves every member by path', () {
      final root = loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
      expect(
        (root['workspace'] as YamlList).map((entry) => '$entry'),
        containsAll([for (final name in members.keys) 'packages/$name']),
      );
      for (final entry in members.entries) {
        expect(
          entry.value['resolution'],
          'workspace',
          reason: '${entry.key} must resolve through the workspace',
        );
      }
    });
  });
}
