// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright 2026. Legal name of the copyright holder is not recorded in this repository.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

/// Result of stopping a take. [maxAbs] is zero only when the recorder
/// reported no peak. Quiet speech keeps a positive peak.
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
}

/// Android voice notes through the same libraries as 0xProximity:
/// `record` writes AAC-LC in an m4a file, `just_audio` plays that file.
///
/// The previous AudioRecord → MediaCodec → MediaMuxer path is not used.
/// Permission and the logcat line stay on the platform channel so a blocked
/// microphone can still open system settings and `adb logcat -s HooBirdVoice`
/// still shows the take.
class VoiceIo {
  static const _methods = MethodChannel('dev.hoobird.spike.hoobird/voice');

  /// Same call 0xProximity uses. The package default is 44.1 kHz AAC-LC.
  static const _config = RecordConfig(encoder: AudioEncoder.aacLc);

  static final _listeners = <void Function(Map<String, Object?>)>{};
  static AudioRecorder? _recorder;
  static StreamSubscription<Amplitude>? _levels;
  static AudioPlayer? _player;
  static StreamSubscription<Duration>? _positionSub;
  static DateTime? _started;
  static String _path = '';
  static double _peakDb = -160;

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
    if (parsed['kind'] == 'recording') {
      // ignore: avoid_print
      print(
        'HooBirdVoice tick amp=${parsed['amplitude']} source=${parsed['source']} rate=${parsed['sampleRate']} max=${parsed['maxAbs']} rms=${parsed['rms']} elapsed=${parsed['elapsedMs']}',
      );
    }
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

  /// MediaRecorder silence is about -160 dBFS. One non-zero sample is near -90.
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

  static Future<void> start(String path) async {
    await log('start requested record/aacLc');
    await _levels?.cancel();
    _levels = null;
    _started = DateTime.now();
    _path = path;
    _peakDb = -160;
    try {
      await _rec.start(_config, path: path);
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
        final peak = peakFromDb(_peakDb);
        _dispatch({
          'kind': 'recording',
          'elapsedMs': DateTime.now().difference(started).inMilliseconds,
          'amplitude': meterFromDb(amp.current),
          'source': 'record/aacLc',
          'sampleRate': 44100,
          'maxAbs': peak,
          'rms': peak / 32767,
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
    final peak = peakFromDb(_peakDb);
    final decoded = bytes > 0 && await _filePlays(stored);
    final take = VoiceTake(
      elapsedMs: elapsed,
      bytes: bytes,
      rms: peak / 32767,
      decoded: decoded,
      maxAbs: peak,
      source: 'record/aacLc',
      sampleRate: 44100,
      pcmMaxAbs: peak,
      pcmRms: peak / 32767,
      fileMaxAbs: peak,
      fileRms: peak / 32767,
      fileDecoded: decoded,
      container: 'm4a',
      mime: 'audio/mp4',
      path: stored,
    );
    await log(
      'stop source=${take.source} rate=${take.sampleRate} bytes=${take.bytes} elapsed=${take.elapsedMs} peakDb=$_peakDb gateMax=${take.maxAbs} decoded=${take.decoded} container=${take.container}',
    );
    return take;
  }

  static Future<bool> _filePlays(String path) async {
    final probe = AudioPlayer();
    try {
      final duration = await probe.setFilePath(path);
      return duration != null && duration > Duration.zero;
    } catch (error) {
      await log('decode failed $error');
      return false;
    } finally {
      await probe.dispose();
    }
  }

  static Future<AudioPlayer> _playback() async {
    final player = _player ??= AudioPlayer();
    if (_positionSub == null) {
      _positionSub = player.positionStream.listen((position) {
        _dispatch({
          'kind': 'playback',
          'positionMs': position.inMilliseconds,
          'durationMs': player.duration?.inMilliseconds ?? 0,
          'completed': false,
        });
      });
      player.playerStateStream.listen((state) {
        if (state.processingState != ProcessingState.completed) return;
        final duration = player.duration?.inMilliseconds ?? 0;
        _dispatch({
          'kind': 'playback',
          'positionMs': duration,
          'durationMs': duration,
          'completed': true,
        });
      });
    }
    return player;
  }

  static Future<int> play(String path, double speed) async {
    try {
      final player = await _playback();
      await player.stop();
      final duration = await player.setFilePath(path);
      await player.setSpeed(speed);
      await player.play();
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
    await _player?.play();
  }

  static Future<void> speed(double value) async {
    await _player?.setSpeed(value);
  }

  static Future<void> stopPlayback() async {
    await _player?.stop();
  }
}
