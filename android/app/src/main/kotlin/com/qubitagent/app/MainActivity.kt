package com.qubitagent.app

import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.qubitagent.app/saf"
        private const val PICK_DIRECTORY_REQUEST = 4711
    }

    private var pendingPickResult: MethodChannel.Result? = null

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_DIRECTORY_REQUEST) return
        val result = pendingPickResult
        pendingPickResult = null
        val uri = if (resultCode == RESULT_OK) data?.data else null
        if (uri == null) {
            result?.success(null)
            return
        }
        try {
            contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
        } catch (_: SecurityException) {
            // Some providers do not grant persistable permissions; writing may still work.
        }
        result?.success(uri.toString())
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "pickDirectory" -> pickDirectory(call, result)
                        "writeFile" -> writeFile(call, result)
                        "writeDefaultFile" -> writeDefaultFile(call, result)
                        "verifyFile" -> verifyFile(call, result)
                        "openFile" -> openFile(call, result)
                        "shareFile" -> shareFile(call, result)
                        "deleteFile" -> deleteFile(call, result)
                        "revealFolder" -> revealFolder(call, result)
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("saf_error", e.message ?: "error", null)
                }
            }
    }

    private fun pickDirectory(call: MethodCall, result: MethodChannel.Result) {
        if (pendingPickResult != null) {
            result.error("pick_in_progress", "A directory picker is already open", null)
            return
        }
        pendingPickResult = result
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                )
            }
            startActivityForResult(intent, PICK_DIRECTORY_REQUEST)
        } catch (e: Exception) {
            pendingPickResult = null
            result.error("pick_failed", e.message ?: "error", null)
        }
    }

    private fun writeFile(call: MethodCall, result: MethodChannel.Result) {
        val treeUriString = call.argument<String>("treeUri")
        val relativePath = call.argument<String>("relativePath") ?: ""
        val fileName = call.argument<String>("fileName")
        val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
        val bytes = call.argument<ByteArray>("bytes")
        if (treeUriString.isNullOrEmpty() || fileName.isNullOrEmpty() || bytes == null) {
            result.error("invalid_args", "Missing writeFile arguments", null)
            return
        }
        val treeUri = Uri.parse(treeUriString)
        val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
        var parentDocUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, treeDocId)
        val segments = relativePath.split('/').filter { it.isNotBlank() }
        for (segment in segments) {
            parentDocUri = ensureFolder(treeUri, parentDocUri, segment)
        }
        val existing = findChild(parentDocUri, fileName)
        if (existing != null) {
            try {
                DocumentsContract.deleteDocument(contentResolver, existing)
            } catch (_: Exception) {
                // If deletion is not supported the provider will create a distinct document.
            }
        }
        val fileUri = DocumentsContract.createDocument(
            contentResolver,
            parentDocUri,
            mimeType,
            fileName
        ) ?: throw IOException("createDocument failed")
        contentResolver.openOutputStream(fileUri, "wt")?.use { out ->
            out.write(bytes)
            out.flush()
        } ?: throw IOException("openOutputStream failed")
        result.success(fileUri.toString())
    }

    /**
     * Writes into public Documents/QubitAgent/... without requiring a SAF pick.
     * Uses MediaStore on Android 10+ (scoped storage friendly); falls back to
     * the legacy public Documents directory on older devices.
     */
    private fun writeDefaultFile(call: MethodCall, result: MethodChannel.Result) {
        val relativePath = call.argument<String>("relativePath") ?: ""
        val fileName = call.argument<String>("fileName")
        val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
        val bytes = call.argument<ByteArray>("bytes")
        if (fileName.isNullOrEmpty() || bytes == null) {
            result.error("invalid_args", "Missing writeDefaultFile arguments", null)
            return
        }
        val cleanRelative = relativePath.split('/')
            .filter { it.isNotBlank() && it != "." && it != ".." }
            .joinToString("/")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = contentResolver
            val collection = MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            val relativeDir = if (cleanRelative.isEmpty()) {
                "${Environment.DIRECTORY_DOCUMENTS}/"
            } else {
                "${Environment.DIRECTORY_DOCUMENTS}/$cleanRelative/"
            }
            // Replace an existing document with the same name in the same folder.
            try {
                val selection = "${MediaStore.MediaColumns.RELATIVE_PATH}=? AND ${MediaStore.MediaColumns.DISPLAY_NAME}=?"
                resolver.delete(collection, selection, arrayOf(relativeDir, fileName))
            } catch (_: Exception) {
                // Best-effort overwrite; MediaStore may create a distinct copy.
            }
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                put(MediaStore.MediaColumns.RELATIVE_PATH, relativeDir)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = resolver.insert(collection, values) ?: throw IOException("MediaStore insert failed")
            resolver.openOutputStream(uri, "wt")?.use { out ->
                out.write(bytes)
                out.flush()
            } ?: throw IOException("openOutputStream failed")
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            result.success(uri.toString())
            return
        }
        @Suppress("DEPRECATION")
        val base = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS)
        val targetDir = if (cleanRelative.isEmpty()) {
            File(base, "QubitAgent")
        } else {
            File(base, cleanRelative)
        }
        targetDir.mkdirs()
        val file = File(targetDir, fileName)
        FileOutputStream(file, false).use { out ->
            out.write(bytes)
            out.flush()
        }
        result.success(Uri.fromFile(file).toString())
    }

    private fun verifyFile(call: MethodCall, result: MethodChannel.Result) {
        val uriString = call.argument<String>("uri")
        if (uriString.isNullOrEmpty()) {
            result.success(mapOf("exists" to false, "size" to 0, "readable" to false))
            return
        }
        val uri = Uri.parse(uriString)
        if (uri.scheme == "file") {
            val file = File(uri.path ?: "")
            val exists = file.exists()
            val size = if (exists) file.length() else 0L
            var readable = false
            if (exists && size > 0) {
                try {
                    file.inputStream().use { input ->
                        readable = input.read() >= 0
                    }
                } catch (_: Exception) {
                    readable = false
                }
            }
            result.success(mapOf("exists" to exists, "size" to size, "readable" to readable))
            return
        }
        var size = 0L
        var readable = false
        var exists = false
        try {
            contentResolver.query(
                uri,
                arrayOf(MediaStore.MediaColumns.SIZE, MediaStore.MediaColumns.DISPLAY_NAME),
                null,
                null,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    exists = true
                    val idx = cursor.getColumnIndex(MediaStore.MediaColumns.SIZE)
                    if (idx >= 0 && !cursor.isNull(idx)) {
                        size = cursor.getLong(idx)
                    }
                }
            }
        } catch (_: Exception) {
            exists = false
        }
        if (!exists) {
            // Some providers do not expose a query cursor; probe by opening.
            try {
                contentResolver.openInputStream(uri)?.use { input ->
                    val first = input.read()
                    readable = first >= 0
                    exists = true
                    if (size <= 0) {
                        size = 1
                        var total = 1L
                        val buffer = ByteArray(8192)
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            total += read
                        }
                        size = total
                    }
                }
            } catch (_: Exception) {
                exists = false
            }
        } else if (size > 0) {
            try {
                contentResolver.openInputStream(uri)?.use { input ->
                    readable = input.read() >= 0
                }
            } catch (_: Exception) {
                readable = false
            }
        }
        result.success(mapOf("exists" to exists, "size" to size, "readable" to readable))
    }

    private fun revealFolder(call: MethodCall, result: MethodChannel.Result) {
        val uriString = call.argument<String>("uri")
        if (uriString.isNullOrEmpty()) {
            result.success(false)
            return
        }
        try {
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(Uri.parse(uriString), "vnd.android.document/directory")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            result.success(true)
        } catch (_: Exception) {
            try {
                val fallback = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(Uri.parse(uriString), "*/*")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(fallback)
                result.success(true)
            } catch (_: Exception) {
                result.success(false)
            }
        }
    }

    private fun ensureFolder(treeUri: Uri, parentDocUri: Uri, name: String): Uri {
        val existing = findChild(parentDocUri, name)
        if (existing != null) return existing
        return DocumentsContract.createDocument(
            contentResolver,
            parentDocUri,
            DocumentsContract.Document.MIME_TYPE_DIR,
            name
        ) ?: throw IOException("createFolder failed")
    }

    private fun findChild(parentDocUri: Uri, displayName: String): Uri? {
        val parentDocId = DocumentsContract.getDocumentId(parentDocUri)
        val treeDocId = parentDocId
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(
            parentDocUri,
            treeDocId
        )
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME
        )
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                val id = cursor.getString(0)
                val name = cursor.getString(1)
                if (name == displayName) {
                    return DocumentsContract.buildDocumentUriUsingTree(parentDocUri, id)
                }
            }
        }
        return null
    }

    private fun openFile(call: MethodCall, result: MethodChannel.Result) {
        val uriString = call.argument<String>("uri")
        val mimeType = call.argument<String>("mimeType") ?: "*/*"
        if (uriString.isNullOrEmpty()) {
            result.success(false)
            return
        }
        try {
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(Uri.parse(uriString), mimeType)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun shareFile(call: MethodCall, result: MethodChannel.Result) {
        val uriString = call.argument<String>("uri")
        val mimeType = call.argument<String>("mimeType") ?: "*/*"
        if (uriString.isNullOrEmpty()) {
            result.success(false)
            return
        }
        try {
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, Uri.parse(uriString))
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, null))
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun deleteFile(call: MethodCall, result: MethodChannel.Result) {
        val uriString = call.argument<String>("uri")
        if (uriString.isNullOrEmpty()) {
            result.success(false)
            return
        }
        try {
            val uri = Uri.parse(uriString)
            val deleted = try {
                DocumentsContract.deleteDocument(contentResolver, uri)
            } catch (_: Exception) {
                contentResolver.delete(uri, null, null) > 0
            }
            result.success(deleted)
        } catch (_: Exception) {
            result.success(false)
        }
    }
}
