// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright 2026. Legal name of the copyright holder is not recorded in this repository.

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

class AudioPrepException implements Exception {
  AudioPrepException(this.message);

  final String message;

  @override
  String toString() => message;
}

const _blankBoxes = {'udta', 'meta', 'uuid', 'free', 'skip', 'ilst'};
const _containerBoxes = {'moov', 'trak', 'mdia', 'minf', 'stbl', 'edts', 'dinf', 'mvex', 'moof', 'traf'};

class _Box {
  _Box(this.type, this.start, this.header, this.size);

  final String type;
  final int start;
  final int header;
  final int size;

  int get bodyStart => start + header;
  int get end => start + size;
}

List<_Box> _boxes(Uint8List data, int from, int to) {
  final boxes = <_Box>[];
  var index = from;
  while (index + 8 <= to) {
    final size32 = _u32(data, index);
    var header = 8;
    var size = size32;
    if (size32 == 1) {
      if (index + 16 > to) throw AudioPrepException('Die Aufnahme ist beschädigt. Sie wurde nicht gesendet.');
      size = _u64(data, index + 8);
      header = 16;
    } else if (size32 == 0) {
      size = to - index;
    }
    if (size < header || index + size > to) {
      throw AudioPrepException('Die Aufnahme ist beschädigt. Sie wurde nicht gesendet.');
    }
    boxes.add(_Box(ascii.decode(data.sublist(index + 4, index + 8), allowInvalid: true), index, header, size));
    index += size;
  }
  if (index != to) throw AudioPrepException('Die Aufnahme ist beschädigt. Sie wurde nicht gesendet.');
  return boxes;
}

/// Blank MP4 boxes that can carry a tool name, a cover, or a location.
///
/// Each such box becomes a `free` box of the same size with a zero body, so
/// no byte moves and the `stco`/`co64` chunk offsets keep pointing at the
/// audio in `mdat`. Removing the box instead shifted `mdat` and made every
/// receiver decode silence.
Uint8List stripMp4Metadata(Uint8List data) {
  if (data.length < 12 || ascii.decode(data.sublist(4, 8), allowInvalid: true) != 'ftyp') {
    throw AudioPrepException('Die Aufnahme ist kein gültiges AAC. Sie wurde nicht gesendet.');
  }
  final out = Uint8List.fromList(data);
  _blank(out, 0, out.length);
  return out;
}

void _blank(Uint8List data, int from, int to) {
  for (final box in _boxes(data, from, to)) {
    if (_blankBoxes.contains(box.type)) {
      data.setRange(box.start + 4, box.start + 8, ascii.encode('free'));
      data.fillRange(box.bodyStart, box.end, 0);
    } else if (_containerBoxes.contains(box.type)) {
      _blank(data, box.bodyStart, box.end);
    }
  }
}

/// Voice notes sent before the `free` fix have chunk offsets that point past
/// the audio by the size of the removed boxes. If the samples fill `mdat`
/// exactly and the offsets overrun it, move them back. Anything else is left
/// as it is.
Uint8List repairMp4ChunkOffsets(Uint8List data) {
  try {
    if (data.length < 12 || ascii.decode(data.sublist(4, 8), allowInvalid: true) != 'ftyp') return data;
    final top = _boxes(data, 0, data.length);
    final mdats = top.where((box) => box.type == 'mdat').toList();
    final moovs = top.where((box) => box.type == 'moov').toList();
    if (mdats.length != 1 || moovs.length != 1) return data;
    final traks = _boxes(data, moovs.single.bodyStart, moovs.single.end).where((box) => box.type == 'trak').toList();
    if (traks.length != 1) return data;
    final stbl = _find(data, traks.single, const ['mdia', 'minf', 'stbl']);
    if (stbl == null) return data;
    final children = _boxes(data, stbl.bodyStart, stbl.end);
    final stsz = children.where((box) => box.type == 'stsz').firstOrNull;
    final offsets = children.where((box) => box.type == 'stco' || box.type == 'co64').firstOrNull;
    if (stsz == null || offsets == null) return data;

    final uniform = _u32(data, stsz.bodyStart + 4);
    final count = _u32(data, stsz.bodyStart + 8);
    var total = 0;
    for (var i = 0; i < count; i++) {
      total += uniform != 0 ? uniform : _u32(data, stsz.bodyStart + 12 + 4 * i);
    }
    final mdat = mdats.single;
    final payloadStart = mdat.bodyStart;
    final payloadEnd = mdat.end;
    if (total != payloadEnd - payloadStart) return data;

    final wide = offsets.type == 'co64';
    final entries = _u32(data, offsets.bodyStart + 4);
    final base = offsets.bodyStart + 8;
    var first = -1;
    for (var i = 0; i < entries; i++) {
      final value = wide ? _u64(data, base + 8 * i) : _u32(data, base + 4 * i);
      if (first < 0 || value < first) first = value;
    }
    final shift = first - payloadStart;
    if (first < 0 || shift <= 0 || first + total <= payloadEnd) return data;

    final out = Uint8List.fromList(data);
    final view = ByteData.sublistView(out);
    for (var i = 0; i < entries; i++) {
      if (wide) {
        view.setUint64(base + 8 * i, _u64(data, base + 8 * i) - shift);
      } else {
        view.setUint32(base + 4 * i, _u32(data, base + 4 * i) - shift);
      }
    }
    return out;
  } on AudioPrepException {
    return data;
  } on RangeError {
    return data;
  }
}

