import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/capabilities/capability_gate.dart';
import '../../../core/network/api_client.dart';
import '../../byok/domain/byok_profile.dart';
import '../domain/audio_script.dart';

enum AudioPlaybackEngine { localTts, byok }

/// Drives scripted playback with segment-level synchronization. BYOK audio
/// synthesis is attempted when the active profile advertises `audioTts` and a
/// model; any failure transparently falls back to the device TTS engine.
class AudioPlaybackController extends ChangeNotifier {
  AudioPlaybackController({
    required this.artifactId,
    required this.script,
    required this.languageTag,
    this.profile,
    this.apiKey,
    this.apiClient,
    FlutterTts? tts,
    AudioPlayer? player,
  }) : _tts = tts ?? FlutterTts(),
       _player = player ?? AudioPlayer() {
    final canByok =
        profile != null &&
        apiClient != null &&
        apiKey != null &&
        (profile!.defaultAudioModel ?? '').trim().isNotEmpty &&
        profile!.capabilities.contains(Capability.audioTts);
    _engine = canByok ? AudioPlaybackEngine.byok : AudioPlaybackEngine.localTts;
    _positionSub = _player.positionStream.listen((position) {
      _position = position;
      _safeNotify();
    });
    _durationSub = _player.durationStream.listen((duration) {
      _duration = duration;
      _safeNotify();
    });
    _playerStateSub = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _onByokSegmentCompleted();
      }
    });
    _ttsReady = _configureTts();
  }

  final String artifactId;
  final AudioScript script;
  final String languageTag;
  final ByokProfile? profile;
  final String? apiKey;
  final ByokApiClient? apiClient;

  final FlutterTts _tts;
  final AudioPlayer _player;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  late final Future<void> _ttsReady;

  late AudioPlaybackEngine _engine;
  bool _playing = false;
  bool _loading = false;
  bool _disposed = false;
  bool _fellBackToLocal = false;
  int _currentIndex = 0;
  int _generation = 0;
  double _speed = 1.0;
  Duration _position = Duration.zero;
  Duration? _duration;
  String? _errorCode;

  AudioPlaybackEngine get engine => _engine;
  bool get isPlaying => _playing;
  bool get isLoading => _loading;
  bool get fellBackToLocal => _fellBackToLocal;
  int get currentIndex => _currentIndex;
  double get speed => _speed;
  Duration get position => _position;
  Duration? get duration => _duration;
  String? get errorCode => _errorCode;
  int get segmentCount => script.segments.length;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _configureTts() async {
    try {
      await _tts.setLanguage(languageTag);
      await _tts.setSpeechRate(_ttsRateFor(_speed));
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {
      // Platform TTS may be unavailable on desktop; playback reports errors.
    }
  }

  double _ttsRateFor(double speed) => (0.5 * speed).clamp(0.25, 1.0);

  Future<void> toggle() async {
    if (_playing) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> play() async {
    if (_playing) return;
    _playing = true;
    _errorCode = null;
    _safeNotify();
    if (_engine == AudioPlaybackEngine.byok) {
      await _playByokFrom(_currentIndex);
    } else {
      await _playLocalFrom(_currentIndex);
    }
  }

  Future<void> pause() async {
    if (!_playing && !_loading) return;
    _playing = false;
    _loading = false;
    _generation++;
    _safeNotify();
    try {
      if (_engine == AudioPlaybackEngine.byok) {
        await _player.pause();
      } else {
        await _tts.stop();
      }
    } catch (_) {
      // Ignore stop failures on unsupported platforms.
    }
  }

  Future<void> seekToSegment(int index) async {
    final clamped = index.clamp(0, script.segments.length - 1);
    _currentIndex = clamped;
    _position = Duration.zero;
    _duration = null;
    _safeNotify();
    if (!_playing) return;
    _generation++;
    try {
      if (_engine == AudioPlaybackEngine.byok) {
        await _player.stop();
        await _playByokFrom(clamped);
      } else {
        await _tts.stop();
        await _playLocalFrom(clamped);
      }
    } catch (_) {
      _playing = false;
      _errorCode = 'playback_failed';
      _safeNotify();
    }
  }

  Future<void> seekPosition(Duration position) async {
    if (_engine != AudioPlaybackEngine.byok) return;
    try {
      await _player.seek(position);
      _position = position;
      _safeNotify();
    } catch (_) {
      // Ignore seek failures on odd platform implementations.
    }
  }

  Future<void> setSpeed(double speed) async {
    _speed = speed.clamp(0.5, 2.0);
    _safeNotify();
    try {
      if (_engine == AudioPlaybackEngine.byok) {
        await _player.setSpeed(_speed);
      } else {
        await _tts.setSpeechRate(_ttsRateFor(_speed));
      }
    } catch (_) {
      // Speed changes are best-effort.
    }
  }

  Future<void> _playLocalFrom(int startIndex) async {
    final generation = ++_generation;
    try {
      await _ttsReady;
      for (var index = startIndex; index < script.segments.length; index++) {
        if (!_playing || generation != _generation) return;
        _currentIndex = index;
        _loading = false;
        _safeNotify();
        await _tts.setSpeechRate(_ttsRateFor(_speed));
        await _tts.speak(script.segments[index].text);
      }
      if (generation == _generation && _playing) {
        _playing = false;
        _currentIndex = script.segments.length - 1;
        _safeNotify();
      }
    } catch (_) {
      if (generation != _generation) return;
      _playing = false;
      _loading = false;
      _errorCode = 'playback_failed';
      _safeNotify();
    }
  }

  Future<void> _playByokFrom(int index) async {
    final generation = ++_generation;
    _loading = true;
    _errorCode = null;
    _safeNotify();
    try {
      final path = await _ensureSegmentFile(index);
      if (!_playing || generation != _generation) return;
      await _player.setFilePath(path);
      await _player.setSpeed(_speed);
      _duration = _player.duration;
      _position = Duration.zero;
      _currentIndex = index;
      _loading = false;
      _safeNotify();
      if (!_playing || generation != _generation) return;
      unawaited(_player.play());
    } catch (_) {
      if (generation != _generation) return;
      // Fall back to device TTS if BYOK audio synthesis/playback fails.
      _engine = AudioPlaybackEngine.localTts;
      _fellBackToLocal = true;
      _loading = false;
      _safeNotify();
      await _playLocalFrom(index);
    }
  }

  Future<String> _ensureSegmentFile(int index) async {
    final baseDir = await getTemporaryDirectory();
    final dir = Directory('${baseDir.path}/qubit_audio');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final safeId = artifactId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final file = File('${dir.path}/${safeId}_$index.mp3');
    if (await file.exists() && await file.length() > 0) {
      return file.path;
    }
    final bytes = await apiClient!.synthesizeSpeech(
      profile: profile!,
      apiKey: apiKey,
      text: script.segments[index].text,
      responseFormat: 'mp3',
    );
    if (bytes.isEmpty) throw StateError('empty_audio');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  void _onByokSegmentCompleted() {
    if (!_playing || _engine != AudioPlaybackEngine.byok) return;
    if (_currentIndex + 1 < script.segments.length) {
      _currentIndex++;
      unawaited(_playByokFrom(_currentIndex));
    } else {
      _playing = false;
      _position = _duration ?? _position;
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    unawaited(_positionSub?.cancel());
    unawaited(_durationSub?.cancel());
    unawaited(_playerStateSub?.cancel());
    unawaited(_tts.stop());
    unawaited(_player.dispose());
    super.dispose();
  }
}
