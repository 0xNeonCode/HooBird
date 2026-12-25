// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright 2026. Legal name of the copyright holder is not recorded in this repository.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoobird/audio_prep.dart';
import 'package:hoobird/ui/voice_bubble.dart';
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

List<int> _u32(int value) => [(value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF];

List<int> _u64(int value) => [..._u32(0), ..._u32(value)];

/// ftyp, free, mdat, moov — the layout Android's MediaMuxer writes.
/// [offset] is what `co64` says; [udta] adds a location box to `moov`.
Uint8List _muxerFile({required int Function(int payloadStart) offset, bool udta = false, bool free = true}) {
  final ftyp = _box('ftyp', ascii.encode('isom'));
  final freeBox = free ? _box('free', List.filled(8, 0)) : Uint8List(0);
  final samples = ascii.encode('AAAABBBB');
  final mdat = _box('mdat', samples);
  final payloadStart = ftyp.length + freeBox.length + 8;
  final stsz = _box('stsz', [..._u32(0), ..._u32(0), ..._u32(2), ..._u32(4), ..._u32(4)]);
  final co64 = _box('co64', [..._u32(0), ..._u32(1), ..._u64(offset(payloadStart))]);
  final stbl = _box('stbl', [...stsz, ...co64]);
  final trak = _box('trak', _box('mdia', _box('minf', stbl)));
  final moov = _box('moov', [
    ..._box('mvhd', ascii.encode('head')),
    ...trak,
    if (udta) ..._box('udta', ascii.encode('GPSLAT-48.12345')),
  ]);
  return Uint8List.fromList([...ftyp, ...freeBox, ...mdat, ...moov]);
}

int _co64(Uint8List file) {
  final at = ascii.decode(file, allowInvalid: true).indexOf('co64');
  return ByteData.sublistView(file).getUint64(at + 4 + 8);
}

void main() {
  test('MP4-Metadaten werden geleert, kein Byte verschiebt sich', () {
    final file = _muxerFile(offset: (start) => start, udta: true);
    expect(ascii.decode(file, allowInvalid: true), contains('GPSLAT-48.12345'));
    final stripped = stripMp4Metadata(file);
    final text = ascii.decode(stripped, allowInvalid: true);
    expect(text.contains('GPSLAT-48.12345'), isFalse);
    expect(stripped.length, file.length);
    expect(text.indexOf('AAAABBBB'), ascii.decode(file, allowInvalid: true).indexOf('AAAABBBB'));
    expect(_co64(stripped), _co64(file));
    expect(text.indexOf('AAAABBBB'), _co64(stripped));
    expect(stripped.sublist(4, 8), ascii.encode('ftyp'));
  });

  test('Keine MP4-Datei wird abgelehnt', () {
    expect(
      () => stripMp4Metadata(Uint8List.fromList(ascii.encode('RIFF-not-aac'))),
      throwsA(isA<AudioPrepException>()),
    );
  });

  test('Alte Sprachnachricht mit verschobenem Offset wird beim Empfang repariert', () {
    // The old stripper removed the 8-byte free box but kept co64 pointing 8 bytes too far.
    final broken = _muxerFile(offset: (start) => start + 8, free: false);
    final payload = ascii.decode(broken, allowInvalid: true).indexOf('AAAABBBB');
    expect(_co64(broken), payload + 8);
    final repaired = repairMp4ChunkOffsets(broken);
    expect(_co64(repaired), payload);
    expect(repaired.length, broken.length);
  });

  test('Eine gesunde MP4 bleibt beim Empfang unverändert', () {
    final healthy = _muxerFile(offset: (start) => start);
    expect(repairMp4ChunkOffsets(healthy), same(healthy));
    final junk = Uint8List.fromList(ascii.encode('OggS-not-mp4-at-all'));
    expect(repairMp4ChunkOffsets(junk), same(junk));
  });

  test('Ogg wird an OggS erkannt', () {
    expect(isOggFile(Uint8List.fromList(ascii.encode('OggS\x00\x02rest'))), isTrue);
    expect(isOggFile(_muxerFile(offset: (start) => start)), isFalse);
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
    expect(
      voiceTakeRejection(byteLength: 34607, elapsedMs: 4200, rms: 0.2, decoded: false, maxAbs: 8000),
      'silent',
    );
    // The offset-broken files decoded to a peak of 15 while the live meter moved.
    expect(
      voiceTakeRejection(byteLength: 82451, elapsedMs: 5060, rms: 0.0001, decoded: true, maxAbs: 15),
      'silent',
    );
    // Quiet speech with a real decoded peak is sent.
    expect(
      voiceTakeRejection(byteLength: 8000, elapsedMs: 1500, rms: 0.009, decoded: true, maxAbs: 40),
      isNull,
    );
    expect(voiceMinimumMs, 1000);
    expect(voiceMinimumBytes, 1024);
    expect(voiceSilentPeak, 32);
    expect(voiceTakeHint('too_short'), 'Zu kurz. Halte die Taste etwas länger.');
    expect(voiceTakeHint('silent'), 'Mikrofon blockiert. Nichts wurde gesendet.');
    // Peak-Gate: 32 is the floor, 31 is still silence. NaN is not a take.
    expect(
      voiceTakeRejection(byteLength: 8000, elapsedMs: 1500, rms: 0.01, decoded: true, maxAbs: 32),
      isNull,
    );
    expect(
      voiceTakeRejection(byteLength: 8000, elapsedMs: 1500, rms: 0.01, decoded: true, maxAbs: 31),
      'silent',
    );
    expect(
      voiceTakeRejection(byteLength: 8000, elapsedMs: 1500, rms: double.nan, decoded: true, maxAbs: 8000),
      'silent',
    );
  });

  test('Live-Pegel: Recorder-Stille ist null, leise Sprache hat einen Peak', () {
    expect(VoiceIo.peakFromDb(-160), 0);
    expect(VoiceIo.peakFromDb(-90), 0);
    expect(VoiceIo.peakFromDb(-40) > 0, isTrue);
    expect(VoiceIo.meterFromDb(-160), 0);
    expect(VoiceIo.meterFromDb(0), 1);
  });

  test('Wellenform im Matrix-Format 0 bis 1024, leise Sprache bleibt sichtbar', () {
    expect(waveformFromPeaks([0, 32767]), [0, 1024]);
    final quiet = waveformLevel(300); // about -41 dBFS
    expect(quiet, greaterThan(0.1));
    expect(quiet, lessThan(0.3));
    expect(waveformFromContent({
      'org.matrix.msc1767.audio': {
        'waveform': [0, 512, 1024, 4096, 'x'],
      },
    }), [0.0, 0.5, 1.0, 1.0]);
    expect(waveformFromContent({}), isEmpty);
    expect(resampleLevels([0.1, 0.9, 0.2, 0.4], 2), [0.9, 0.4]);
    expect(resampleLevels(const [], 3), [0, 0, 0]);
    expect(voiceClock(65000), '1:05');
    expect(waveformFromPeaks(const []), isEmpty);
    expect(waveformLevel(0), 0);
    expect(resampleLevels([0.2, 0.4], 0), isEmpty);
  });

  testWidgets('Eine ruhende Sprachblase zeigt nur die Dauer, Springen bleibt aus', (tester) async {
    double? seekTo;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: VoiceMessageBubble(
              levels: const [0.1, 0.8, 0.3, 0.9],
              durationMs: 10000,
              positionMs: 2500,
              active: false,
              playing: false,
              speed: 1,
              onPlay: () {},
              onSpeed: () {},
              onSeek: (fraction) => seekTo = fraction,
            ),
          ),
        ),
      ),
    );
    expect(find.text('0:10'), findsOneWidget);
    expect(find.text('0:02 / 0:10'), findsNothing);
    expect(find.byTooltip('Abspielen'), findsOneWidget);
    final wave = find.byType(CustomPaint).last;
    await tester.tapAt(tester.getTopLeft(wave) + Offset(tester.getSize(wave).width * 0.75, 18));
    expect(seekTo, isNull);
  });

  testWidgets('Sprachblase zeigt Zeit, spielt und springt in der Wellenform', (tester) async {
    var plays = 0;
    double? seekTo;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: VoiceMessageBubble(
              levels: const [0.1, 0.8, 0.3, 0.9],
              durationMs: 10000,
              positionMs: 2500,
              active: true,
              playing: true,
              speed: 1.5,
              onPlay: () => plays++,
              onSpeed: () {},
              onSeek: (fraction) => seekTo = fraction,
            ),
          ),
        ),
      ),
    );
    expect(find.text('0:02 / 0:10'), findsOneWidget);
    expect(find.text('1.5×'), findsOneWidget);
    await tester.tap(find.byTooltip('Pause'));
    expect(plays, 1);
    final wave = find.byType(CustomPaint).last;
    await tester.tapAt(tester.getTopLeft(wave) + Offset(tester.getSize(wave).width * 0.75, 18));
    expect(seekTo, closeTo(0.75, 0.05));
  });
}
