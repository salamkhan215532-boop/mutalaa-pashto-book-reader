package org.pashto.reader

import android.content.ContentValues
import android.content.Intent
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

class MainActivity : FlutterActivity() {
    private val channelName = "org.pashto.reader/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "loadState" -> {
                        val state = getSharedPreferences("reader_state", MODE_PRIVATE)
                            .getString("state", "{}")
                        result.success(state)
                    }

                    "saveState" -> {
                        val state = call.arguments as? String
                        if (state == null) {
                            result.error("invalid_state", "Reader state must be JSON text.", null)
                        } else {
                            getSharedPreferences("reader_state", MODE_PRIVATE)
                                .edit()
                                .putString("state", state)
                                .apply()
                            result.success(null)
                        }
                    }

                    "saveImage", "shareImage" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName")
                        if (bytes == null || bytes.isEmpty() || fileName == null) {
                            result.error("invalid_image", "Image bytes and a file name are required.", null)
                        } else {
                            try {
                                val uri = saveImageToGallery(bytes, fileName)
                                if (call.method == "shareImage") {
                                    val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                        type = "image/png"
                                        putExtra(Intent.EXTRA_STREAM, uri)
                                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    }
                                    startActivity(Intent.createChooser(shareIntent, "انځور شریکول"))
                                }
                                result.success(uri.toString())
                            } catch (error: Exception) {
                                result.error("image_operation_failed", error.message, null)
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("NewApi")
    private fun saveImageToGallery(bytes: ByteArray, fileName: String): android.net.Uri {
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(
                MediaStore.Images.Media.RELATIVE_PATH,
                "${Environment.DIRECTORY_PICTURES}/مطالعه",
            )
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            ?: throw IOException("Could not create a gallery image.")
        try {
            val output = contentResolver.openOutputStream(uri)
                ?: throw IOException("Could not open the gallery image.")
            output.use { it.write(bytes) }
            val published = ContentValues().apply {
                put(MediaStore.Images.Media.IS_PENDING, 0)
            }
            contentResolver.update(uri, published, null, null)
        } catch (error: Exception) {
            contentResolver.delete(uri, null, null)
            throw error
        }
        return uri
    }
}
