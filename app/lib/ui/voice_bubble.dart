// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright 2026. Legal name of the copyright holder is not recorded in this repository.

import 'dart:math' as math;

import 'package:flutter/material.dart';

String voiceClock(int ms) {
  final seconds = (ms / 1000).floor().clamp(0, 359999);
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// Takes [levels] (0 to 1) to [count] bars by the loudest value per bar.
List<double> resampleLevels(List<double> levels, int count) {
  if (count <= 0) return const [];
  if (levels.isEmpty) return List.filled(count, 0);
  return List.generate(count, (bar) {
    final from = bar * levels.length ~/ count;
    final to = math.max(from + 1, (bar + 1) * levels.length ~/ count);
    var best = 0.0;
    for (var i = from; i < to && i < levels.length; i++) {
      best = math.max(best, levels[i]);
    }
    return best.clamp(0.0, 1.0);
  });
}

/// Level over the whole voice note. Played bars take the accent colour, the
/// bar under the playhead is drawn taller, so the level at the current
/// position is visible while it plays.
class VoiceWaveformPainter extends CustomPainter {
  VoiceWaveformPainter({
    required this.levels,
    required this.progress,
    required this.playing,
    required this.played,
    required this.upcoming,
  });

  static const barWidth = 3.0;
  static const barGap = 2.0;

  final List<double> levels;
  final double progress;
  final bool playing;
  final Color played;
  final Color upcoming;

  @override
  void paint(Canvas canvas, Size size) {
    final count = math.max(1, (size.width / (barWidth + barGap)).floor());
    final bars = resampleLevels(levels, count);
    final head = (progress.clamp(0.0, 1.0) * count).floor().clamp(0, count - 1);
    final paint = Paint()
      ..strokeWidth = barWidth
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final level = levels.isEmpty ? 0.08 : math.max(0.06, bars[i]);
      final isHead = playing && i == head;
      final scale = isHead ? 1.0 : 0.82;
      final height = math.max(barWidth, level * size.height * scale);
      final x = i * (barWidth + barGap) + barWidth / 2;
      paint.color = (progress > 0 && i <= head) ? played : upcoming;
      if (isHead) paint.color = played;
      canvas.drawLine(
        Offset(x, (size.height - height) / 2),
        Offset(x, (size.height + height) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(VoiceWaveformPainter old) =>
      old.levels != levels || old.progress != progress || old.playing != playing || old.played != played || old.upcoming != upcoming;
}

class VoiceMessageBubble extends StatelessWidget {
  const VoiceMessageBubble({
    super.key,
    required this.levels,
    required this.durationMs,
    required this.positionMs,
    required this.active,
    required this.playing,
    required this.speed,
    required this.onPlay,
    required this.onSpeed,
    required this.onSeek,
    this.loading = false,
  });

  final List<double> levels;
  final int durationMs;
  final int positionMs;

  /// This note is the one loaded in the player.
  final bool active;
  final bool playing;
  final double speed;
  final bool loading;
  final VoidCallback onPlay;
  final VoidCallback onSpeed;
  final void Function(double fraction) onSeek;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = active && durationMs > 0 ? (positionMs / durationMs).clamp(0.0, 1.0) : 0.0;
    final time = active ? '${voiceClock(positionMs)} / ${voiceClock(durationMs)}' : voiceClock(durationMs);
    final speedLabel = speed == speed.roundToDouble() ? '${speed.toInt()}×' : '$speed×';
    return SizedBox(
      width: 240,
      child: Row(
        children: [
          IconButton.filledTonal(
            tooltip: playing ? 'Pause' : 'Abspielen',
            onPressed: loading ? null : onPlay,
            icon: loading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(playing ? Icons.pause : Icons.play_arrow),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    void seekAt(double dx) {
                      if (!active || constraints.maxWidth <= 0) return;
                      onSeek((dx / constraints.maxWidth).clamp(0.0, 1.0));
                    }

                    return Semantics(
                      label: 'Pegelverlauf der Sprachnachricht',
                      value: time,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) => seekAt(details.localPosition.dx),
                        onHorizontalDragUpdate: (details) => seekAt(details.localPosition.dx),
                        child: SizedBox(
                          height: 36,
                          width: constraints.maxWidth,
                          child: CustomPaint(
                            painter: VoiceWaveformPainter(
                              levels: levels,
                              progress: progress,
                              playing: playing,
                              played: scheme.primary,
                              upcoming: scheme.onSurfaceVariant.withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                Row(
                  children: [
                    Text(time, style: Theme.of(context).textTheme.labelSmall),
                    const Spacer(),
                    InkWell(
                      onTap: onSpeed,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Text(
                          speedLabel,
                          semanticsLabel: 'Tempo $speedLabel',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
