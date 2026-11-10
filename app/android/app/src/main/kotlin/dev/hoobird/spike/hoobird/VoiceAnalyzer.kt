package dev.hoobird.spike.hoobird

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.Build
import android.os.SystemClock
import android.util.Log
import java.nio.ByteOrder
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.sqrt

/**
 * Decodes a voice file with the platform decoder and measures what a listener
 * will hear. The send gate and the waveform both come from this, not from the
 * live recorder meter, because a damaged container can still show a live level.
 */
object VoiceAnalyzer {
    private const val WINDOW_MS = 20
    private const val TIMEOUT_US = 10_000L
    private const val BUDGET_MS = 15_000L

    fun analyze(path: String, buckets: Int): Map<String, Any> {
        val started = SystemClock.elapsedRealtime()
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            extractor.setDataSource(path)
            val track = (0 until extractor.trackCount).firstOrNull {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
            } ?: return failed("no_audio_track")
            val input = extractor.getTrackFormat(track)
            extractor.selectTrack(track)
            val mime = input.getString(MediaFormat.KEY_MIME)!!
            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(input, null, null, 0)
            codec.start()

            var rate = input.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            var channels = input.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            var float = false
            val windows = ArrayList<Int>()
            var windowFrames = max(1, rate * WINDOW_MS / 1000)
            var windowPeak = 0
            var windowCount = 0
            var frames = 0L
            var peak = 0
            var sumSquares = 0.0
            var samples = 0L
            val info = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false

            while (!outputDone) {
                if (SystemClock.elapsedRealtime() - started > BUDGET_MS) return failed("timeout")
                if (!inputDone) {
                    val index = codec.dequeueInputBuffer(TIMEOUT_US)
                    if (index >= 0) {
                        val buffer = codec.getInputBuffer(index)!!
                        val size = extractor.readSampleData(buffer, 0)
                        if (size < 0) {
                            codec.queueInputBuffer(index, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            codec.queueInputBuffer(index, 0, size, extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }
                val out = codec.dequeueOutputBuffer(info, TIMEOUT_US)
                if (out == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    val format = codec.outputFormat
                    rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                    float = Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
                        format.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
                        format.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_FLOAT
                    windowFrames = max(1, rate * WINDOW_MS / 1000)
                } else if (out >= 0) {
                    val buffer = codec.getOutputBuffer(out)!!.order(ByteOrder.LITTLE_ENDIAN)
                    buffer.position(info.offset)
                    buffer.limit(info.offset + info.size)
                    var channel = 0
                    var framePeak = 0
                    while (buffer.remaining() >= if (float) 4 else 2) {
                        val value = if (float) {
                            (abs(buffer.float) * 32767f).toInt().coerceAtMost(32767)
                        } else {
                            abs(buffer.short.toInt()).coerceAtMost(32767)
                        }
                        if (value > peak) peak = value
                        if (value > framePeak) framePeak = value
                        sumSquares += value.toDouble() * value
                        samples++
                        channel++
                        if (channel == channels) {
                            channel = 0
                            frames++
                            if (framePeak > windowPeak) windowPeak = framePeak
                            framePeak = 0
                            windowCount++
                            if (windowCount >= windowFrames) {
                                windows.add(windowPeak)
                                windowPeak = 0
                                windowCount = 0
                            }
                        }
                    }
                    codec.releaseOutputBuffer(out, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) outputDone = true
                }
            }
            if (windowCount > 0) windows.add(windowPeak)
            val durationMs = if (rate > 0) frames * 1000 / rate else 0
            val rms = if (samples > 0) sqrt(sumSquares / samples) / 32767.0 else 0.0
            Log.i(
                "HooBirdVoice",
                "analyze mime=$mime rate=$rate channels=$channels durationMs=$durationMs peak=$peak rms=$rms",
            )
            return mapOf(
                "decoded" to (frames > 0),
                "mime" to mime,
                "sampleRate" to rate,
                "channels" to channels,
                "durationMs" to durationMs,
                "peak" to peak,
                "rms" to rms,
                "waveform" to resample(windows, buckets),
            )
        } catch (exc: Exception) {
            Log.w("HooBirdVoice", "analyze failed ${exc.javaClass.simpleName}: ${exc.message}")
            return failed(exc.javaClass.simpleName)
        } finally {
            try {
                codec?.stop()
            } catch (_: Exception) {
            }
            codec?.release()
            extractor.release()
        }
    }

    /** Peak per bucket, so a short syllable is not averaged away. */
    private fun resample(windows: List<Int>, buckets: Int): List<Int> {
        if (windows.isEmpty() || buckets <= 0) return emptyList()
        val count = minOf(buckets, windows.size)
        return List(count) { bucket ->
            val from = bucket * windows.size / count
            val to = max(from + 1, (bucket + 1) * windows.size / count)
            var best = 0
            for (i in from until to) best = max(best, windows[i])
            best
        }
    }

    private fun failed(reason: String): Map<String, Any> =
        mapOf(
            "decoded" to false,
            "reason" to reason,
            "durationMs" to 0L,
            "peak" to 0,
            "rms" to 0.0,
            "waveform" to emptyList<Int>(),
        )
}
