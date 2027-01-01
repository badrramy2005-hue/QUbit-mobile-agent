package com.qubitagent.app

import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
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
                        "openFile" -> openFile(call, result)
                        "shareFile" -> shareFile(call, result)
                        "deleteFile" -> deleteFile(call, result)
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
            val deleted = DocumentsContract.deleteDocument(
                contentResolver,
                Uri.parse(uriString)
            )
            result.success(deleted)
        } catch (_: Exception) {
            result.success(false)
        }
    }
}
