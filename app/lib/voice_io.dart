// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright 2026. Legal name of the copyright holder is not recorded in this repository.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

import 'audio_prep.dart';

/// Result of stopping a take. [maxAbs], [rms] and [decoded] come from decoding
/// the file itself. [pcmMaxAbs] is the live meter peak during the take.
class VoiceTake {
  const VoiceTake({
    required this.elapsedMs,
    required this.bytes,
    required this.rms,
    required this.decoded,
    required this.maxAbs,
    this.source = '',
    this.sampleRate = 0,
    this.pcmMaxAbs = 0,
    this.pcmRms = 0,
    this.fileMaxAbs = 0,
    this.fileRms = 0,
    this.fileDecoded = false,
    this.container = '',
    this.mime = '',
    this.path = '',
    this.durationMs = 0,
    this.waveform = const [],
  });

  final int elapsedMs;
  final int bytes;
  final double rms;
  final bool decoded;
  final int maxAbs;
  final String source;
  final int sampleRate;
  final int pcmMaxAbs;
  final double pcmRms;
  final int fileMaxAbs;
  final double fileRms;
  final bool fileDecoded;
  final String container;
  final String mime;
  final String path;
  final int durationMs;

  /// Matrix waveform, 0 to 1024 per bucket.
  final List<int> waveform;
}

/// What the platform decoder heard in a file.
class VoiceAnalysis {
  const VoiceAnalysis({
    required this.decoded,
    required this.durationMs,
    required this.peak,
    required this.rms,
    required this.peaks,
    this.reason = '',
  });

  static const failed = VoiceAnalysis(decoded: false, durationMs: 0, peak: 0, rms: 0, peaks: [], reason: 'failed');

  final bool decoded;
  final int durationMs;
  final int peak;
  final double rms;

  /// Decoded peak per bucket, 0 to 32767.
  final List<int> peaks;
  final String reason;

  List<int> get waveform => waveformFromPeaks(peaks);
}

/// How a voice note is stored and sent.
class VoiceFormat {
  const VoiceFormat._(this.source, this.extension, this.mime, this.container, this.sampleRate, this.config);

  /// Opus in Ogg, mono, 48 kHz. The same format Element and other Matrix
  /// clients send for voice. Android 10 and newer ship an Opus encoder.
  static const opus = VoiceFormat._(
    'record/opus',
    'ogg',
    'audio/ogg',
    'ogg',
    48000,
    RecordConfig(
      encoder: AudioEncoder.opus,
      sampleRate: 48000,
      numChannels: 1,
      bitRate: 32000,
      androidConfig: _android,
      audioInterruption: AudioInterruptionMode.pauseResume,
    ),
  );

  /// AAC-LC in MP4 for Android 7 to 9, mono.
  static const aac = VoiceFormat._(
    'record/aacLc',
    'm4a',
    'audio/mp4',
    'm4a',
    44100,
    RecordConfig(
      encoder: AudioEncoder.aacLc,
      sampleRate: 44100,
      numChannels: 1,
      bitRate: 64000,
      androidConfig: _android,
      audioInterruption: AudioInterruptionMode.pauseResume,
    ),
  );

  /// The phone microphone. `record` would otherwise start Bluetooth SCO as
  /// soon as any hands-free device is paired, a watch included, and record
  /// from that.
  static const _android = AndroidRecordConfig(
    audioSource: AndroidAudioSource.mic,
    manageBluetooth: false,
  );

  final String source;
  final String extension;
  final String mime;
  final String container;
  final int sampleRate;
  final RecordConfig config;
}

/// Android voice notes: `record` captures and encodes, `just_audio` plays,
/// the platform decoder in `VoiceAnalyzer.kt` checks the file and draws the
/// waveform. Permission and the logcat line stay on the platform channel so a
/// blocked microphone can still open system settings and
/// `adb logcat -s HooBirdVoice` still shows the take.
class VoiceIo {
  static const _methods = MethodChannel('dev.hoobird.spike.hoobird/voice');

  /// Buckets in the sent waveform. Element draws about this many bars.
  static const waveformBuckets = 64;

  static final _listeners = <void Function(Map<String, Object?>)>{};
  static AudioRecorder? _recorder;
  static StreamSubscription<Amplitude>? _levels;
  static AudioPlayer? _player;
  static StreamSubscription<Duration>? _positionSub;
  static StreamSubscription<PlayerState>? _stateSub;
  static DateTime? _started;
  static String _path = '';
  static double _peakDb = -160;
  static VoiceFormat? _format;
  static VoiceFormat _active = VoiceFormat.opus;

