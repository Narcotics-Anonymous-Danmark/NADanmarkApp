@Tags(['unit'])
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:custom_lint_builder/custom_lint_builder.dart';
import 'package:na_lints/src/plugin.dart';
import 'package:test/test.dart';

void main() {
  group('avoid_non_null_assertion', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _avoidNonNullAssertion);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(
        rule: _avoidNonNullAssertion,
      );

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(
        rule: _avoidNonNullAssertion,
      );

      expect(reported, fixture.markedLines(rule: _avoidNonNullAssertion));
    });
  });

  group('avoid_nullable_types', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _avoidNullableTypes);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(
        rule: _avoidNullableTypes,
      );

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(rule: _avoidNullableTypes);

      expect(reported, fixture.markedLines(rule: _avoidNullableTypes));
    });
  });

  group('avoid_bool_type', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _avoidBoolType);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(rule: _avoidBoolType);

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(rule: _avoidBoolType);

      expect(reported, fixture.markedLines(rule: _avoidBoolType));
    });
  });

  group('avoid_wildcard_switch', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _avoidWildcardSwitch);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(
        rule: _avoidWildcardSwitch,
      );

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(rule: _avoidWildcardSwitch);

      expect(reported, fixture.markedLines(rule: _avoidWildcardSwitch));
    });
  });

  group('avoid_comments', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _avoidComments);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(rule: _avoidComments);

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(rule: _avoidComments);

      expect(reported, fixture.markedLines(rule: _avoidComments));
    });
  });

  group('avoid_material_cupertino_import', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _avoidMaterialCupertinoImport);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(
        rule: _avoidMaterialCupertinoImport,
      );

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(
        rule: _avoidMaterialCupertinoImport,
      );

      expect(
        reported,
        fixture.markedLines(rule: _avoidMaterialCupertinoImport),
      );
    });
  });

  group('avoid_stateful_widget', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _avoidStatefulWidget);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(
        rule: _avoidStatefulWidget,
      );

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(rule: _avoidStatefulWidget);

      expect(reported, fixture.markedLines(rule: _avoidStatefulWidget));
    });
  });

  group('avoid_build_helper_methods', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _avoidBuildHelperMethods);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(
        rule: _avoidBuildHelperMethods,
      );

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(
        rule: _avoidBuildHelperMethods,
      );

      expect(reported, fixture.markedLines(rule: _avoidBuildHelperMethods));
    });
  });

  group('no_direct_datetime_now_or_timer', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _noDirectDatetimeNowOrTimer);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(
        rule: _noDirectDatetimeNowOrTimer,
      );

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(
        rule: _noDirectDatetimeNowOrTimer,
      );

      expect(reported, fixture.markedLines(rule: _noDirectDatetimeNowOrTimer));
    });
  });

  group('prefer_named_parameters', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _preferNamedParameters);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(
        rule: _preferNamedParameters,
      );

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(
        rule: _preferNamedParameters,
      );

      expect(reported, fixture.markedLines(rule: _preferNamedParameters));
    });
  });

  group('avoid_default_parameter_values', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _avoidDefaultParameterValues);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(
        rule: _avoidDefaultParameterValues,
      );

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(
        rule: _avoidDefaultParameterValues,
      );

      expect(reported, fixture.markedLines(rule: _avoidDefaultParameterValues));
    });
  });

  group('avoid_late', () {
    test('has fixtures', () {
      final fixture = _Fixture();

      final files = fixture.fixtureNames(rule: _avoidLate);

      expect(files, isNotEmpty);
    });

    test('compiles', () async {
      final fixture = _Fixture();

      final compileErrors = await fixture.compileErrors(rule: _avoidLate);

      expect(compileErrors, isEmpty);
    });

    test('reports the marked lines', () async {
      final fixture = _Fixture();

      final reported = await fixture.reportedLines(rule: _avoidLate);

      expect(reported, fixture.markedLines(rule: _avoidLate));
    });
  });

  test('every rule has an explicit group', () {
    final fixture = _Fixture();

    final names = fixture.ruleNames;

    expect(names, unorderedEquals(_coveredRules));
  });
}

const RuleName _avoidNonNullAssertion = RuleName('avoid_non_null_assertion');
const RuleName _avoidNullableTypes = RuleName('avoid_nullable_types');
const RuleName _avoidBoolType = RuleName('avoid_bool_type');
const RuleName _avoidWildcardSwitch = RuleName('avoid_wildcard_switch');
const RuleName _avoidComments = RuleName('avoid_comments');
const RuleName _avoidMaterialCupertinoImport = RuleName(
  'avoid_material_cupertino_import',
);
const RuleName _avoidStatefulWidget = RuleName('avoid_stateful_widget');
const RuleName _avoidBuildHelperMethods = RuleName(
  'avoid_build_helper_methods',
);
const RuleName _noDirectDatetimeNowOrTimer = RuleName(
  'no_direct_datetime_now_or_timer',
);
const RuleName _preferNamedParameters = RuleName('prefer_named_parameters');
const RuleName _avoidDefaultParameterValues = RuleName(
  'avoid_default_parameter_values',
);
const RuleName _avoidLate = RuleName('avoid_late');

