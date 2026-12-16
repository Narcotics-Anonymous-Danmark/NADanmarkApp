@Tags(['unit'])
library;

import 'package:na_cli/src/check/layer_rules.dart';
import 'package:na_cli/src/check/package_manifest.dart';
import 'package:na_cli/src/workspace/workspace_member.dart';
import 'package:test/test.dart';

import '../support/builders.dart';

void main() {
  group('a compliant workspace', () {
    test('has no violations', () {
      final fixture = _Fixture.workspace(
        members: const {
          PackageName('na_kernel'): [
            PackageName('meta'),
            PackageName('collection'),
            PackageName('unorm_dart'),
          ],
          PackageName('na_ports'): [
            PackageName('na_kernel'),
            PackageName('flutter_riverpod'),
          ],
          PackageName('na_design'): [
            PackageName('flutter'),
            PackageName('na_kernel'),
            PackageName('flutter_svg'),
            PackageName('path_parsing'),
          ],
          PackageName('na_l10n'): [
            PackageName('flutter'),
            PackageName('flutter_localizations'),
            PackageName('intl'),
          ],
          PackageName('na_testing'): [
            PackageName('na_kernel'),
            PackageName('flutter_test'),
            PackageName('test'),
          ],
          PackageName('feature_meetings'): [
            PackageName('na_kernel'),
            PackageName('na_ports'),
            PackageName('go_router'),
          ],
          PackageName('feature_home'): [
            PackageName('feature_meetings'),
            PackageName('feature_media_player'),
          ],
          PackageName('adapter_bmlt'): [
            PackageName('na_kernel'),
            PackageName('na_ports'),
            PackageName('http'),
          ],
          PackageName('na_app'): [
            PackageName('feature_meetings'),
            PackageName('adapter_bmlt'),
          ],
        },
      );

      expect(fixture.reasons, isEmpty);
    });
  });

  group('layer dependencies', () {
    test('kernel may only use sdk-level packages', () {
      final fixture = _Fixture.member(
        name: const PackageName('na_kernel'),
        dependencies: const [PackageName('http')],
      );

      expect(fixture.reasons, ['may not depend on http']);
    });

    test('features never depend on adapters or unrelated features', () {
      final fixture = _Fixture.member(
        name: const PackageName('feature_x'),
        dependencies: const [
          PackageName('adapter_bmlt'),
          PackageName('feature_y'),
        ],
      );

      expect(fixture.reasons, [
        'may not depend on adapter_bmlt',
        'may not depend on feature_y',
      ]);
    });

    test('adapters never depend on features, design or other adapters', () {
      final fixture = _Fixture.member(
        name: const PackageName('adapter_a'),
        dependencies: const [
          PackageName('feature_x'),
          PackageName('na_design'),
          PackageName('adapter_b'),
        ],
      );

      expect(fixture.reasons, hasLength(3));
    });

    test('testing never depends on adapters or features', () {
      final fixture = _Fixture.member(
        name: const PackageName('na_testing'),
        dependencies: const [PackageName('adapter_a')],
      );

      expect(fixture.reasons, hasLength(1));
    });

    test('nobody depends on na_app, even in dev dependencies', () {
      final fixture = _Fixture.member(
        name: const PackageName('na_lints'),
        devDependencies: const [PackageName('na_app')],
      );

      expect(fixture.reasons, ['depends on na_app']);
    });
  });

  group('workspace membership', () {
    test('members need workspace resolution and no own lock file', () {
      final fixture = _Fixture.member(
        name: const PackageName('na_lints'),
        resolution: _Resolution.missing,
        lockFile: LockFilePresence.present,
      );

      expect(fixture.reasons, [
        'lacks "resolution: workspace"',
        'has its own pubspec.lock',
      ]);
    });
  });
}

enum _Resolution { workspace, missing }

final class _Fixture {
  factory _Fixture.workspace({
    required Map<PackageName, List<PackageName>> members,
  }) => _Fixture._(
    manifests: [
      for (final MapEntry(key: name, value: dependencies) in members.entries)
        _manifest(name: name, dependencies: dependencies),
    ],
  );

  factory _Fixture.member({
    required PackageName name,
    List<PackageName> dependencies = const [],
    List<PackageName> devDependencies = const [],
    _Resolution resolution = _Resolution.workspace,
    LockFilePresence lockFile = LockFilePresence.absent,
  }) => _Fixture._(
    manifests: [
      _manifest(
        name: name,
        dependencies: dependencies,
        devDependencies: devDependencies,
        resolution: resolution,
        lockFile: lockFile,
      ),
    ],
  );

  const _Fixture._({required List<PackageManifest> manifests})
    : _manifests = manifests;

  final List<PackageManifest> _manifests;

  Iterable<String> get reasons => const LayerRules()
      .violations(manifests: _manifests)
      .map((final violation) => violation.reason);

  static PackageManifest _manifest({
    required PackageName name,
    required List<PackageName> dependencies,
    List<PackageName> devDependencies = const [],
    _Resolution resolution = _Resolution.workspace,
    LockFilePresence lockFile = LockFilePresence.absent,
  }) {
    final parse = PackageManifest.parse(
      pubspecText: aPubspec(
        name: name.value,
        dependencies: [for (final package in dependencies) package.value],
        devDependencies: [
          for (final package in devDependencies) package.value,
        ],
        resolution: switch (resolution) {
          _Resolution.workspace => 'workspace',
          _Resolution.missing => '',
        },
      ),
      lockFile: lockFile,
    );
    return switch (parse) {
      PackageManifestParsed(:final manifest) => manifest,
      PackageManifestRejected(:final reason) => throw StateError(reason),
    };
  }
}