  static bool get supported => Platform.isAndroid;

  static AudioRecorder get _rec => _recorder ??= AudioRecorder();

  static Map<String, Object?> parseEvent(Object? event) {
    if (event is! Map) return const {'kind': 'ignored'};
    return {for (final entry in event.entries) '${entry.key}': entry.value};
  }

  static void addListener(void Function(Map<String, Object?> event) listener) {
    _listeners.add(listener);
  }

  static void removeListener(void Function(Map<String, Object?> event) listener) {
    _listeners.remove(listener);
  }

  /// Test hook. The widget tests push the same maps a live take would.
  @visibleForTesting
  static void debugDispatch(Object? event) => _dispatch(event);

  @visibleForTesting
  static void debugReset() {
    _listeners.clear();
  }

  static void _dispatch(Object? event) {
    final parsed = parseEvent(event);
    for (final listener in List<void Function(Map<String, Object?>)>.of(_listeners)) {
      try {
        listener(parsed);
      } catch (_) {}
    }
  }

  static Future<void> ensureListening() => Future<void>.value();

  static Future<void> log(String message) async {
    // ignore: avoid_print
    print('HooBirdVoice $message');
    if (!supported) return;
    try {
      await _methods.invokeMethod<void>('log', {'message': message});
    } on PlatformException {
      // Logging must not break a take.
    }
  }

  static Future<String> permission() async {
    if (!supported) return 'denied';
    final value = await _methods.invokeMethod<String>('permission');
    return value ?? 'denied';
  }

  static Future<void> openSettings() {
    return _methods.invokeMethod<void>('openSettings');
  }

  /// Opus where the platform has the encoder, AAC otherwise. Checked once.
  static Future<VoiceFormat> format() async {
    final known = _format;
    if (known != null) return known;
    var chosen = VoiceFormat.aac;
    try {
      final sdk = await _methods.invokeMethod<int>('sdk') ?? 0;
      if (sdk >= 29 && await _rec.isEncoderSupported(AudioEncoder.opus)) chosen = VoiceFormat.opus;
    } catch (error) {
      await log('format probe failed $error');
    }
    await log('format ${chosen.source} ${chosen.mime}');
    return _format = chosen;
  }

  /// One non-zero sample is near -90 dBFS. Silence from the recorder is -160.
  static int peakFromDb(double db) {
    if (db <= -90) return 0;
    final linear = math.pow(10, db / 20) * 32767;
    return linear.round().clamp(1, 32767);
  }

  /// Room noise sits near the floor. Speech in the top 45 dB moves the meter.
  static double meterFromDb(double db) {
    if (db <= -45) return 0;
    return ((db + 45) / 45).clamp(0.0, 1.0);
  }

  /// Decodes [path] on the platform. Never throws.
  static Future<VoiceAnalysis> analyze(String path, {int buckets = waveformBuckets}) async {
    if (!supported) return VoiceAnalysis.failed;
    try {
      final raw = await _methods.invokeMapMethod<String, Object?>('analyze', {'path': path, 'buckets': buckets});
      if (raw == null) return VoiceAnalysis.failed;
      final peaks = raw['waveform'];
      return VoiceAnalysis(
        decoded: raw['decoded'] == true,
        durationMs: (raw['durationMs'] as num?)?.toInt() ?? 0,
        peak: (raw['peak'] as num?)?.toInt() ?? 0,
        rms: (raw['rms'] as num?)?.toDouble() ?? 0,
        peaks: peaks is List ? [for (final value in peaks) if (value is num) value.toInt()] : const [],
        reason: '${raw['reason'] ?? ''}',
      );
    } catch (error) {
      await log('analyze failed $error');
      return VoiceAnalysis.failed;
    }
  }

  static Future<void> start(String path) async {
    final format = await VoiceIo.format();
    _active = format;
    await log('start requested ${format.source}');
    await _levels?.cancel();
    _levels = null;
    _started = DateTime.now();
    _path = path;
    _peakDb = -160;
    try {
      await _rec.start(format.config, path: path);
    } catch (error) {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
      _started = null;
      _path = '';
      throw PlatformException(code: 'record_failed', message: '$error');
    }
    _levels = _rec.onAmplitudeChanged(const Duration(milliseconds: 100)).listen(
      (amp) {
        final started = _started;
        if (started == null) return;
        if (amp.max > _peakDb) _peakDb = amp.max;
        if (amp.current > _peakDb) _peakDb = amp.current;
        _dispatch({
          'kind': 'recording',
          'elapsedMs': DateTime.now().difference(started).inMilliseconds,
          'amplitude': meterFromDb(amp.current),
          'source': format.source,
          'sampleRate': format.sampleRate,
          'maxAbs': peakFromDb(_peakDb),
        });
      },
      onError: (Object error) {
        unawaited(log('amplitude error $error'));
      },
    );
    await log('start returned');
  }

