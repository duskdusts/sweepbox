package com.mixproject.sweepbox

import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.BaseColumns
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val mediaExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "co.mixproject.sweepbox/storage"
        ).setMethodCallHandler { call, result ->
            if (call.method == "getStorageInfo") {
                try {
                    val stat = StatFs(Environment.getDataDirectory().path)
                    result.success(
                        mapOf(
                            "freeBytes" to stat.availableBytes,
                            "totalBytes" to stat.totalBytes
                        )
                    )
                } catch (error: Exception) {
                    result.error("storage_error", error.message, null)
                }
            } else {
                result.notImplemented()
            }
        }

        // Direct MediaStore reader used as the primary media source. Querying
        // images and videos in one pass is fast and avoids photo_manager's
        // paginated path queries on devices where they are slow or unreliable.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "co.mixproject.sweepbox/media"
        ).setMethodCallHandler { call, result ->
            if (call.method != "queryMedia") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            mediaExecutor.execute {
                try {
                    val records = queryMedia()
                    Handler(Looper.getMainLooper()).post {
                        result.success(mapOf("assets" to records))
                    }
                } catch (error: Exception) {
                    Handler(Looper.getMainLooper()).post {
                        result.error(
                            "media_query_error",
                            error.message ?: error.javaClass.simpleName,
                            null
                        )
                    }
                }
            }
        }
    }

    private fun queryMedia(): List<Map<String, Any?>> {
        val projection = arrayOf(
            BaseColumns._ID,
            MediaStore.Files.FileColumns.MEDIA_TYPE,
            MediaStore.MediaColumns.DISPLAY_NAME,
            MediaStore.MediaColumns.WIDTH,
            MediaStore.MediaColumns.HEIGHT,
            MediaStore.MediaColumns.DURATION,
            MediaStore.MediaColumns.DATE_ADDED,
            MediaStore.MediaColumns.DATE_MODIFIED,
            MediaStore.MediaColumns.DATE_TAKEN,
            MediaStore.MediaColumns.MIME_TYPE,
            MediaStore.MediaColumns.RELATIVE_PATH,
            MediaStore.MediaColumns.IS_FAVORITE
        )
        val selection =
            "${MediaStore.Files.FileColumns.MEDIA_TYPE} IN (?, ?) " +
                "AND ${MediaStore.MediaColumns.IS_TRASHED} = 0 " +
                "AND ${MediaStore.MediaColumns.IS_PENDING} = 0"
        val selectionArgs = arrayOf(
            MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE.toString(),
            MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO.toString()
        )
        val sortOrder = "${MediaStore.MediaColumns.DATE_ADDED} DESC"
        val uri = MediaStore.Files.getContentUri("external")
        val records = ArrayList<Map<String, Any?>>()
        val cursor = contentResolver.query(
            uri,
            projection,
            selection,
            selectionArgs,
            sortOrder
        ) ?: throw IllegalStateException("MediaStore query returned no cursor")
        cursor.use { c ->
            val idIndex = c.getColumnIndexOrThrow(BaseColumns._ID)
            val typeIndex = c.getColumnIndexOrThrow(
                MediaStore.Files.FileColumns.MEDIA_TYPE
            )
            val titleIndex = c.getColumnIndexOrThrow(
                MediaStore.MediaColumns.DISPLAY_NAME
            )
            val widthIndex = c.getColumnIndexOrThrow(
                MediaStore.MediaColumns.WIDTH
            )
            val heightIndex = c.getColumnIndexOrThrow(
                MediaStore.MediaColumns.HEIGHT
            )
            val durationIndex = c.getColumnIndexOrThrow(
                MediaStore.MediaColumns.DURATION
            )
            val dateAddedIndex = c.getColumnIndexOrThrow(
                MediaStore.MediaColumns.DATE_ADDED
            )
            val dateModifiedIndex = c.getColumnIndexOrThrow(
                MediaStore.MediaColumns.DATE_MODIFIED
            )
            val dateTakenIndex = c.getColumnIndexOrThrow(
                MediaStore.MediaColumns.DATE_TAKEN
            )
            val mimeTypeIndex = c.getColumnIndexOrThrow(
                MediaStore.MediaColumns.MIME_TYPE
            )
            val relativePathIndex = c.getColumnIndexOrThrow(
                MediaStore.MediaColumns.RELATIVE_PATH
            )
            val favoriteIndex = c.getColumnIndexOrThrow(
                MediaStore.MediaColumns.IS_FAVORITE
            )
            while (c.moveToNext()) {
                val mediaType = c.getInt(typeIndex)
                val type = if (
                    mediaType == MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO
                ) 2 else 1
                val dateTaken = c.getLong(dateTakenIndex)
                val dateAdded = c.getLong(dateAddedIndex)
                val createdSeconds =
                    if (dateTaken > 0) dateTaken / 1000 else dateAdded
                records.add(
                    mapOf(
                        "id" to c.getLong(idIndex).toString(),
                        "type" to type,
                        "title" to c.getString(titleIndex),
                        "width" to c.getInt(widthIndex),
                        "height" to c.getInt(heightIndex),
                        "duration" to c.getLong(durationIndex) / 1000,
                        "created" to createdSeconds,
                        "modified" to c.getLong(dateModifiedIndex),
                        "relativePath" to c.getString(relativePathIndex),
                        "mimeType" to c.getString(mimeTypeIndex),
                        "favorite" to (c.getInt(favoriteIndex) == 1)
                    )
                )
            }
        }
        return records
    }

    override fun onDestroy() {
        mediaExecutor.shutdownNow()
        super.onDestroy()
    }
}
