import 'dart:async';
import 'dart:typed_data';
import 'package:record/record.dart';
import 'wav_writer.dart';

const kVoiceSampleRate = 16000;

/// Records mono 16kHz PCM via the `record` package's byte stream (works
/// identically on web and native — no file-path/blob-URL plumbing) and
/// wraps it as a WAV file on [stop]. Shared by onboarding, product
/// description, and voice-order-command recording.
class VoiceCapture {
  final _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;
  final BytesBuilder _buffer = BytesBuilder();

  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    _buffer.clear();
    final stream = await _recorder.startStream(const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: kVoiceSampleRate,
      numChannels: 1,
    ));
    _sub = stream.listen(_buffer.add);
    return true;
  }

  Future<Uint8List> stop() async {
    await _recorder.stop();
    await _sub?.cancel();
    return pcm16ToWav(_buffer.toBytes(), sampleRate: kVoiceSampleRate);
  }

  void dispose() {
    _sub?.cancel();
    _recorder.dispose();
  }
}
