import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/features/audio_overview/domain/audio_script.dart';
import 'package:qubit_agent/features/audio_overview/domain/audio_script_parser.dart';

void main() {
  group('parseAudioScriptResponse', () {
    test('parses strict JSON wrapped in a code fence', () {
      const response = '''Sure:
```json
{
  "title": "Photosynthesis",
  "segments": [
    {"speaker": "Host 1", "text": "Welcome to the overview."},
    {"speaker": "Host 2", "text": "Plants convert light into energy."}
  ]
}
```''';
      final script = parseAudioScriptResponse(
        response,
        mode: AudioOverviewMode.dialogue,
      );
      expect(script.title, 'Photosynthesis');
      expect(script.mode, AudioOverviewMode.dialogue);
      expect(script.segments, hasLength(2));
      expect(script.segments.first.speaker, 'Host 1');
      expect(script.segments.last.text, 'Plants convert light into energy.');
    });

    test('assigns default speakers for monologue segments', () {
      const response =
          '{"title":"T","segments":[{"text":"First"},{"text":"Second"}]}';
      final script = parseAudioScriptResponse(
        response,
        mode: AudioOverviewMode.monologue,
      );
      expect(script.segments.map((s) => s.speaker), ['Narrator', 'Narrator']);
    });

    test('caps segments and per-segment length from JSON', () {
      final segments = List.generate(
        60,
        (i) => '{"text":"${'a' * 2000}"}',
      ).join(',');
      final script = parseAudioScriptResponse(
        '{"title":"Long","segments":[$segments]}',
        mode: AudioOverviewMode.monologue,
      );
      expect(script.segments.length, maxAudioScriptChars ~/ maxAudioSegmentChars);
      for (final segment in script.segments) {
        expect(segment.text.length, lessThanOrEqualTo(maxAudioSegmentChars));
      }
      final total = script.segments.fold<int>(
        0,
        (sum, s) => sum + s.text.length,
      );
      expect(total, lessThanOrEqualTo(maxAudioScriptChars));
    });

    test('falls back to speaker-prefixed markdown', () {
      const response = '''
# Cell Division
Host 1: Mitosis creates two identical cells.
Host 2: Meiosis creates four gametes.
''';
      final script = parseAudioScriptResponse(
        response,
        mode: AudioOverviewMode.dialogue,
      );
      expect(script.title, 'Cell Division');
      expect(script.segments, hasLength(2));
      expect(script.segments.first.speaker, 'Host 1');
      expect(script.segments.last.speaker, 'Host 2');
    });

    test('parses Arabic speaker-prefixed markdown', () {
      final script = parseAudioScriptResponse(
        'الراوي: مرحبا بكم في المراجعة.',
        mode: AudioOverviewMode.monologue,
      );
      expect(script.segments.single.speaker, 'الراوي');
      expect(script.segments.single.text, 'مرحبا بكم في المراجعة.');
    });

    test('rejects unparseable responses', () {
      expect(
        () => parseAudioScriptResponse(
          '   ',
          mode: AudioOverviewMode.monologue,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('AudioScript encoding', () {
    test('round-trips through encode and tryDecode', () {
      const script = AudioScript(
        title: 'Overview',
        mode: AudioOverviewMode.dialogue,
        segments: [
          AudioScriptSegment(speaker: 'Host 1', text: 'Hello'),
          AudioScriptSegment(speaker: 'Host 2', text: 'Hi'),
        ],
      );
      final decoded = AudioScript.tryDecode(AudioScript.encode(script));
      expect(decoded, isNotNull);
      expect(decoded!.title, 'Overview');
      expect(decoded.mode, AudioOverviewMode.dialogue);
      expect(decoded.segments, hasLength(2));
      expect(decoded.segments[1].text, 'Hi');
    });

    test('rejects invalid payloads', () {
      expect(AudioScript.tryDecode('not json'), isNull);
      expect(AudioScript.tryDecode('{"title":"x","segments":[]}'), isNull);
      expect(AudioScript.tryDecode(null), isNull);
    });
  });
}