  static Future<VoiceTake> stop() async {
    final started = _started;
    final path = _path;
    final format = _active;
    _started = null;
    _path = '';
    await _levels?.cancel();
    _levels = null;
    if (started == null || path.isEmpty) {
      return const VoiceTake(elapsedMs: 0, bytes: 0, rms: 0, decoded: false, maxAbs: 0);
    }
    String? stopped;
    try {
      stopped = await _rec.stop();
    } catch (error) {
      throw PlatformException(code: 'record_stop_failed', message: '$error');
    }
    final stored = (stopped == null || stopped.isEmpty) ? path : stopped;
    final file = File(stored);
    final bytes = await file.exists() ? await file.length() : 0;
    final elapsed = DateTime.now().difference(started).inMilliseconds;
    final live = peakFromDb(_peakDb);
    final heard = bytes > 0 ? await analyze(stored) : VoiceAnalysis.failed;
    final take = VoiceTake(
      elapsedMs: elapsed,
      bytes: bytes,
      rms: heard.rms,
      decoded: heard.decoded,
      maxAbs: heard.peak,
      source: format.source,
      sampleRate: format.sampleRate,
      pcmMaxAbs: live,
      pcmRms: live / 32767,
      fileMaxAbs: heard.peak,
      fileRms: heard.rms,
      fileDecoded: heard.decoded,
      container: format.container,
      mime: format.mime,
      path: stored,
      durationMs: heard.durationMs > 0 ? heard.durationMs : elapsed,
      waveform: heard.waveform,
    );
    await log(
      'stop source=${take.source} bytes=${take.bytes} elapsed=${take.elapsedMs} durationMs=${take.durationMs} livePeak=$live filePeak=${take.fileMaxAbs} fileRms=${take.fileRms.toStringAsFixed(4)} decoded=${take.decoded} reason=${heard.reason}',
    );
    return take;
  }

  static Future<AudioPlayer> _playback() async {
    final player = _player ??= AudioPlayer();
    _positionSub ??= player
        .createPositionStream(
          minPeriod: const Duration(milliseconds: 40),
          maxPeriod: const Duration(milliseconds: 100),
        )
        .listen((position) {
          _dispatch({
            'kind': 'playback',
            'positionMs': position.inMilliseconds,
            'durationMs': player.duration?.inMilliseconds ?? 0,
            'playing': player.playing,
            'completed': false,
          });
        });
    _stateSub ??= player.playerStateStream.listen((state) {
      final duration = player.duration?.inMilliseconds ?? 0;
      final completed = state.processingState == ProcessingState.completed;
      _dispatch({
        'kind': 'playback',
        if (completed) 'positionMs': duration,
        'durationMs': duration,
        'playing': state.playing && !completed,
        'completed': completed,
      });
    });
    return player;
  }

  /// Starts playback and returns the duration. `play()` is not awaited: in
  /// just_audio its future only completes when playback stops.
  static Future<int> play(String path, double speed) async {
    try {
      final player = await _playback();
      await player.stop();
      final duration = await player.setFilePath(path);
      await player.setSpeed(speed);
      unawaited(player.play().catchError((Object error) => log('play failed $error')));
      return duration?.inMilliseconds ?? 0;
    } catch (error) {
      if (error is PlatformException) rethrow;
      throw PlatformException(code: 'play_failed', message: '$error');
    }
  }

  static Future<void> pause() async {
    await _player?.pause();
  }

  static Future<void> resume() async {
    final player = _player;
    if (player == null) return;
    if (player.processingState == ProcessingState.completed) await player.seek(Duration.zero);
    unawaited(player.play().catchError((Object error) => log('play failed $error')));
  }

  static Future<void> seek(int positionMs) async {
    await _player?.seek(Duration(milliseconds: math.max(0, positionMs)));
  }

  static Future<void> speed(double value) async {
    await _player?.setSpeed(value);
  }

  static Future<void> stopPlayback() async {
    await _player?.stop();
  }
}
