final RegExp _tashkeelAndTatweel = RegExp('[\u0640\u064B-\u065F\u0670]');
final RegExp _alefVariants = RegExp('[\u0622\u0623\u0625\u0671]');
final RegExp _whitespace = RegExp(r'\s+');

String normalizeForSearch(String input) {
  final stripped = input.replaceAll(_tashkeelAndTatweel, '');
  final alefNormalized = stripped
      .replaceAll(_alefVariants, '\u0627')
      .replaceAll('\u0649', '\u064A')
      .replaceAll('\u0629', '\u0647');
  return alefNormalized.toLowerCase().replaceAll(_whitespace, ' ').trim();
}
