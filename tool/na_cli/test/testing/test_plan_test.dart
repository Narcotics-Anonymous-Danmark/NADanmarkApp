@Tags(['unit'])
library;

import 'package:na_cli/src/check/package_manifest.dart';
import 'package:na_cli/src/fs/file_path.dart';
import 'package:na_cli/src/testing/test_job.dart';
import 'package:na_cli/src/testing/test_level.dart';
import 'package:na_cli/src/testing/test_options.dart';
import 'package:na_cli/src/testing/test_plan.dart';
import 'package:na_cli/src/testing/test_tool.dart';
import 'package:na_cli/src/workspace/workspace_member.dart';
import 'package:test/test.dart';

import '../support/builders.dart';

void main() {
  group('levels', () {
    test('default to unit', () {
      expect(TestLevel.fromWords(words: const []), [TestLevel.unit]);
    });

    test('"all" expands to every level', () {
      expect(TestLevel.fromWords(words: const ['all']), TestLevel.values);
    });
  });

  group('unit jobs', () {
    test('run in every member with unit tests', () {
      final fixture = _Fixture();

      expect(fixture.jobs.map((final j) => j.label), [
        'na_kernel:unit',
        'na_design:unit',
        'adapter_y:unit',
      ]);
    });

    test('use dart for plain packages and flutter for flutter ones', () {
      final jobs = _Fixture().jobs;

      expect(jobs[0].tool, TestTool.dart);
      expect(jobs[1].tool, TestTool.flutter);
    });

    test('run the tagged tests', () {
      final jobs = _Fixture().jobs;

      expect(jobs[0].commands.single.display, 'dart test --tags unit');
      expect(jobs[1].commands.single.display, 'flutter test --tags unit');
    });
  });

  group('other levels', () {
    test('widget jobs only target flutter packages', () {
      final fixture = _Fixture(levels: const [TestLevel.widget]);

      expect(fixture.jobs.map((final j) => j.label), ['na_design:widget']);
    });

    test('widget jobs skip packages without widget tests', () {
      final fixture = _Fixture(levels: const [TestLevel.widget]);

      expect(
        fixture.jobs.map((final j) => j.label),
        isNot(contains('adapter_y:widget')),
      );
    });

    test('acceptance and e2e are not per-package jobs', () {
      final fixture = _Fixture(
        levels: const [TestLevel.acceptance, TestLevel.e2e],
      );

      expect(fixture.jobs, isEmpty);
    });
  });

  group('--package', () {
    test('filters members', () {
      final fixture = _Fixture(
        filter: const OnlyPackage(name: PackageName('na_kernel')),
      );

      expect(fixture.jobs.map((final j) => j.label), ['na_kernel:unit']);
    });
  });

  group('coverage', () {
    test('adds a collection and a format command for dart', () {
      final fixture = _Fixture(options: _withCoverage);

      expect(fixture.jobs[0].commands, hasLength(2));
    });

    test('collects raw dart coverage per package', () {
      final fixture = _Fixture(options: _withCoverage);

      expect(
        fixture.jobs[0].commands[0].display,
        contains('--coverage=/repo/packages/na_kernel/coverage/raw/unit'),
      );
    });

    test('formats dart coverage to lcov from the repo root', () {
      final fixture = _Fixture(options: _withCoverage);

      final format = fixture.jobs[0].commands[1];

      expect(
        format.display,
        'dart run coverage:format_coverage --lcov '
        '--packages=/repo/.dart_tool/package_config.json '
        '--report-on=/repo/packages/na_kernel/lib '
        '--in=/repo/packages/na_kernel/coverage/raw/unit '
        '-o /repo/coverage/na_kernel.unit.lcov.info',
      );
      expect(format.workingDirectory.value, '/repo');
    });

    test('writes lcov directly for flutter', () {
      final fixture = _Fixture(options: _withCoverage);

      expect(
        fixture.jobs[1].commands.single.display,
        'flutter test --tags unit --coverage '
        '--coverage-path /repo/coverage/na_design.unit.lcov.info',
      );
    });
  });

  group('--file', () {
    test('runs only that file in the owning package', () {
      final fixture = _Fixture(
        levels: const [TestLevel.widget],
        scope: const SingleFile(
          path: FilePath('/repo/packages/na_design/test/w_test.dart'),
        ),
      );

      final job = fixture.jobs.single;

      expect(job.label, 'na_design:widget');
      expect(job.commands.single.display, 'flutter test test/w_test.dart');
      expect(
        job.commands.single.workingDirectory.value,
        '/repo/packages/na_design',
      );
    });

    test('outside every package plans nothing', () {
      final fixture = _Fixture(
        scope: const SingleFile(path: FilePath('/elsewhere/x_test.dart')),
      );

      expect(fixture.jobs, isEmpty);
    });
  });

  group('--name', () {
    test('passes through as --plain-name for dart', () {
      final jobs = _Fixture(options: _named).jobs;

      expect(
        jobs[0].commands.single.display,
        'dart test --tags unit --plain-name parses',
      );
    });

    test('passes through as --plain-name for flutter', () {
      final jobs = _Fixture(options: _named).jobs;

      expect(
        jobs[1].commands.single.display,
        'flutter test --tags unit --plain-name parses',
      );
    });
  });

  group('--update-goldens', () {
    test('does not reach unit runs', () {
      final unit = _Fixture(options: _updateGoldens).jobs;

      expect(unit[0].commands.single.display, 'dart test --tags unit');
      expect(unit[1].commands.single.display, 'flutter test --tags unit');
    });

    test('reaches flutter widget runs', () {
      final fixture = _Fixture(
        levels: const [TestLevel.widget],
        options: _updateGoldens,
      );

      expect(
        fixture.jobs.single.commands.single.display,
        'flutter test --tags widget --update-goldens',
      );
    });

    test('reaches flutter acceptance runs', () {
      expect(
        _updateGoldens.passThroughArguments(
          tool: TestTool.flutter,
          level: TestLevel.acceptance,
        ),
        ['--update-goldens'],
      );
    });
  });
}

