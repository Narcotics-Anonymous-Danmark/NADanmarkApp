import 'package:na_cli/src/cli_context.dart';
import 'package:na_cli/src/fs/file_path.dart';
import 'package:na_cli/src/fs/file_text.dart';
import 'package:na_cli/src/fs/path_status.dart';
import 'package:na_cli/src/testing/test_level.dart';

final class TaggedLevels {
  const TaggedLevels({required this.context});

  static const String _testSuffix = '_test.dart';

  static final RegExp _tags = RegExp(r'@Tags\(\s*\[([^\]]*)\]');

  final CliContext context;

  Set<TestLevel> under({required final FilePath directory}) => Set.unmodifiable(
    _testFiles(directory: directory).expand(
      (final file) => switch (context.files.readText(path: file)) {
        TextRead(:final text) => _levelsOf(text: text),
        NoSuchFile() => const <TestLevel>[],
      },
    ),
  );

  Iterable<FilePath> _testFiles({required final FilePath directory}) => context
      .files
      .entries(directory: directory)
      .expand(
        (final entry) => switch (context.files.status(path: entry)) {
          PathStatus.directory => _testFiles(directory: entry),
          PathStatus.file =>
            entry.value.endsWith(_testSuffix) ? [entry] : const [],
          PathStatus.missing => const <FilePath>[],
        },
      );

  Iterable<TestLevel> _levelsOf({required final String text}) => _tags
      .allMatches(text)
      .expand(
        (final match) => switch (match.group(1)) {
          final String tags => TestLevel.values.where(
            (final level) =>
                tags.contains("'${level.name}'") ||
                tags.contains('"${level.name}"'),
          ),
          null => const <TestLevel>[],
        },
      );
}
