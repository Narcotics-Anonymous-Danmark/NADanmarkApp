@Tags(['unit'])
library;

import 'package:na_cli/src/coverage/lcov_document.dart';
import 'package:na_cli/src/coverage/lcov_parser.dart';
import 'package:na_cli/src/coverage/lcov_path_rewriter.dart';
import 'package:na_cli/src/coverage/lcov_record.dart';
import 'package:na_cli/src/coverage/lcov_writer.dart';
import 'package:na_cli/src/fs/file_path.dart';
import 'package:test/test.dart';

import '../support/builders.dart';

void main() {
  group('parse', () {
    test('reads the SF record', () {
      final document = _parser.parse(text: aLcovFile(hits: {1: 1, 2: 0, 3: 4}));

      expect(document.records.single.file.value, 'lib/a.dart');
    });

    test('counts the DA records', () {
      final document = _parser.parse(text: aLcovFile(hits: {1: 1, 2: 0, 3: 4}));

      expect(document.records.single.linesFound, 3);
      expect(document.records.single.linesHit, 2);
    });
  });

  group('merge', () {
    test('keeps one record per file', () {
      final merged = _merged;

      expect(merged.records, hasLength(2));
    });

    test('takes the highest hits per line', () {
      final record = _merged.records.firstWhere(
        (final r) => r.file.value == 'lib/a.dart',
      );

      expect(record.hits[const LineNumber(2)], const HitCount(3));
      expect(record.linesFound, 3);
      expect(record.linesHit, 2);
    });

    test('computes the percentage over all files', () {
      expect(_merged.percent, closeTo(50, 0.01));
    });
  });

  group('write', () {
    test('writes LF and LH from the hits', () {
      final document = _parser.parse(text: aLcovFile(hits: {1: 1, 2: 0}));

      final text = const LcovWriter().write(document: document);

      expect(
        text,
        contains('SF:lib/a.dart\nDA:1,1\nDA:2,0\nLF:2\nLH:1\nend_of_record'),
      );
    });
  });

  group('rewrite', () {
    test('rewrites relative and absolute paths to repo-relative', () {
      final document = _parser.parse(
        text:
            '${aLcovFile()}'
            '${aLcovFile(file: '/repo/packages/core/na_kernel/lib/c.dart')}'
            '${aLcovFile(file: '/elsewhere/lib/d.dart')}',
      );

      final rewritten =
          const LcovPathRewriter(
            repoRoot: FilePath('/repo'),
          ).rewrite(
            document: document,
            packageDirectory: const FilePath('/repo/packages/core/na_kernel'),
          );

      expect(rewritten.records.map((final r) => r.file.value), [
        'packages/core/na_kernel/lib/a.dart',
        'packages/core/na_kernel/lib/c.dart',
        '/elsewhere/lib/d.dart',
      ]);
    });
  });

  group('empty document', () {
    test('reports 100 percent', () {
      expect(const LcovDocument(records: []).percent, 100);
    });
  });
}

const LcovParser _parser = LcovParser();

final LcovDocument _merged = LcovDocument.merge(
  documents: [
    _parser.parse(text: aLcovFile(hits: {1: 1, 2: 0})),
    _parser.parse(text: aLcovFile(hits: {2: 3, 5: 0})),
    _parser.parse(
      text: aLcovFile(file: 'lib/b.dart', hits: {1: 0}),
    ),
  ],
);
