import 'dart:typed_data';

import '../../../core/capabilities/capability_gate.dart';
import '../../../core/network/api_client.dart';
import '../../byok/data/byok_repository.dart';
import '../domain/audio_script.dart';

/// Synthesizes an audio overview script into a single MP3 byte stream through
/// the active BYOK TTS profile. Returns `null` when no TTS-capable profile is
/// available so callers can fall back to the in-app transcript reader.
class AudioExportService {
  AudioExportService({required this.byok, required this.api});

  final ByokRepository byok;
  final ByokApiClient api;

  Future<Uint8List?> synthesizeMp3(AudioScript script) async {
    try {
      final profile = await byok.getActiveProfile();
      if (profile == null ||
          !profile.isEnabled ||
          !profile.capabilities.contains(Capability.audioTts) ||
          (profile.defaultAudioModel ?? '').trim().isEmpty) {
        return null;
      }
      final key = await byok.readApiKey(profile.id);
      if (key == null || key.trim().isEmpty) return null;
      final builder = BytesBuilder(copy: false);
      for (final segment in script.segments) {
        final bytes = await api.synthesizeSpeech(
          profile: profile,
          apiKey: key,
          text: segment.text,
          responseFormat: 'mp3',
        );
        if (bytes.isEmpty) return null;
        _appendMp3(builder, bytes);
      }
      final result = builder.takeBytes();
      return result.isEmpty ? null : result;
    } catch (_) {
      return null;
    }
  }

  /// Concatenates MP3 frame payloads after stripping per-segment ID3 tags so
  /// players see one continuous stream.
  void _appendMp3(BytesBuilder builder, Uint8List bytes) {
    var start = 0;
    var end = bytes.length;
    if (bytes.length >= 10 &&
        bytes[0] == 0x49 &&
        bytes[1] == 0x44 &&
        bytes[2] == 0x33) {
      final size =
          ((bytes[6] & 0x7F) << 21) |
          ((bytes[7] & 0x7F) << 14) |
          ((bytes[8] & 0x7F) << 7) |
          (bytes[9] & 0x7F);
      start = 10 + size;
      if ((bytes[5] & 0x10) != 0) start += 10;
      if (start > bytes.length) start = bytes.length;
    }
    if (end - start >= 128 &&
        bytes[end - 128] == 0x54 &&
        bytes[end - 127] == 0x41 &&
        bytes[end - 126] == 0x47) {
      end -= 128;
    }
    if (end > start) {
      builder.add(bytes.sublist(start, end));
    }
  }
}
