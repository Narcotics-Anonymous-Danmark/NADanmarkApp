@Tags(['unit'])
library;

import 'package:na_cli/src/coverage/coverage_markdown.dart';
import 'package:na_cli/src/coverage/coverage_policy.dart';
import 'package:na_cli/src/coverage/coverage_report.dart';
import 'package:na_cli/src/coverage/glob_pattern.dart';
import 'package:na_cli/src/coverage/lcov_document.dart';
import 'package:na_cli/src/coverage/lcov_parser.dart';
import 'package:na_cli/src/fs/file_path.dart';
import 'package:na_cli/src/workspace/workspace_member.dart';
import 'package:test/test.dart';

import '../support/builders.dart';

void main() {
  group('coverage.yaml', () {
    test('parses the merged minimum', () {
      expect(_Fixture().policy.mergedMinimum.value, 80);
    });

    test('parses the feature default', () {
      expect(_Fixture().policy.featureDefault.value, 95);
    });

    test('parses the adapter default', () {
      expect(_Fixture().policy.adapterDefault.value, 80);
    });

    test('requires a floor for listed packages', () {
      final policy = _Fixture().policy;

      expect(
        policy.floorFor(package: const PackageName('na_kernel')),
        isA<FloorRequired>(),
      );
    });

    test('requires no floor for unlisted tools', () {
      final policy = _Fixture().policy;

      expect(
        policy.floorFor(package: const PackageName('na_cli')),
        isA<FloorNone>(),
      );
    });

    test('applies the feature default to features', () {
      final policy = _Fixture().policy;

      expect(
        policy.floorFor(package: const PackageName('feature_x')),
        isA<FloorRequired>().having(
          (final floor) => floor.minimum,
          'minimum',
          const Percent(95),
        ),
      );
    });

    test('applies the adapter default to adapters', () {
      final policy = _Fixture().policy;

      expect(
        policy.floorFor(package: const PackageName('adapter_x')),
        isA<FloorRequired>().having(
          (final floor) => floor.minimum,
          'minimum',
          const Percent(80),
        ),
      );
    });

    test('rejects malformed yaml', () {
      expect(
        CoveragePolicy.parse(yamlText: 'merged: [unclosed'),
        isA<CoveragePolicyRejected>(),
      );
    });
  });

  group('glob patterns', () {
    test('match generated files at the top', () {
      expect(
        const GlobPattern('**/*.g.dart').match(path: 'lib/x.g.dart'),
        GlobMatch.matches,
      );
    });

    test('match generated files deep down', () {
      expect(
        const GlobPattern(
          '**/*.g.dart',
        ).match(path: 'packages/a/lib/deep/x.g.dart'),
        GlobMatch.matches,
      );
    });

    test('differ from hand-written files', () {
      expect(
        const GlobPattern('**/*.g.dart').match(path: 'lib/x.dart'),
        GlobMatch.differs,
      );
    });

    test('match generated folders', () {
      expect(
        const GlobPattern(
          '**/generated/**',
        ).match(path: 'lib/generated/a.dart'),
        GlobMatch.matches,
      );
    });
  });

  group('report', () {
    test('lists the packages by name', () {
      final report = _Fixture().evaluate();

      expect(report.packages.map((final p) => p.package.value), [
        'adapter_bmlt',
        'feature_meetings',
        'na_kernel',
      ]);
    });

    test('excludes generated files from the total', () {
      final report = _Fixture().evaluate();

      expect(report.total.value, closeTo(75, 0.01));
    });

    test('reports offenders against floors', () {
      final report = _Fixture().evaluate();

      expect(report.offences.map((final o) => o.scope), [
        'merged',
        'adapter_bmlt',
        'na_kernel',
      ]);
    });
  });

  group('markdown', () {
    test('has a header', () {
      final markdown = _Fixture().render();

      expect(markdown, contains('| Package | Lines | Coverage | Status |'));
    });

    test('marks packages above their floor as ok', () {
      final markdown = _Fixture().render();

      expect(markdown, contains('| feature_meetings | 2/2 | 100.0% | ok |'));
    });

    test('marks packages below their floor', () {
      final markdown = _Fixture().render();

      expect(markdown, contains('| na_kernel | 3/4 | 75.0% | below floor |'));
    });

    test('marks the merged total below its floor', () {
      final markdown = _Fixture().render();

      expect(markdown, contains('| **merged** |  | 75.0% | below floor |'));
    });
  });
}

final class _Fixture {
  factory _Fixture() => _Fixture._(
    policy: switch (CoveragePolicy.parse(
      yamlText: aCoverageYaml(packages: const {'na_kernel': 95}),
    )) {
      CoveragePolicyParsed(:final policy) => policy,
      CoveragePolicyRejected(:final reason) => throw StateError(reason),
    },
    merged: LcovDocument.merge(
      documents: [
        const LcovParser().parse(
          text:
              '${aLcovFile(file: '$_kernel/a.dart', hits: _kernelHits)}'
              '${aLcovFile(file: '$_feature/m.dart', hits: {1: 1, 2: 1})}'
              '${aLcovFile(file: '$_adapter/b.dart', hits: {1: 1, 2: 0})}'
              '${aLcovFile(file: '$_adapter/gen.g.dart', hits: {1: 0, 2: 0})}',
        ),
      ],
    ),
  );

  const _Fixture._({required this.policy, required LcovDocument merged})
    : _merged = merged;

  static const String _kernel = 'packages/core/na_kernel/lib';
  static const String _feature = 'packages/features/feature_meetings/lib';
  static const String _adapter = 'packages/adapters/adapter_bmlt/lib';
  static const Map<int, int> _kernelHits = {1: 1, 2: 1, 3: 1, 4: 0};
  static const List<WorkspaceMember> _members = [
    WorkspaceMember(
      name: PackageName('na_kernel'),
      directory: FilePath('/repo/packages/core/na_kernel'),
    ),
    WorkspaceMember(
      name: PackageName('feature_meetings'),
      directory: FilePath('/repo/packages/features/feature_meetings'),
    ),
    WorkspaceMember(
      name: PackageName('adapter_bmlt'),
      directory: FilePath('/repo/packages/adapters/adapter_bmlt'),
    ),
  ];

  final CoveragePolicy policy;
  final LcovDocument _merged;

  CoverageReport evaluate() => CoverageReport.evaluate(
    merged: _merged,
    policy: policy,
    members: _members,
    repoRoot: const FilePath('/repo'),
  );

  String render() => const CoverageMarkdown().render(report: evaluate());
}
