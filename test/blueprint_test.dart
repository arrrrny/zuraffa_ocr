// The federated blueprint is a release contract: this test pins the member
// layout, the lockstep family version, the endorsements, the kernel-only
// interface and the hardened launch CI, so a rename or a dropped platform
// cannot regress silently between releases.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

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

/// The files the shared mutation gate itself resolves for [args], asked of the
/// real CLI so this test pins the gate's answer and not a copy of its rules.
List<String> _gateScope(List<String> args) {
  final result = Process.runSync('dart', [
    'run',
    'zuraffa_mutation_gate:zmutation_gate',
    '--root',
    '.',
    ...args,
    '--list-scope',
    '--json',
  ]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  final output = result.stdout as String;
  final start = output.indexOf('{');
  expect(start, isNonNegative, reason: 'no JSON document in: $output');
  final doc = jsonDecode(output.substring(start)) as Map<String, dynamic>;
  return (doc['files'] as List).cast<String>();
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

    test('the app-facing package declares no default_package endorsements', () {
      // Issue #30 Option B: the OS adapters are intentionally pure-Dart
      // (no flutter.plugin.platforms), so zuraffa_ocr must not endorse them.
      // Runtime selection is the OcrModule registry path, not plugin resolution.
      expect(
        _endorsements(members[appName]!),
        isEmpty,
        reason:
            'zuraffa_ocr must not default_package a non-plugin adapter '
            '(#30 Option B)',
      );

      for (final platform in platformNames) {
        final sibling = members['${appName}_$platform']!;
        final flutter = sibling['flutter'];
        expect(
          flutter is YamlMap ? flutter['plugin'] : null,
          isNull,
          reason:
              '$platform is a pure-Dart adapter and must not declare '
              'flutter.plugin.platforms',
        );
      }

      final module = File('packages/$appName/lib/src/ocr_module.dart')
          .readAsStringSync();
      expect(
        module,
        contains('ocrPlatform'),
        reason:
            'OcrModule must resolve the process-wide registry when no '
            'platform is pinned',
      );
      expect(
        module,
        contains('PlatformOcrPort'),
        reason: 'OcrModule must wrap the resolved platform in the port',
      );
    });

    test('no manifest commits dependency_overrides', () {
      for (final entry in members.entries) {
        final overrides = entry.value['dependency_overrides'];
        expect(
          overrides,
          anyOf(isNull, isEmpty),
          reason: '${entry.key} pins a workspace member to one machine',
        );
      }
      // The root block carried the ZFA019-rejected `xml` pin that was removed;
      // a member-only loop would not notice it coming back.
      final root = loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
      expect(
        root['dependency_overrides'],
        anyOf(isNull, isEmpty),
        reason: 'the workspace root pins every member to one machine',
      );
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
      expect(mutation, contains('mode: sharded'));
      expect(File('scripts/local_ci.sh').existsSync(), isTrue);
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

  group('the mutation gate', () {
    test('mutation-scope.xml names exactly the hand-written sources', () {
      // The reusable PR workflow runs --auto-scope: the manifest is not the
      // sweep's universe there, but it IS the base the diff slice is compared
      // against. A manifest listing fewer files than discovery turns every
      // one of the missing entries into a "promotion", so every PR sweeps
      // them even when it touched no Dart source.
      expect(
        _gateScope(['--config', 'mutation-scope.xml']),
        _gateScope(['--auto-scope', '--auto-workspace']),
        reason: 'mutation-scope.xml drifted from --auto-scope discovery',
      );
      // Each call spawns `dart run` and pays a cold CLI compile on a fresh CI
      // checkout; the default 30 s budget is a flake on a loaded runner.
    }, timeout: Timeout.factor(3));

    test('the PR workflow reads the manifest, not the auto scope', () {
      // The auto scope is synthesized from files + <package> routing + the
      // root <command> only: it carries no <exclude>, so the equivalent-mutant
      // proof above never reaches the sweep and its mutants grade as
      // survivors. Reading the test-pinned manifest keeps the proof.
      final workflow = loadYaml(
        File('.github/workflows/mutation.yml').readAsStringSync(),
      ) as YamlMap;
      final job = (workflow['jobs'] as YamlMap)['mutation'] as YamlMap;
      final inputs = job['with'] as YamlMap;
      expect(
        inputs['auto-scope'],
        isFalse,
        reason: 'the auto scope drops the manifest <exclude> proofs',
      );
      expect(inputs['scope'], 'mutation-scope.xml');
    });

    test('the mutation engine the reusable workflow runs is declared', () {
      final root = loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
      final dev = root['dev_dependencies'] as YamlMap;
      expect(
        dev.keys,
        contains('zuraffa_mutation_test'),
        reason:
            'the pinned reusable workflow runs '
            '`dart run zuraffa_mutation_test`',
      );
      expect(
        dev.keys,
        isNot(contains('mutation_test')),
        reason: 'the gate runs the Zuraffa engine, not the upstream fork',
      );
    });
  });
}
