package com.folio.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintDocumentInfo
import android.print.PrintManager
import android.provider.OpenableColumns
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import java.io.ByteArrayOutputStream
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
    private var pendingSaveName: String? = null
    private var pendingSharedText: String? = null
    private var pendingSharedPdf: Map<String, Any>? = null
    private var pdfRenderer: PdfRenderer? = null
    private var pdfFd: ParcelFileDescriptor? = null
    private val pdfLock = Any()
    private val mainHandler = Handler(Looper.getMainLooper())

    companion object {
        private const val REQ_PICK = 4101
        private const val REQ_SAVE = 4102
        private const val REQ_IMAGE = 4103
        private const val REQ_PDF = 4104
        private const val REQ_PDFS = 4105
        private const val REQ_IMAGES = 4106
        private const val REQ_FOLDER = 4107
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
        // Open-with-Folio: VIEW or SEND of a PDF. Copy to cache so
        // PdfRenderer can open a real file; Dart reads it once via
        // getSharedPdf and opens Edit PDF.
        val pdfUri: Uri? = when {
            intent?.action == Intent.ACTION_VIEW &&
                intent.type == "application/pdf" -> intent.data
            intent?.action == Intent.ACTION_SEND &&
                intent.type == "application/pdf" ->
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
            else -> null
        }
        if (pdfUri != null) {
            try {
                var name = "Document.pdf"
                contentResolver.query(pdfUri, null, null, null, null)?.use { c ->
                    val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0 && c.moveToFirst()) {
                        name = c.getString(idx) ?: name
                    }
                }
                val dir = File(cacheDir, "incoming").apply { mkdirs() }
                val file = File(dir, "incoming-${System.currentTimeMillis()}.pdf")
                contentResolver.openInputStream(pdfUri)?.use { input ->
                    file.outputStream().use { input.copyTo(it) }
                } ?: throw IllegalStateException("Could not read this PDF")
                pendingSharedPdf = mapOf(
                    "name" to name, "path" to file.absolutePath,
                    "size" to file.length())
            } catch (_: Exception) {
                pendingSharedPdf = null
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
                    "pickPdf" -> {
                        if (pendingResult != null) {
                            result.error("busy", "A file operation is already open", null)
                        } else {
                            pendingResult = result
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "application/pdf"
                            }
                            startActivityForResult(intent, REQ_PDF)
                        }
                    }
                    "getSharedPdf" -> {
                        result.success(pendingSharedPdf)
                        pendingSharedPdf = null
                    }
                    "pickPdfs" -> {
                        if (pendingResult != null) {
                            result.error("busy", "A file operation is already open", null)
                        } else {
                            pendingResult = result
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "application/pdf"
                                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                            }
                            startActivityForResult(intent, REQ_PDFS)
                        }
                    }
                    "pickImages" -> {
                        if (pendingResult != null) {
                            result.error("busy", "A file operation is already open", null)
                        } else {
                            pendingResult = result
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "image/*"
                                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                            }
                            startActivityForResult(intent, REQ_IMAGES)
                        }
                    }
                    "pickOutputFolder" -> {
                        if (pendingResult != null) {
                            result.error("busy", "A file operation is already open", null)
                        } else {
                            pendingResult = result
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                            }
                            startActivityForResult(intent, REQ_FOLDER)
                        }
                    }
                    "saveToOutputFolder" -> {
                        // Writes into the folder chosen earlier (persisted
                        // SAF tree grant). Returns display name or null.
                        Thread {
                            try {
                                val prefs = getSharedPreferences("folio", MODE_PRIVATE)
                                val tree = prefs.getString("outputTree", null)
                                    ?: throw IllegalStateException("No output folder chosen")
                                val mime = call.argument<String>("mime")
                                    ?: "application/octet-stream"
                                val name = ensureExtension(
                                    call.argument<String>("name") ?: "folio-output", mime)
                                val bytes = call.argument<ByteArray>("bytes")
                                    ?: ByteArray(0)
                                val treeUri = Uri.parse(tree)
                                val docId = android.provider.DocumentsContract
                                    .getTreeDocumentId(treeUri)
                                val parentUri = android.provider.DocumentsContract
                                    .buildDocumentUriUsingTree(treeUri, docId)
                                val created = android.provider.DocumentsContract
                                    .createDocument(contentResolver, parentUri, mime, name)
                                    ?: throw IllegalStateException("Could not create file")
                                contentResolver.openOutputStream(created, "wt")?.use { out ->
                                    out.write(bytes); out.flush()
                                } ?: throw IllegalStateException("Could not write file")
                                mainHandler.post { result.success(name) }
                            } catch (e: Exception) {
                                val msg = e.message
                                mainHandler.post {
                                    result.error("folder_save_failed", msg, null)
                                }
                            }
                        }.start()
                    }
                    "jpegEncode" -> {
                        // Re-encode image bytes as JPEG (compress tool).
                        Thread {
                            try {
                                val bytes = call.argument<ByteArray>("bytes")
                                    ?: ByteArray(0)
                                val quality = (call.argument<Int>("quality") ?: 70)
                                    .coerceIn(10, 95)
                                val bitmap = android.graphics.BitmapFactory
                                    .decodeByteArray(bytes, 0, bytes.size)
                                    ?: throw IllegalArgumentException("Not an image")
                                val out = ByteArrayOutputStream()
                                bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
                                bitmap.recycle()
                                val jpeg = out.toByteArray()
                                mainHandler.post { result.success(jpeg) }
                            } catch (e: Exception) {
                                val msg = e.message
                                mainHandler.post {
                                    result.error("jpeg_failed", msg, null)
                                }
                            }
                        }.start()
                    }
                    "pdfOpen" -> {
                        // Rendering/opening off the main thread; results
                        // are posted back (MethodChannel requires it).
                        val pathArg = call.argument<String>("path")
                        Thread {
                        try {
                            val path = pathArg
                                ?: throw IllegalArgumentException("Missing path")
                            synchronized(pdfLock) {
                                closePdfLocked()
                                val fd = ParcelFileDescriptor.open(
                                    File(path), ParcelFileDescriptor.MODE_READ_ONLY)
                                val renderer = PdfRenderer(fd)
                                pdfFd = fd; pdfRenderer = renderer
                                val sizes = mutableListOf<List<Int>>()
                                for (i in 0 until renderer.pageCount) {
                                    val page = renderer.openPage(i)
                                    sizes.add(listOf(page.width, page.height))
                                    page.close()
                                }
                                val payload = mapOf(
                                    "pageCount" to renderer.pageCount,
                                    "sizes" to sizes)
                                mainHandler.post { result.success(payload) }
                            }
                        } catch (e: Exception) {
                            synchronized(pdfLock) { closePdfLocked() }
                            val msg = e.message ?: "Could not open this PDF"
                            mainHandler.post {
                                result.error("pdf_open_failed", msg, null)
                            }
                        }
                        }.start()
                    }
                    "pdfRender" -> {
                        val pageArg = call.argument<Int>("page") ?: 0
                        val widthArg = call.argument<Int>("width") ?: 900
                        Thread {
                        try {
                            val index = pageArg
                            val targetWidth = widthArg
                                .coerceIn(120, 2400)
                            synchronized(pdfLock) {
                                val renderer = pdfRenderer
                                    ?: throw IllegalStateException("No PDF is open")
                                if (index < 0 || index >= renderer.pageCount)
                                    throw IllegalArgumentException("Page out of range")
                                val page = renderer.openPage(index)
                                try {
                                    val scale = targetWidth.toFloat() / page.width
                                    val height = maxOf(1, (page.height * scale).toInt())
                                    val bitmap = Bitmap.createBitmap(
                                        targetWidth, height, Bitmap.Config.ARGB_8888)
                                    bitmap.eraseColor(Color.WHITE)
                                    page.render(bitmap, null, null,
                                        PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                    val out = ByteArrayOutputStream()
                                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                                    bitmap.recycle()
                                    val png = out.toByteArray()
                                    mainHandler.post { result.success(png) }
                                } finally { page.close() }
                            }
                        } catch (e: Exception) {
                            val msg = e.message
                            mainHandler.post {
                                result.error("pdf_render_failed", msg, null)
                            }
                        }
                        }.start()
                    }
                    "pdfClose" -> {
                        synchronized(pdfLock) { closePdfLocked() }
                        result.success(true)
                    }
                    "printPdf" -> {
                        try {
                            val name = call.argument<String>("name") ?: "Folio"
                            val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                            if (bytes.isEmpty())
                                throw IllegalArgumentException("Nothing to print")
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
                    "openUrl" -> {
                        try {
                            val url = call.argument<String>("url") ?: ""
                            val uri = Uri.parse(url)
                            if (uri.scheme != "https") {
                                throw IllegalArgumentException("Only https links")
                            }
                            startActivity(Intent(Intent.ACTION_VIEW, uri))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("open_url_failed", e.message, null)
                        }
                    }
                    "saveFile" -> {
                        if (pendingResult != null) {
                            result.error("busy", "A file operation is already open", null)
                        } else {
                            // Exact MIME + matching extension in the title:
                            // a wildcard type is what made providers create
                            // ".bin" files. Never fall back to */*.
                            val mime = call.argument<String>("mime")
                                ?.takeIf { it.contains("/") && !it.contains("*") }
                                ?: "application/octet-stream"
                            val name = ensureExtension(
                                call.argument<String>("name") ?: "folio-export",
                                mime)
                            pendingResult = result
                            pendingSaveBytes = call.argument<ByteArray>("bytes")
                            pendingSaveName = name
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = mime
                                putExtra(Intent.EXTRA_TITLE, name)
                            }
                            startActivityForResult(intent, REQ_SAVE)
                        }
                    }
                    "shareFile" -> {
                        try {
                            val mime = call.argument<String>("mime")
                                ?.takeIf { it.contains("/") && !it.contains("*") }
                                ?: "application/octet-stream"
                            val name = ensureExtension(
                                call.argument<String>("name") ?: "folio-export",
                                mime)
                            val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                            val dir = File(cacheDir, "shared").apply { mkdirs() }
                            val file = File(dir, name)
                            file.outputStream().use { out ->
                                out.write(bytes); out.flush()
                            }
                            if (file.length() != bytes.size.toLong())
                                throw IllegalStateException("Share file incomplete")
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

    /** Guarantee the file name extension matches the MIME type, so
     *  providers never invent a ".bin" name. */
    private fun ensureExtension(name: String, mime: String): String {
        val ext = when (mime) {
            "application/pdf" -> "pdf"
            "text/plain" -> "txt"
            "application/json" -> "json"
            "image/png" -> "png"
            "image/jpeg" -> "jpg"
            else -> null
        } ?: return name
        val clean = name.substringBeforeLast('.', name)
            .ifBlank { "folio-export" }
        // Keep compound names like "Title.folio.json" intact.
        return if (name.lowercase().endsWith(".$ext")) name
               else "$clean.$ext"
    }

    private fun closePdfLocked() {
        try { pdfRenderer?.close() } catch (_: Exception) {}
        try { pdfFd?.close() } catch (_: Exception) {}
        pdfRenderer = null; pdfFd = null
    }

    override fun onDestroy() {
        synchronized(pdfLock) { closePdfLocked() }
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val result = pendingResult ?: return
        if (requestCode != REQ_PICK && requestCode != REQ_SAVE && requestCode != REQ_IMAGE && requestCode != REQ_PDF && requestCode != REQ_PDFS && requestCode != REQ_IMAGES && requestCode != REQ_FOLDER) return
        pendingResult = null
        val uri: Uri? = data?.data
        if (resultCode == Activity.RESULT_OK &&
            (requestCode == REQ_PDFS || requestCode == REQ_IMAGES)) {
            try {
                val uris = mutableListOf<Uri>()
                data?.clipData?.let { clip ->
                    for (i in 0 until clip.itemCount) {
                        clip.getItemAt(i).uri?.let { uris.add(it) }
                    }
                }
                if (uris.isEmpty() && uri != null) uris.add(uri)
                val isPdf = requestCode == REQ_PDFS
                val dir = File(cacheDir, if (isPdf) "tools" else "tool-images")
                    .apply { mkdirs() }
                val stamp = System.currentTimeMillis()
                val out = mutableListOf<Map<String, Any>>()
                uris.forEachIndexed { index, itemUri ->
                    var name = if (isPdf) "Document.pdf" else "Image"
                    contentResolver.query(itemUri, null, null, null, null)?.use { c ->
                        val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0 && c.moveToFirst()) {
                            name = c.getString(idx) ?: name
                        }
                    }
                    val ext = name.substringAfterLast('.', if (isPdf) "pdf" else "img")
                    val file = File(dir, "pick-$stamp-$index.$ext")
                    contentResolver.openInputStream(itemUri)?.use { input ->
                        file.outputStream().use { input.copyTo(it) }
                    } ?: throw IllegalStateException("Could not read a chosen file")
                    out.add(mapOf(
                        "name" to name, "path" to file.absolutePath,
                        "size" to file.length()))
                }
                result.success(out)
            } catch (e: Exception) {
                result.error("file_failed", e.message, null)
            }
            return
        }
        if (requestCode == REQ_FOLDER) {
            if (resultCode != Activity.RESULT_OK || uri == null) {
                result.success(null)
                return
            }
            try {
                contentResolver.takePersistableUriPermission(
                    uri, Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                getSharedPreferences("folio", MODE_PRIVATE).edit()
                    .putString("outputTree", uri.toString()).apply()
                val docId = android.provider.DocumentsContract
                    .getTreeDocumentId(uri)
                val label = docId.substringAfterLast(':').ifBlank { docId }
                result.success(label)
            } catch (e: Exception) {
                result.error("folder_failed", e.message, null)
            }
            return
        }
        if (resultCode != Activity.RESULT_OK || uri == null) {
            // User backed out of the picker: nothing was created or
            // written by us, and Dart is told it was a cancellation.
            pendingSaveBytes = null
            pendingSaveName = null
            result.success(null)
            return
        }
        try {
            if (requestCode == REQ_PICK || requestCode == REQ_IMAGE || requestCode == REQ_PDF) {
                var name = "Imported"
                contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0 && cursor.moveToFirst()) {
                        name = cursor.getString(idx) ?: name
                    }
                }
                if (requestCode == REQ_PDF) {
                    // Copy into cache so PdfRenderer can open a real file;
                    // large PDFs never cross the channel as bytes.
                    val dir = File(cacheDir, "edit").apply { mkdirs() }
                    val file = File(dir, "current-${System.currentTimeMillis()}.pdf")
                    val input = contentResolver.openInputStream(uri)
                        ?: throw IllegalStateException("Could not read this PDF")
                    input.use { stream ->
                        file.outputStream().use { stream.copyTo(it) }
                    }
                    result.success(mapOf(
                        "name" to name,
                        "path" to file.absolutePath,
                        "size" to file.length()))
                } else {
                    val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                        ?: ByteArray(0)
                    result.success(mapOf("name" to name, "bytes" to bytes))
                }
            } else {
                val bytes = pendingSaveBytes ?: ByteArray(0)
                pendingSaveBytes = null
                val fallbackName = pendingSaveName ?: "folio-export"
                pendingSaveName = null
                // Write every byte, flush and close BEFORE reporting
                // success, then verify the provider stored them all.
                // (Previously a null stream still reported success and
                // partial files could be left behind.)
                val stream = contentResolver.openOutputStream(uri, "wt")
                    ?: throw IllegalStateException("Could not open the chosen file")
                stream.use { out ->
                    var offset = 0
                    while (offset < bytes.size) {
                        val chunk = minOf(64 * 1024, bytes.size - offset)
                        out.write(bytes, offset, chunk)
                        offset += chunk
                    }
                    out.flush()
                }
                val written = try {
                    contentResolver.openFileDescriptor(uri, "r")?.use {
                        it.statSize
                    } ?: -1L
                } catch (_: Exception) { -1L }
                if (written >= 0 && written != bytes.size.toLong()) {
                    try {
                        android.provider.DocumentsContract
                            .deleteDocument(contentResolver, uri)
                    } catch (_: Exception) {}
                    throw IllegalStateException(
                        "Save incomplete ($written of ${bytes.size} bytes); please try again")
                }
                var displayName = fallbackName
                contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0 && cursor.moveToFirst()) {
                        displayName = cursor.getString(idx) ?: displayName
                    }
                }
                result.success(displayName)
            }
        } catch (e: Exception) {
            pendingSaveBytes = null
            pendingSaveName = null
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
            .setPageCount(try {
                    ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
                        PdfRenderer(fd).use { it.pageCount }
                    }
                } catch (_: Exception) { PrintDocumentInfo.PAGE_COUNT_UNKNOWN })
            .build()
        callback?.onLayoutFinished(info, true)
    }

    override fun onWrite(
        pages: Array<out PageRange>?,
        destination: ParcelFileDescriptor?,
        cancellationSignal: CancellationSignal?,
        callback: WriteResultCallback?
    ) {
        if (cancellationSignal?.isCanceled == true) {
            callback?.onWriteCancelled()
            return
        }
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
