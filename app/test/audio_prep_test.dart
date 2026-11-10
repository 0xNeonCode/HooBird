// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright 2026. Legal name of the copyright holder is not recorded in this repository.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoobird/audio_prep.dart';
import 'package:hoobird/voice_io.dart';

Uint8List _box(String type, List<int> body) {
  final size = 8 + body.length;
  return Uint8List.fromList([
    (size >> 24) & 0xFF,
    (size >> 16) & 0xFF,
    (size >> 8) & 0xFF,
    size & 0xFF,
    ...ascii.encode(type),
    ...body,
  ]);
}

void main() {
  test('MP4-Metadaten mit Ortsmarkierung werden entfernt, Audiodaten bleiben', () {
    final udta = _box('udta', ascii.encode('GPSLAT-48.12345'));
    final moov = _box('moov', [..._box('mvhd', ascii.encode('head')), ...udta]);
    final file = Uint8List.fromList([
      ..._box('ftyp', ascii.encode('isom')),
      ...moov,
      ..._box('mdat', ascii.encode('audio-samples')),
    ]);
    expect(ascii.decode(file, allowInvalid: true), contains('GPSLAT-48.12345'));
    final stripped = stripMp4Metadata(file);
    final text = ascii.decode(stripped, allowInvalid: true);
    expect(text.contains('GPSLAT-48.12345'), isFalse);
    expect(text, contains('audio-samples'));
    expect(text, contains('mvhd'));
    expect(stripped.sublist(4, 8), ascii.encode('ftyp'));
  });

  test('Keine MP4-Datei wird abgelehnt', () {
    expect(
      () => stripMp4Metadata(Uint8List.fromList(ascii.encode('RIFF-not-aac'))),
      throwsA(isA<AudioPrepException>()),
    );
  });

  test('Zu kurze, leere oder stumme Aufnahmen werden nicht gesendet', () {
    expect(
      voiceTakeRejection(byteLength: 8000, elapsedMs: 400, rms: 0.2, decoded: true, maxAbs: 8000),
      'too_short',
    );
    expect(
      voiceTakeRejection(byteLength: 400, elapsedMs: 1500, rms: 0.2, decoded: true, maxAbs: 8000),
      'empty',
    );
    expect(
      voiceTakeRejection(byteLength: 8000, elapsedMs: 1500, rms: 0, decoded: true, maxAbs: 0),
      'silent',
    );
    expect(
      voiceTakeRejection(byteLength: 8000, elapsedMs: 1500, rms: 0.2, decoded: true, maxAbs: 8000),
      isNull,
    );
    // All-zero audio and a decode that did not run must not be sent.
    expect(
      voiceTakeRejection(byteLength: 34607, elapsedMs: 4200, rms: 0, decoded: true, maxAbs: 0),
      'silent',
    );
    expect(
      voiceTakeRejection(byteLength: 34607, elapsedMs: 4200, rms: 0.2, decoded: false, maxAbs: 8000),
      'silent',
    );
    // Quiet speech used to die on an RMS floor of 0.01. A real peak is enough.
    expect(
      voiceTakeRejection(byteLength: 8000, elapsedMs: 1500, rms: 0.009, decoded: true, maxAbs: 40),
      isNull,
    );
    expect(voiceMinimumMs, 1000);
    expect(voiceMinimumBytes, 1024);
    expect(voiceTakeHint('too_short'), 'Zu kurz. Halte die Taste etwas länger.');
    expect(voiceTakeHint('empty'), 'Mikrofon blockiert. Nichts wurde gesendet.');
    expect(voiceTakeHint('silent'), 'Mikrofon blockiert. Nichts wurde gesendet.');
  });

  test('MediaRecorder-Stille hat Peak null, leise Sprache einen Peak', () {
    expect(VoiceIo.peakFromDb(-160), 0);
    expect(VoiceIo.peakFromDb(-90), 0);
    expect(VoiceIo.peakFromDb(-40) > 0, isTrue);
    expect(VoiceIo.meterFromDb(-160), 0);
    expect(VoiceIo.meterFromDb(0), 1);
  });
}