_Box? _find(Uint8List data, _Box parent, List<String> path) {
  var current = parent;
  for (final type in path) {
    final next = _boxes(data, current.bodyStart, current.end).where((box) => box.type == type).firstOrNull;
    if (next == null) return null;
    current = next;
  }
  return current;
}

/// Ogg pages start with `OggS`. Opus voice notes from `record` are Ogg.
bool isOggFile(Uint8List data) => data.length > 4 && ascii.decode(data.sublist(0, 4), allowInvalid: true) == 'OggS';

int _u32(Uint8List data, int offset) {
  return (data[offset] << 24) | (data[offset + 1] << 16) | (data[offset + 2] << 8) | data[offset + 3];
}

int _u64(Uint8List data, int offset) {
  var value = 0;
  for (var i = 0; i < 8; i++) {
    value = (value << 8) | data[offset + i];
  }
  return value;
}

/// Under a second is a slip. A tiny file has no audio payload.
const voiceMinimumMs = 1000;

/// Opus at 32 kbit/s is about 4 kB per second. Under this is not a take.
const voiceMinimumBytes = 1024;

/// Decoded peak below this is a muted or broken capture, about −60 dBFS.
/// A live phone microphone in a quiet room peaks in the hundreds or more.
/// The broken offset files decoded to a peak of 15.
const voiceSilentPeak = 32;

/// [maxAbs] and [decoded] come from decoding the file that would be sent.
/// Quiet speech stays. Only a file that does not decode or is near digital
/// silence is held back.
String? voiceTakeRejection({
  required int byteLength,
  required int elapsedMs,
  required double rms,
  required bool decoded,
  required int maxAbs,
}) {
  if (elapsedMs < voiceMinimumMs) return 'too_short';
  if (byteLength < voiceMinimumBytes) return 'empty';
  if (rms.isNaN || !decoded || maxAbs < voiceSilentPeak) return 'silent';
  return null;
}

/// A short hold is a slip. An empty file, a failed decode, or silence is a blocked mic.
String voiceTakeHint(String reason) {
  if (reason == 'too_short') return 'Zu kurz. Halte die Taste etwas länger.';
  return 'Mikrofon blockiert. Nichts wurde gesendet.';
}

/// Matrix voice waveform (MSC1767): integers 0 to 1024. The scale is in dB
/// over the top 50 dB so quiet speech is still visible.
List<int> waveformFromPeaks(List<int> peaks) {
  return [for (final peak in peaks) (waveformLevel(peak) * 1024).round()];
}

double waveformLevel(int peak) {
  if (peak <= 0) return 0;
  final db = 20 * math.log(peak / 32767) / math.ln10;
  return ((db + 50) / 50).clamp(0.0, 1.0);
}

/// Reads `org.matrix.msc1767.audio.waveform` from an event. Other clients send
/// 0 to 1024. Anything outside that or not a number is dropped.
List<double> waveformFromContent(Map<String, Object?> content) {
  final audio = content['org.matrix.msc1767.audio'];
  if (audio is! Map) return const [];
  final raw = audio['waveform'];
  if (raw is! List) return const [];
  return [
    for (final value in raw)
      if (value is num && value.isFinite) (value / 1024).clamp(0.0, 1.0).toDouble(),
  ];
}
