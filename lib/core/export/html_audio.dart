import 'dart:convert';
import 'dart:typed_data';

import '../../features/audio_overview/domain/audio_script.dart';
import 'html_common.dart';

class AudioSegmentTiming {
  const AudioSegmentTiming({
    required this.startMs,
    required this.endMs,
    required this.segment,
  });

  final int startMs;
  final int endMs;
  final AudioScriptSegment segment;
}

List<AudioSegmentTiming> estimateAudioTimings(AudioScript script) {
  final result = <AudioSegmentTiming>[];
  var cursor = 0;
  for (final segment in script.segments) {
    final runes = segment.text.runes.length;
    // ~14 characters per second, bounded so every segment is readable.
    final seconds = (runes / 14.0).clamp(2.0, 90.0);
    final durationMs = (seconds * 1000).round();
    result.add(
      AudioSegmentTiming(
        startMs: cursor,
        endMs: cursor + durationMs,
        segment: segment,
      ),
    );
    cursor += durationMs;
  }
  return result;
}

String _formatSrtTime(int ms) {
  final h = (ms ~/ 3600000).toString().padLeft(2, '0');
  final m = ((ms ~/ 60000) % 60).toString().padLeft(2, '0');
  final s = ((ms ~/ 1000) % 60).toString().padLeft(2, '0');
  final millis = (ms % 1000).toString().padLeft(3, '0');
  return '$h:$m:$s,$millis';
}

String _formatVttTime(int ms) {
  final h = (ms ~/ 3600000).toString().padLeft(2, '0');
  final m = ((ms ~/ 60000) % 60).toString().padLeft(2, '0');
  final s = ((ms ~/ 1000) % 60).toString().padLeft(2, '0');
  final millis = (ms % 1000).toString().padLeft(3, '0');
  return '$h:$m:$s.$millis';
}

String _cueText(AudioScriptSegment segment, bool showSpeaker) {
  final speaker = segment.speaker.trim();
  if (!showSpeaker || speaker.isEmpty) return segment.text;
  return '$speaker: ${segment.text}';
}

String buildSrt(AudioScript script) {
  final timings = estimateAudioTimings(script);
  final showSpeaker = script.mode == AudioOverviewMode.dialogue;
  final buffer = StringBuffer();
  for (var i = 0; i < timings.length; i++) {
    final t = timings[i];
    buffer
      ..writeln('${i + 1}')
      ..writeln('${_formatSrtTime(t.startMs)} --> ${_formatSrtTime(t.endMs)}')
      ..writeln(_cueText(t.segment, showSpeaker))
      ..writeln();
  }
  return buffer.toString().trimRight();
}

String buildVtt(AudioScript script) {
  final timings = estimateAudioTimings(script);
  final showSpeaker = script.mode == AudioOverviewMode.dialogue;
  final buffer = StringBuffer()..writeln('WEBVTT')..writeln();
  for (var i = 0; i < timings.length; i++) {
    final t = timings[i];
    buffer
      ..writeln('${i + 1}')
      ..writeln('${_formatVttTime(t.startMs)} --> ${_formatVttTime(t.endMs)}')
      ..writeln(_cueText(t.segment, showSpeaker))
      ..writeln();
  }
  return buffer.toString().trimRight();
}

