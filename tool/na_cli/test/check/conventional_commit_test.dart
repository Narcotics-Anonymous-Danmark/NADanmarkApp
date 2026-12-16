@Tags(['unit'])
library;

import 'package:na_cli/src/check/conventional_commit.dart';
import 'package:test/test.dart';

void main() {
  group('conventional subjects', () {
    test('accepts a plain feature', () {
      final result = _check.check(message: 'feat: add meetings');

      expect(result, isA<CommitMessageAccepted>());
    });

    test('accepts a scope', () {
      final result = _check.check(message: 'fix(meetings): handle empty list');

      expect(result, isA<CommitMessageAccepted>());
    });

    test('accepts a hyphenated scope with a breaking mark', () {
      final result = _check.check(
        message: 'refactor(na-kernel)!: rename LocalDate',
      );

      expect(result, isA<CommitMessageAccepted>());
    });

    test('accepts a body', () {
      final result = _check.check(message: 'chore: bump deps\n\nBody text');

      expect(result, isA<CommitMessageAccepted>());
    });
  });

  group('git generated subjects', () {
    test('accepts a merge subject', () {
      final result = _check.check(message: "Merge branch 'main' into feature");

      expect(result, isA<CommitMessageAccepted>());
    });

    test('accepts a revert subject', () {
      final result = _check.check(message: 'Revert "feat: add meetings"');

      expect(result, isA<CommitMessageAccepted>());
    });

    test('accepts a fixup subject', () {
      final result = _check.check(message: 'fixup! feat: add meetings');

      expect(result, isA<CommitMessageAccepted>());
    });
  });

  group('editor template', () {
    test('ignores comment lines', () {
      expect(
        _check.check(message: '# Please enter\nfeat: hello'),
        isA<CommitMessageAccepted>(),
      );
    });
  });

  group('invalid subjects', () {
    test('rejects an unknown type', () {
      final result = _check.check(message: 'feature: add');

      expect(result, isA<CommitMessageRejected>());
    });

    test('rejects an uppercase scope', () {
      final result = _check.check(message: 'feat(Meetings): add');

      expect(result, isA<CommitMessageRejected>());
    });

    test('rejects an empty subject', () {
      final result = _check.check(message: 'feat:');

      expect(result, isA<CommitMessageRejected>());
    });

    test('rejects a long subject', () {
      final result = _check.check(message: 'feat: ${'x' * 73}');

      expect(result, isA<CommitMessageRejected>());
    });

    test('rejects an empty message', () {
      final result = _check.check(message: '');

      expect(result, isA<CommitMessageRejected>());
    });
  });
}

const ConventionalCommit _check = ConventionalCommit();