const TestOptions _withCoverage = TestOptions(
  coverage: CoverageCollection.on,
  nameFilter: AnyName(),
  goldens: GoldenPolicy.keep,
);

const TestOptions _named = TestOptions(
  coverage: CoverageCollection.off,
  nameFilter: PlainName(text: 'parses'),
  goldens: GoldenPolicy.keep,
);

const TestOptions _updateGoldens = TestOptions(
  coverage: CoverageCollection.off,
  nameFilter: AnyName(),
  goldens: GoldenPolicy.update,
);

final class _Fixture {
  _Fixture({
    final List<TestLevel> levels = const [TestLevel.unit],
    final PackageFilter filter = const AllPackages(),
    final TestScope scope = const WholeSuite(),
    final TestOptions options = TestOptions.plain,
  }) : jobs = const TestPlan().jobs(
         candidates: [
           _candidate(name: 'na_kernel'),
           _candidate(name: 'na_design', deps: ['flutter']),
           _candidate(name: 'na_lints', tagged: const {}),
           _candidate(
             name: 'adapter_y',
             deps: ['flutter'],
             tagged: const {TestLevel.unit},
           ),
         ],
         levels: levels,
         filter: filter,
         scope: scope,
         options: options,
         coverageDir: const FilePath('/repo/coverage'),
         repoRoot: const FilePath('/repo'),
       );

  final List<TestJob> jobs;

  static TestCandidate _candidate({
    required final String name,
    final List<String> deps = const [],
    final Set<TestLevel> tagged = const {TestLevel.unit, TestLevel.widget},
  }) => TestCandidate(
    member: WorkspaceMember(
      name: PackageName(name),
      directory: FilePath('/repo/packages/$name'),
    ),
    manifest:
        (PackageManifest.parse(
                  pubspecText: aPubspec(name: name, dependencies: deps),
                  lockFile: LockFilePresence.absent,
                )
                as PackageManifestParsed)
            .manifest,
    taggedLevels: tagged,
  );
}
