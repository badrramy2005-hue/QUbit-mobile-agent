const String _fsi = '\u2068';
const String _pdi = '\u2069';

/// Isolates a run of mixed-direction text (technical term, code, citation)
/// so surrounding Arabic/English text cannot reorder it.
String isolateBidi(String text) => '$_fsi$text$_pdi';
