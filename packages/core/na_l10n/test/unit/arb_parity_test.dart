@Tags(['unit'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ARB files', () {
    test('every Danish key is defined in English', () {
      final fixture = _Fixture();

      final danish = fixture.keysOf(arb: _Arb.danish);
      final english = fixture.keysOf(arb: _Arb.english);

      expect(danish.difference(english), isEmpty);
    });

    test('every English key is defined in Danish', () {
      final fixture = _Fixture();

      final danish = fixture.keysOf(arb: _Arb.danish);
      final english = fixture.keysOf(arb: _Arb.english);

      expect(english.difference(danish), isEmpty);
    });
  });
}

extension type const _ArbFileName(String value) {}

enum _Arb {
  danish(file: _ArbFileName('app_da.arb')),
  english(file: _ArbFileName('app_en.arb'))
  ;

  const _Arb({required this.file});

  final _ArbFileName file;
}

final class _Fixture {
  factory _Fixture() {
    final cwd = Directory.current;
    final candidates = [cwd, Directory('${cwd.path}/packages/core/na_l10n')];
    return _Fixture._(
      root: candidates.firstWhere(
        (dir) => File(
          '${dir.path}/lib/l10n/${_Arb.danish.file.value}',
        ).existsSync(),
        orElse: () => throw StateError(
          'na_l10n not found from ${cwd.path}; run from the '
          'repo root or from packages/core/na_l10n',
        ),
      ),
    );
  }

  const _Fixture._({required Directory root}) : _root = root;

  final Directory _root;

  Set<String> keysOf({required _Arb arb}) {
    final path = '${_root.path}/lib/l10n/${arb.file.value}';
    final json = jsonDecode(File(path).readAsStringSync());
    return switch (json) {
      final Map<String, Object?> map =>
        map.keys.where((key) => !key.startsWith('@')).toSet(),
      Object() || null => throw StateError('${arb.file} is not a JSON object'),
    };
  }
}
