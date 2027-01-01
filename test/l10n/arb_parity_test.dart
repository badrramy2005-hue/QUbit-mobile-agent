import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, String> _readMessages(String path) {
  final decoded =
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  final result = <String, String>{};
  for (final entry in decoded.entries) {
    if (entry.key.startsWith('@')) continue;
    result[entry.key] = entry.value.toString();
  }
  return result;
}

void main() {
  test('EN and AR ARB files have matching non-empty keys', () {
    final en = _readMessages('lib/l10n/app_en.arb');
    final ar = _readMessages('lib/l10n/app_ar.arb');
    expect(en.keys.toSet(), ar.keys.toSet());
    for (final entry in en.entries) {
      expect(entry.value.trim(), isNotEmpty, reason: 'en:${entry.key}');
      expect(
        ar[entry.key]!.trim(),
        isNotEmpty,
        reason: 'ar:${entry.key}',
      );
    }
  });
}
