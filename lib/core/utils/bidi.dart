import 'package:flutter/widgets.dart';

const String _fsi = '\u2068';
const String _pdi = '\u2069';

final RegExp _arabicPattern = RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]');
final RegExp _latinPattern = RegExp(r'[A-Za-z]');

/// Isolates a run of mixed-direction text (technical term, code, citation)
/// so surrounding Arabic/English text cannot reorder it.
String isolateBidi(String text) => '$_fsi$text$_pdi';

/// True when the text contains Arabic script.
bool containsArabic(String text) => _arabicPattern.hasMatch(text);

/// Detects the dominant direction of a message or block. Arabic script wins
/// when present, otherwise left-to-right. Used for per-message BiDi isolation
/// so mixed Arabic/English content never scrambles the surrounding UI.
TextDirection detectTextDirection(String text) {
  final arabic = _arabicPattern.allMatches(text).length;
  final latin = _latinPattern.allMatches(text).length;
  if (arabic == 0 && latin == 0) return TextDirection.ltr;
  return arabic >= latin ? TextDirection.rtl : TextDirection.ltr;
}

/// Convenience widget that wraps a block of text in its own directionality.
class BidiTextBlock extends StatelessWidget {
  const BidiTextBlock({
    super.key,
    required this.text,
    required this.child,
    this.fallbackDirection,
  });

  final String text;
  final Widget child;
  final TextDirection? fallbackDirection;

  @override
  Widget build(BuildContext context) {
    final direction = containsArabic(text)
        ? detectTextDirection(text)
        : (fallbackDirection ?? Directionality.of(context));
    return Directionality(textDirection: direction, child: child);
  }
}