const List<RuleName> _coveredRules = [
  _avoidNonNullAssertion,
  _avoidNullableTypes,
  _avoidBoolType,
  _avoidWildcardSwitch,
  _avoidComments,
  _avoidMaterialCupertinoImport,
  _avoidStatefulWidget,
  _avoidBuildHelperMethods,
  _noDirectDatetimeNowOrTimer,
  _preferNamedParameters,
  _avoidDefaultParameterValues,
  _avoidLate,
];

List<File> _fixturesUnder({required final String directory}) =>
    Directory(directory)
        .listSync(recursive: true)
        .whereType<File>()
        .where((final file) => file.path.endsWith('.dart'))
        .toList()
      ..sort((final a, final b) => a.path.compareTo(b.path));

Future<ResolvedUnitResult> _resolve({
  required final AnalysisContextCollection collection,
  required final File file,
}) async {
  final result = await collection
      .contextFor(file.path)
      .currentSession
      .getResolvedUnit(file.path);
  if (result is ResolvedUnitResult) {
    return result;
  }
  fail('Could not resolve ${file.path}: $result');
}

Set<LineNumber> _expectedLines({
  required final String source,
  required final RuleName rule,
}) {
  final marker = '// expect_${'lint'}: ${rule.value}';
  final lines = source.split('\n');
  return {
    for (var index = 0; index < lines.length; index++)
      if (lines[index].trim() == marker) LineNumber(index + 2),
  };
}

String _dartSdkPath() {
  final executable = File(Platform.resolvedExecutable).absolute.path;
  final separator = Platform.pathSeparator;
  final cache = '${separator}bin${separator}cache$separator';
  final cacheIndex = executable.indexOf(cache);
  if (cacheIndex >= 0) {
    return [
      executable.substring(0, cacheIndex),
      'bin',
      'cache',
      'dart-sdk',
    ].join(separator);
  }
  return File(executable).parent.parent.path;
}

String _fixturesRoot() {
  final cwd = Directory.current.path;
  return [
    '$cwd/test/fixtures',
    '$cwd/tool/na_lints/test/fixtures',
  ].firstWhere(
    (final path) => Directory(path).existsSync(),
    orElse: () => throw StateError(
      'fixtures not found from $cwd; run from the repo root or tool/na_lints',
    ),
  );
}

extension type const RuleName(String value) {}

extension type const LineNumber(int value) {}

extension type const FixtureName(String value) {}

final class _Fixture {
  factory _Fixture() => _Fixture._(fixturesRoot: _fixturesRoot());

  _Fixture._({required this.fixturesRoot})
    : _collection = AnalysisContextCollection(
        includedPaths: [fixturesRoot],
        sdkPath: _dartSdkPath(),
      );

  final String fixturesRoot;
  final AnalysisContextCollection _collection;

  Iterable<DartLintRule> get _rules => naLintRules.whereType<DartLintRule>();

  List<RuleName> get ruleNames => [
    for (final rule in _rules) RuleName(rule.code.name),
  ];

  List<FixtureName> fixtureNames({required final RuleName rule}) => [
    for (final file in _fixturesOf(rule: rule)) _nameOf(file: file),
  ];

  Future<List<String>> compileErrors({required final RuleName rule}) async {
    final errors = <String>[];
    for (final file in _fixturesOf(rule: rule)) {
      final unit = await _resolve(collection: _collection, file: file);
      errors.addAll([
        for (final diagnostic in unit.diagnostics)
          if (diagnostic.severity == Severity.error)
            '${_nameOf(file: file).value}: ${diagnostic.message}',
      ]);
    }
    return errors;
  }

  Future<Map<FixtureName, Set<LineNumber>>> reportedLines({
    required final RuleName rule,
  }) async {
    final lint = _lintOf(rule: rule);
    final reported = <FixtureName, Set<LineNumber>>{};
    for (final file in _fixturesOf(rule: rule)) {
      final unit = await _resolve(collection: _collection, file: file);
      final diagnostics = await lint.testRun(unit);
      reported[_nameOf(file: file)] = {
        for (final diagnostic in diagnostics)
          LineNumber(unit.lineInfo.getLocation(diagnostic.offset).lineNumber),
      };
    }
    return reported;
  }

  Map<FixtureName, Set<LineNumber>> markedLines({
    required final RuleName rule,
  }) => {
    for (final file in _fixturesOf(rule: rule))
      _nameOf(file: file): _expectedLines(
        source: file.readAsStringSync(),
        rule: rule,
      ),
  };

  DartLintRule _lintOf({required final RuleName rule}) =>
      _rules.singleWhere((final lint) => lint.code.name == rule.value);

  List<File> _fixturesOf({required final RuleName rule}) =>
      _fixturesUnder(directory: '$fixturesRoot/${rule.value}');

  FixtureName _nameOf({required final File file}) =>
      FixtureName(file.path.substring(fixturesRoot.length + 1));
}
