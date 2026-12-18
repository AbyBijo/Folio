package com.abybijo.folio

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintDocumentInfo
import android.print.PrintManager
import android.provider.OpenableColumns
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Folio platform channel `folio/files`:
 * - getDocsDir: app-private files directory (document storage)
 * - pickFile: Storage Access Framework open (any type), returns
 *   {name, bytes} or null when cancelled
 * - saveFile: Storage Access Framework create-document, writes bytes
 * - shareFile: writes to cache/shared and opens the share sheet
 * - getSharedText: text/plain SEND intent text, consumed once
 * No storage permissions are requested; SAF grants are per-file.
 */
class MainActivity : FlutterActivity() {

    private var pendingResult: MethodChannel.Result? = null
    private var pendingSaveBytes: ByteArray? = null
    private var pendingSharedText: String? = null

    companion object {
        private const val REQ_PICK = 4101
        private const val REQ_SAVE = 4102
        private const val REQ_IMAGE = 4103
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleShareIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleShareIntent(intent)
        setIntent(intent)
    }

    private fun handleShareIntent(intent: Intent?) {
        if (intent?.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            intent.getStringExtra(Intent.EXTRA_TEXT)?.let {
                if (it.isNotBlank()) pendingSharedText = it
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "folio/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDocsDir" -> result.success(filesDir.absolutePath)
                    "getSharedText" -> {
                        result.success(pendingSharedText)
                        pendingSharedText = null
                    }
                    "pickFile" -> {
                        if (pendingResult != null) {
                            result.error("busy", "A file operation is already open", null)
                        } else {
                            pendingResult = result
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                            }
                            startActivityForResult(intent, REQ_PICK)
                        }
                    }
                    "pickImage" -> {
                        if (pendingResult != null) {
                            result.error("busy", "A file operation is already open", null)
                        } else {
                            pendingResult = result
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "image/*"
                            }
                            startActivityForResult(intent, REQ_IMAGE)
                        }
                    }
                    "printPdf" -> {
                        try {
                            val name = call.argument<String>("name") ?: "Folio"
                            val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                            val dir = File(cacheDir, "print").apply { mkdirs() }
                            val file = File(dir, "folio-print.pdf")
                            file.writeBytes(bytes)
                            val printManager =
                                getSystemService(PRINT_SERVICE) as PrintManager
                            printManager.print(
                                name, FolioPrintAdapter(file, name),
                                PrintAttributes.Builder().build()
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("print_failed", e.message, null)
                        }
                    }
                    "saveFile" -> {
                        if (pendingResult != null) {
                            result.error("busy", "A file operation is already open", null)
                        } else {
                            pendingResult = result
                            pendingSaveBytes = call.argument<ByteArray>("bytes")
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = call.argument<String>("mime") ?: "*/*"
                                putExtra(
                                    Intent.EXTRA_TITLE,
                                    call.argument<String>("name") ?: "folio-export"
                                )
                            }
                            startActivityForResult(intent, REQ_SAVE)
                        }
                    }
                    "shareFile" -> {
                        try {
                            val name = call.argument<String>("name") ?: "folio-export"
                            val mime = call.argument<String>("mime") ?: "*/*"
                            val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                            val dir = File(cacheDir, "shared").apply { mkdirs() }
                            val file = File(dir, name)
                            file.writeBytes(bytes)
                            val uri = FileProvider.getUriForFile(
                                this, "$packageName.fileprovider", file
                            )
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = mime
                                putExtra(Intent.EXTRA_STREAM, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(send, name))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("share_failed", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val result = pendingResult ?: return
        if (requestCode != REQ_PICK && requestCode != REQ_SAVE && requestCode != REQ_IMAGE) return
        pendingResult = null
        val uri: Uri? = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pendingSaveBytes = null
            if (requestCode == REQ_PICK || requestCode == REQ_IMAGE) result.success(null)
            else result.success(false)
            return
        }
        try {
            if (requestCode == REQ_PICK || requestCode == REQ_IMAGE) {
                val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                    ?: ByteArray(0)
                var name = "Imported"
                contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0 && cursor.moveToFirst()) {
                        name = cursor.getString(idx) ?: name
                    }
                }
                result.success(mapOf("name" to name, "bytes" to bytes))
            } else {
                val bytes = pendingSaveBytes ?: ByteArray(0)
                pendingSaveBytes = null
                contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                result.success(true)
            }
        } catch (e: Exception) {
            pendingSaveBytes = null
            result.error("file_failed", e.message, null)
        }
    }
}

/** Prints a generated PDF file through Android PrintManager. */
private class FolioPrintAdapter(
    private val file: File,
    private val jobName: String
) : PrintDocumentAdapter() {
    override fun onLayout(
        oldAttributes: PrintAttributes?,
        newAttributes: PrintAttributes?,
        cancellationSignal: CancellationSignal?,
        callback: LayoutResultCallback?,
        extras: Bundle?
    ) {
        if (cancellationSignal?.isCanceled == true) {
            callback?.onLayoutCancelled()
            return
        }
        val info = PrintDocumentInfo.Builder(jobName)
            .setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT)
            .setPageCount(PrintDocumentInfo.PAGE_COUNT_UNKNOWN)
            .build()
        callback?.onLayoutFinished(info, true)
    }

    override fun onWrite(
        pages: Array<out PageRange>?,
        destination: ParcelFileDescriptor?,
        cancellationSignal: CancellationSignal?,
        callback: WriteResultCallback?
    ) {
        try {
            file.inputStream().use { input ->
                ParcelFileDescriptor.AutoCloseOutputStream(destination).use { output ->
                    input.copyTo(output)
                }
            }
            callback?.onWriteFinished(arrayOf(PageRange.ALL_PAGES))
        } catch (e: Exception) {
            callback?.onWriteFailed(e.message)
        }
    }
}
