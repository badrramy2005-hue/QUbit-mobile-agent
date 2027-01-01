import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/core/utils/arabic_normalizer.dart';

void main() {
  group('normalizeForSearch', () {
    test('strips tashkeel', () {
      expect(normalizeForSearch('مُحَمَّد'), 'محمد');
    });

    test('unifies alef variants', () {
      expect(normalizeForSearch('أحمد إبراهيم آمنة ٱلله'), 'احمد ابراهيم امنه الله');
    });

    test('unifies taa marbuta and alef maksura', () {
      expect(normalizeForSearch('مدرسة ملعى'), 'مدرسه ملعي');
    });

    test('keeps English and lowercases it', () {
      expect(normalizeForSearch('  Hello   World '), 'hello world');
    });
  });
}
