import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/features/visuals/domain/svg_sanitizer.dart';

void main() {
  group('extractSvgMarkup', () {
    test('extracts the first svg block from prose', () {
      const response = 'Here you go:\n<svg viewBox="0 0 10 10">'
          '<rect width="10" height="10"/></svg>\nDone.';
      expect(extractSvgMarkup(response), contains('<rect'));
    });

    test('returns null when no svg exists', () {
      expect(extractSvgMarkup('no image here'), isNull);
    });
  });

  group('sanitizeSvg', () {
    test('keeps safe shapes and strips scripts and event handlers', () {
      const raw = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" onload="alert(1)">
  <script>alert('x')</script>
  <rect width="50" height="50" onclick="evil()"/>
  <a href="javascript:alert(1)"><text x="5" y="20">Hi</text></a>
  <use href="#safe"/>
</svg>''';
      final svg = sanitizeSvg(raw);
      expect(svg, contains('<svg'));
      expect(svg, contains('<rect'));
      expect(svg, contains('href="#safe"'));
      expect(svg, isNot(contains('script')));
      expect(svg, isNot(contains('onload')));
      expect(svg, isNot(contains('onclick')));
      expect(svg, isNot(contains('javascript:')));
    });

    test('strips animations and foreignObject', () {
      const raw = '<svg xmlns="http://www.w3.org/2000/svg">'
          '<foreignObject><div>bad</div></foreignObject>'
          '<rect width="10" height="10"><animate attributeName="x"/></rect>'
          '</svg>';
      final svg = sanitizeSvg(raw);
      expect(svg, isNot(contains('foreignObject')));
      expect(svg, isNot(contains('animate')));
      expect(svg, contains('<rect'));
    });

    test('rejects non-svg roots and malformed XML', () {
      expect(
        () => sanitizeSvg('<html><body>hi</body></html>'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => sanitizeSvg('<svg><rect></svg>'),
        throwsA(isA<FormatException>()),
      );
      expect(() => sanitizeSvg(''), throwsA(isA<FormatException>()));
    });

    test('rejects oversized SVG payloads', () {
      final huge = '<svg>${'x' * (maxSvgChars + 1)}</svg>';
      expect(() => sanitizeSvg(huge), throwsA(isA<FormatException>()));
    });
  });
}
