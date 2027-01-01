import 'package:xml/xml.dart';

const int maxSvgChars = 400000;
const int maxSvgElements = 400;

const Set<String> _forbiddenElements = {
  'script',
  'style',
  'link',
  'meta',
  'foreignobject',
  'iframe',
  'object',
  'embed',
  'audio',
  'video',
  'animate',
  'animatetransform',
  'animatemotion',
  'set',
};

/// Extracts the first `<svg>...</svg>` block from a model response.
String? extractSvgMarkup(String response) {
  final match = RegExp(
    r'<svg[\s\S]*?</svg>',
    caseSensitive: false,
  ).firstMatch(response);
  return match?.group(0);
}

String _compact(String value) {
  return value.replaceAll(RegExp(r'[\s\u0000-\u001F]+'), '').toLowerCase();
}

bool _hasUnsafeUrlFunction(String compact) {
  if (!compact.contains('url(')) return false;
  final pattern = RegExp(r'url\(([^)]*)\)');
  for (final match in pattern.allMatches(compact)) {
    if (!match.group(1)!.startsWith('#')) return true;
  }
  return false;
}

/// Validates and sanitizes untrusted SVG markup before rendering: removes
/// scripts, embedded documents, animations, event handlers and external links.
String sanitizeSvg(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.length > maxSvgChars) {
    throw const FormatException('invalid_svg');
  }
  final lower = trimmed.toLowerCase();
  if (lower.contains('<!doctype') || lower.contains('<!entity')) {
    throw const FormatException('invalid_svg');
  }
  final XmlDocument document;
  try {
    document = XmlDocument.parse(trimmed);
  } on XmlException {
    throw const FormatException('invalid_svg');
  }
  final root = document.rootElement;
  if (root.name.local.toLowerCase() != 'svg') {
    throw const FormatException('invalid_svg');
  }
  final allElements = root.descendantElements.toList();
  if (allElements.length > maxSvgElements) {
    throw const FormatException('svg_too_large');
  }
  for (final element in allElements) {
    if (_forbiddenElements.contains(element.name.local.toLowerCase())) {
      element.remove();
    }
  }
  final remaining = [root, ...root.descendantElements];
  for (final element in remaining) {
    for (final attribute in element.attributes.toList()) {
      final name = attribute.name.local.toLowerCase();
      final compact = _compact(attribute.value);
      final isLink = name == 'href';
      final unsafe =
          name.startsWith('on') ||
          compact.contains('javascript:') ||
          compact.contains('vbscript:') ||
          compact.contains('data:text/html') ||
          _hasUnsafeUrlFunction(compact) ||
          (isLink && !compact.startsWith('#'));
      if (unsafe) {
        element.removeAttribute(attribute.name.qualified);
      }
    }
  }
  return root.toXmlString();
}
