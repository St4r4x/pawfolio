package com.pawfolio.pawfolio

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaDataSource
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.FrameDropEffect
import androidx.media3.effect.Presentation
import androidx.media3.transformer.AudioEncoderSettings
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.InAppMp4Muxer
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.concurrent.thread
import kotlin.math.max
import kotlin.math.min

private const val SOUND_BIT_RATE = 64_000

/** Between two looks at how much of a video is done, in milliseconds. */
private const val PROGRESS_DELAY = 250L

/** Makes a video light enough to be sent. The other side is lib/videos_io.dart. */
@OptIn(UnstableApi::class)
class Videos(private val context: Context, messenger: BinaryMessenger) {
    private val main = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "pawfolio/videos")

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "length" -> aside(result) {
                    read({ setDataSource(call.arguments as String) }) {
                        number(MediaMetadataRetriever.METADATA_KEY_DURATION)
                    }
                }
                "shrink" -> shrink(call, result)
                "picture" -> aside(result) {
                    read({ setDataSource(Held(call.argument("video")!!)) }) {
                        picture(call.argument("side")!!)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Answers with [work], done without keeping the app from drawing. */
    private fun aside(result: MethodChannel.Result, work: () -> Any?) = thread {
        val answer = runCatching(work)
        main.post {
            answer.fold(result::success) { result.error("video", it.toString(), null) }
        }
    }

    private fun <T> read(
        open: MediaMetadataRetriever.() -> Unit,
        ask: MediaMetadataRetriever.() -> T,
    ): T = MediaMetadataRetriever().run {
        try {
            open()
            ask()
        } finally {
            release()
        }
    }

    private fun MediaMetadataRetriever.number(key: Int) = extractMetadata(key)!!.toLong()

    /** Keeps what comes after "start", for "length" at most, without where it was filmed. */
    private fun shrink(call: MethodCall, result: MethodChannel.Result) {
        val from = File(call.argument<String>("from")!!)
        val side = call.argument<Int>("side")!!
        val start = call.argument<Number>("start")!!.toLong()
        aside(object : MethodChannel.Result by result {
            override fun success(answer: Any?) {
                val (shorterSide, end) = answer as Pair<*, *>
                val video = MediaItem.Builder()
                    .setUri(Uri.fromFile(from))
                    .setClippingConfiguration(
                        MediaItem.ClippingConfiguration.Builder()
                            .setStartPositionMs(start)
                            .setEndPositionMs(end as Long)
                            .build(),
                    )
                    .build()
                val effects = buildList<Effect> {
                    // Never made larger than it is.
                    if (shorterSide as Long > side) add(Presentation.createForShortSide(side))
                    add(FrameDropEffect.createDefaultFrameDropEffect(30f))
                }
                export(
                    EditedMediaItem.Builder(video).setEffects(Effects(emptyList(), effects)).build(),
                    call,
                    result,
                )
            }
        }) {
            read({ setDataSource(from.path) }) {
                val width = number(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                val height = number(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                val length = number(MediaMetadataRetriever.METADATA_KEY_DURATION)
                val end = start + call.argument<Number>("length")!!.toLong()
                min(width, height) to max(start + 1, min(length, end))
            }
        }
    }

    private fun export(video: EditedMediaItem, call: MethodCall, result: MethodChannel.Result) {
        val to = call.argument<String>("to")!!
        val encoders = DefaultEncoderFactory.Builder(context)
            .setRequestedVideoEncoderSettings(
                VideoEncoderSettings.Builder().setBitrate(call.argument<Int>("bitRate")!!).build(),
            )
            .setRequestedAudioEncoderSettings(
                AudioEncoderSettings.Builder().setBitrate(SOUND_BIT_RATE).build(),
            )
            .build()
        val sequence = EditedMediaItemSequence.Builder(video).build()
        val transformer = Transformer.Builder(context)
            // What any phone and any browser can play.
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .setPortraitEncodingEnabled(true)
            .setEncoderFactory(encoders)
            // Where it was filmed, among others.
            .setMuxerFactory(InAppMp4Muxer.Factory { it.clear() })
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exported: ExportResult) =
                    result.success(null)

                override fun onError(
                    composition: Composition,
                    exported: ExportResult,
                    error: ExportException,
                ) = result.error("video", "${error.errorCodeName}: ${error.cause}", null)
            })
            .build()
        transformer.start(
            Composition.Builder(sequence)
                .setHdrMode(Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL)
                .build(),
            to,
        )
        follow(transformer, to)
    }

    /** Tells how much of the video written [to] a file is done, until it is over. */
    private fun follow(transformer: Transformer, to: String) {
        val done = ProgressHolder()
        val look = object : Runnable {
            override fun run() {
                val state = transformer.getProgress(done)
                if (state == Transformer.PROGRESS_STATE_NOT_STARTED) return
                if (state == Transformer.PROGRESS_STATE_AVAILABLE) {
                    channel.invokeMethod("progress", mapOf("to" to to, "percent" to done.progress))
                }
                main.postDelayed(this, PROGRESS_DELAY)
            }
        }
        main.postDelayed(look, PROGRESS_DELAY)
    }

    /** A JPEG, [side] wide on its shorter side. Not of the very start, often blurred or black. */
    private fun MediaMetadataRetriever.picture(side: Int): ByteArray {
        val length = number(MediaMetadataRetriever.METADATA_KEY_DURATION)
        val at = min(1_000, length / 2) * 1_000
        val frame = checkNotNull(getFrameAtTime(at, MediaMetadataRetriever.OPTION_CLOSEST))
        val scale = min(1f, side.toFloat() / min(frame.width, frame.height))
        val small = Bitmap.createScaledBitmap(
            frame,
            (frame.width * scale).toInt(),
            (frame.height * scale).toInt(),
            true,
        )
        return ByteArrayOutputStream().also {
            small.compress(Bitmap.CompressFormat.JPEG, 80, it)
        }.toByteArray()
    }
}

/** A video that isn't in a file. */
private class Held(private val bytes: ByteArray) : MediaDataSource() {
    override fun getSize() = bytes.size.toLong()

    override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
        if (position >= bytes.size) return -1
        val count = min(size, bytes.size - position.toInt())
        bytes.copyInto(buffer, offset, position.toInt(), position.toInt() + count)
        return count
    }

    override fun close() = Unit
}