String buildAudioHtml({
  required AudioScript script,
  required String languageCode,
  Uint8List? audioBytes,
  String? audioMime,
}) {
  final strings = ExportHtmlStrings.forLanguage(languageCode);
  final timings = estimateAudioTimings(script);
  final segmentsJson = timings
      .map(
        (t) => {
          'speaker': t.segment.speaker,
          'text': t.segment.text,
          'start': t.startMs,
          'end': t.endMs,
        },
      )
      .toList();
  final hasAudio = audioBytes != null && audioBytes.isNotEmpty;
  final audioData = hasAudio
      ? base64Encode(audioBytes)
      : '';
  final mime = (audioMime == null || audioMime.isEmpty)
      ? 'audio/mpeg'
      : audioMime;

  final body = '''
<div class="title-block">
  <h1>${escapeHtml(script.title)}</h1>
  <span class="chip">${escapeHtml(strings.audioOverview)} · ${escapeHtml(script.mode == AudioOverviewMode.dialogue ? 'Dialogue' : 'Monologue')}</span>
</div>
<div class="glass player-card">
  ${hasAudio
      ? '<audio id="audio" controls preload="metadata" src="data:$mime;base64,$audioData"></audio>'
      : '<div class="row" style="justify-content:space-between"><span class="muted">${escapeHtml(strings.noAudio)}</span><button type="button" class="btn primary" id="tts-play">${escapeHtml(strings.play)}</button></div>'}
</div>
<h3 style="padding:16px 2px 8px">${escapeHtml(strings.transcript)}</h3>
<div id="transcript" class="stack"></div>
''';

  const css = r'''
.player-card { padding: 16px; margin-bottom: 6px; }
.player-card audio { width: 100%; }
.segment {
  text-align: start; appearance: none; width: 100%; cursor: pointer;
  border: 1px solid var(--border); background: var(--surface);
  color: var(--text); border-radius: 16px; padding: 12px 14px; font: inherit;
  transition: border-color .18s ease, background .18s ease;
}
.segment:hover { border-color: var(--accent); }
.segment.active {
  border-color: var(--accent);
  background: color-mix(in srgb, var(--accent) 16%, transparent);
}
.seg-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 4px; }
.seg-speaker { font-size: 12px; font-weight: 700; color: var(--accent); }
.seg-time { font-size: 11px; color: var(--muted); font-variant-numeric: tabular-nums; }
.seg-text { font-size: 15px; line-height: 1.55; }
''';

  final scriptJs = '''
const SEGMENTS = ${jsonForScript(segmentsJson)};
const HAS_AUDIO = ${hasAudio ? 'true' : 'false'};
const LANG = ${jsonForScript(strings.isRtl ? 'ar-SA' : 'en-US')};
var audio = document.getElementById('audio');
var listEl = document.getElementById('transcript');
var activeIndex = -1;
var speaking = false;
function fmt(ms) {
  var s = Math.floor(ms / 1000);
  var m = Math.floor(s / 60);
  return m + ':' + String(s % 60).padStart(2, '0');
}
function buildTranscript() {
  SEGMENTS.forEach(function (seg, i) {
    var btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'segment';
    btn.setAttribute('data-index', i);
    var head = document.createElement('div');
    head.className = 'seg-head';
    var speaker = document.createElement('span');
    speaker.className = 'seg-speaker';
    speaker.textContent = seg.speaker;
    var time = document.createElement('span');
    time.className = 'seg-time';
    time.textContent = fmt(seg.start) + ' – ' + fmt(seg.end);
    head.appendChild(speaker);
    head.appendChild(time);
    var text = document.createElement('div');
    text.className = 'seg-text';
    text.setAttribute('dir', 'auto');
    text.textContent = seg.text;
    btn.appendChild(head);
    btn.appendChild(text);
    btn.addEventListener('click', function () { selectSegment(i, true); });
    listEl.appendChild(btn);
  });
}
function highlight(index) {
  if (index === activeIndex) return;
  activeIndex = index;
  Array.prototype.forEach.call(listEl.children, function (el, i) {
    el.classList.toggle('active', i === index);
    if (i === index) el.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
  });
}
function speakSegment(index) {
  if (!('speechSynthesis' in window)) return;
  window.speechSynthesis.cancel();
  var seg = SEGMENTS[index];
  if (!seg) return;
  var u = new SpeechSynthesisUtterance(seg.text);
  u.lang = LANG;
  u.onend = function () {
    if (speaking && index + 1 < SEGMENTS.length) {
      highlight(index + 1);
      speakSegment(index + 1);
    } else {
      speaking = false;
      updateTtsButton();
    }
  };
  window.speechSynthesis.speak(u);
}
function stopSpeaking() {
  speaking = false;
  if ('speechSynthesis' in window) window.speechSynthesis.cancel();
  updateTtsButton();
}
function selectSegment(index, userInitiated) {
  var seg = SEGMENTS[index];
  if (!seg) return;
  highlight(index);
  if (HAS_AUDIO && audio) {
    if (userInitiated) {
      audio.currentTime = seg.start / 1000;
      audio.play().catch(function () {});
    }
  } else if (userInitiated) {
    speaking = true;
    updateTtsButton();
    speakSegment(index);
  }
}
function updateTtsButton() {
  var btn = document.getElementById('tts-play');
  if (!btn) return;
  btn.textContent = speaking ? ${jsonForScript(strings.pause)} : ${jsonForScript(strings.play)};
}
if (HAS_AUDIO && audio) {
  audio.addEventListener('timeupdate', function () {
    var t = audio.currentTime * 1000;
    for (var i = 0; i < SEGMENTS.length; i++) {
      if (t >= SEGMENTS[i].start && t < SEGMENTS[i].end) { highlight(i); break; }
    }
  });
} else {
  var ttsBtn = document.getElementById('tts-play');
  if (ttsBtn) {
    ttsBtn.addEventListener('click', function () {
      if (speaking) { stopSpeaking(); return; }
      speaking = true;
      updateTtsButton();
      highlight(0);
      speakSegment(0);
    });
  }
}
window.addEventListener('beforeunload', stopSpeaking);
buildTranscript();
highlight(0);
''';

  return buildHtmlDocument(
    title: script.title,
    languageCode: languageCode,
    strings: strings,
    bodyHtml: '<style>$css</style>\n$body',
    script: scriptJs,
    pageType: 'audio-overview',
  );
}
