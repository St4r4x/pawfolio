package com.pawfolio.pawfolio

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import kotlin.concurrent.thread

/** The plugins ask through the same activity, under other numbers. */
private const val SAVE = 7201
private const val PICK = 7202

private const val ZIP = "application/zip"

/**
 * Lets the user say where a backup goes, or which one to take: the phone, a card, their
 * Drive. The other side is lib/backup/backup_place_io.dart.
 */
class Backups(private val activity: Activity, messenger: BinaryMessenger) {
    /** What the user is choosing for: the file on our side, and who is waiting. */
    private var waiting: Pair<File, MethodChannel.Result>? = null

    init {
        MethodChannel(messenger, "pawfolio/backups").setMethodCallHandler { call, result ->
            when (call.method) {
                "save" -> ask(SAVE, saving(call), File(call.argument<String>("from")!!), result)
                "pick" -> ask(PICK, picking(), File(call.argument<String>("to")!!), result)
                else -> result.notImplemented()
            }
        }
    }

    private fun saving(call: MethodCall) = Intent(Intent.ACTION_CREATE_DOCUMENT)
        .addCategory(Intent.CATEGORY_OPENABLE)
        .setType(ZIP)
        .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))

    private fun picking() = Intent(Intent.ACTION_OPEN_DOCUMENT)
        .addCategory(Intent.CATEGORY_OPENABLE)
        .setType("*/*")
        // Some apps don't know what they have kept.
        .putExtra(
            Intent.EXTRA_MIME_TYPES,
            arrayOf(ZIP, "application/x-zip-compressed", "application/octet-stream"),
        )

    private fun ask(request: Int, intent: Intent, file: File, result: MethodChannel.Result) {
        // Only the last one asked for has a page to be chosen on.
        waiting?.second?.success(false)
        waiting = file to result
        try {
            activity.startActivityForResult(intent, request)
        } catch (error: ActivityNotFoundException) {
            waiting = null
            result.error("backup", error.message, null)
        }
    }

    /** Whether [request] was one of ours. */
    fun onActivityResult(request: Int, chosen: Uri?): Boolean {
        if (request != SAVE && request != PICK) return false
        val (file, result) = waiting ?: return true
        waiting = null
        if (chosen == null) {
            result.success(false)
            return true
        }
        val files = activity.contentResolver
        thread {
            val error = try {
                if (request == SAVE) {
                    // Over whatever was there under that name, all of it.
                    copy(file.inputStream(), files.openOutputStream(chosen, "wt"))
                } else {
                    copy(files.openInputStream(chosen), file.outputStream())
                }
                null
            } catch (error: Exception) {
                // Another app keeps the file, and may fail in any way.
                if (request == SAVE) {
                    // Cut short, it would only be mistaken for a backup.
                    runCatching { DocumentsContract.deleteDocument(files, chosen) }
                }
                error
            }
            activity.runOnUiThread {
                if (error == null) result.success(true) else result.error("backup", "$error", null)
            }
        }
        return true
    }

    private fun copy(from: InputStream?, to: OutputStream?) {
        from.use { source ->
            to.use { target ->
                if (source == null || target == null) throw IOException("Nothing there")
                source.copyTo(target)
            }
        }
    }
}
