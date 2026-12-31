package com.example.music_player

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import java.io.ByteArrayOutputStream
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.audiofx.BassBoost
import android.media.audiofx.Equalizer
import android.media.audiofx.Virtualizer
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Platform channel Noctune:
 * - Equalizer/BassBoost/Virtualizer bawaan Android (android.media.audiofx)
 *   terpasang ke audio session id just_audio.
 * - Deteksi output: USB DAC, headphone kabel, Bluetooth, speaker
 *   lewat AudioManager.getDevices + AudioDeviceCallback.
 * - Folder scan pilihan (v19): pemilih folder sistem SAF
 *   (ACTION_OPEN_DOCUMENT_TREE + takePersistableUriPermission),
 *   traversal rekursif DocumentsContract, metadata per file via
 *   MediaMetadataRetriever, sampul tertanam diperkecil, dan
 *   pelepasan izin persisten saat folder dihapus.
 *
 * Catatan jujur: Android umumnya tetap melewatkan audio lewat mixer
 * sistem yang bisa me-resample; plugin ini hanya melaporkan perangkat
 * dan kemampuan yang dilaporkan sistem, bukan klaim bit-perfect.
 */
class NoctuneAudioPlugin(
    private val context: Context,
    private val activity: Activity? = null
) {

    private var equalizer: Equalizer? = null
    private var bassBoost: BassBoost? = null
    private var virtualizer: Virtualizer? = null
    private var sessionId: Int = 0
    private var deviceCallback: AudioDeviceCallback? = null
    private var eventSink: EventChannel.EventSink? = null
    private var pendingFolderResult: MethodChannel.Result? = null

    fun register(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "attach" -> {
                        val sid = (call.argument<Number>("sessionId"))?.toInt() ?: 0
                        result.success(attach(sid))
                    }
                    "setEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        equalizer?.enabled = enabled
                        bassBoost?.enabled = enabled
                        virtualizer?.enabled = enabled
                        result.success(true)
                    }
                    "setBandLevel" -> {
                        val index = (call.argument<Number>("index"))?.toInt() ?: 0
                        val db = (call.argument<Number>("db"))?.toDouble() ?: 0.0
                        val eq = equalizer
                        if (eq != null && index in 0 until eq.numberOfBands.toInt()) {
                            val range = eq.bandLevelRange
                            val mb = (db * 100).toInt()
                                .coerceIn(range[0].toInt(), range[1].toInt())
                            eq.setBandLevel(index.toShort(), mb.toShort())
                        }
                        result.success(true)
                    }
                    "setBassBoost" -> {
                        val strength = (call.argument<Number>("strength"))?.toInt() ?: 0
                        bassBoost?.setStrength(strength.coerceIn(0, 1000).toShort())
                        result.success(bassBoost != null)
                    }
                    "setVirtualizer" -> {
                        val strength = (call.argument<Number>("strength"))?.toInt() ?: 0
                        virtualizer?.setStrength(strength.coerceIn(0, 1000).toShort())
                        result.success(virtualizer != null)
                    }
                    "getDevices" -> result.success(deviceList())
                    "openUrl" -> {
                        // Buka pemutar resmi (YouTube Music/YouTube)
                        // lewat intent VIEW; tidak ada ekstraksi stream.
                        // Utamakan aplikasi resminya supaya tidak jatuh
                        // ke browser; browser hanya cadangan terakhir.
                        val url = call.argument<String>("url") ?: ""
                        val uri = Uri.parse(url)
                        val preferredPackage = when (uri.host) {
                            "music.youtube.com" ->
                                "com.google.android.apps.youtube.music"
                            "www.youtube.com", "youtube.com", "youtu.be" ->
                                "com.google.android.youtube"
                            else -> null
                        }
                        var opened = false
                        if (preferredPackage != null) {
                            try {
                                val appIntent =
                                    Intent(Intent.ACTION_VIEW, uri)
                                        .setPackage(preferredPackage)
                                        .addFlags(
                                            Intent.FLAG_ACTIVITY_NEW_TASK
                                        )
                                context.startActivity(appIntent)
                                opened = true
                            } catch (e: ActivityNotFoundException) {
                                opened = false
                            }
                        }
                        if (!opened) {
                            val intent = Intent(Intent.ACTION_VIEW, uri)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            context.startActivity(intent)
                        }
                        result.success(true)
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        val chooser = Intent.createChooser(
                            sendIntent, "Bagikan lagu"
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        context.startActivity(chooser)
                        result.success(true)
                    }
                    "pickScanFolder" -> pickScanFolder(result)
                    "releaseScanFolder" -> {
                        val uriText = call.argument<String>("uri") ?: ""
                        var released = false
                        try {
                            context.contentResolver
                                .releasePersistableUriPermission(
                                    Uri.parse(uriText),
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION
                                )
                            released = true
                        } catch (e: Exception) {
                            released = false
                        }
                        result.success(released)
                    }
                    "scanFolders" -> {
                        val folders = call.argument<List<String>>("folders")
                            ?: emptyList()
                        val extensions =
                            (call.argument<List<String>>("extensions")
                                ?: emptyList())
                                .map { it.lowercase() }.toSet()
                        // Traversal + metadata bisa lama: thread latar,
                        // hasil dikirim balik di main thread.
                        Thread {
                            val payload = try {
                                scanFolders(folders, extensions)
                            } catch (e: Exception) {
                                mapOf<String, Any?>(
                                    "songs" to emptyList<Map<String, Any?>>(),
                                    "errors" to folders.map {
                                        mapOf<String, Any?>(
                                            "folderUri" to it,
                                            "message" to (e.message ?: "scan gagal")
                                        )
                                    }
                                )
                            }
                            Handler(Looper.getMainLooper()).post {
                                result.success(payload)
                            }
                        }.start()
                    }
                    "getFolderArtwork" -> {
                        val uriText = call.argument<String>("uri") ?: ""
                        Thread {
                            val bytes = folderArtwork(uriText)
                            Handler(Looper.getMainLooper()).post {
                                result.success(bytes)
                            }
                        }.start()
                    }
                    "release" -> {
                        releaseEffects()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("AUDIO_FX_ERROR", e.message, null)
            }
        }

        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    val audioManager =
                        context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    val callback = object : AudioDeviceCallback() {
                        override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>?) {
                            sendDevices()
                        }

                        override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>?) {
                            sendDevices()
                        }
                    }
                    deviceCallback = callback
                    audioManager.registerAudioDeviceCallback(
                        callback,
                        Handler(Looper.getMainLooper())
                    )
                    sendDevices()
                }

                override fun onCancel(arguments: Any?) {
                    val audioManager =
                        context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    deviceCallback?.let { audioManager.unregisterAudioDeviceCallback(it) }
                    deviceCallback = null
                    eventSink = null
                }
            }
        )
    }

    private fun sendDevices() {
        Handler(Looper.getMainLooper()).post {
            eventSink?.success(deviceList())
        }
    }

    private fun attach(sid: Int): Map<String, Any?> {
        if (sid == 0) {
            return mapOf(
                "supported" to false,
                "error" to "Audio session belum tersedia. Putar lagu dulu, lalu buka lagi Efek Audio.",
                "bands" to emptyList<Map<String, Any?>>()
            )
        }
        if (sid != sessionId || equalizer == null) {
            releaseEffects()
            sessionId = sid
            try {
                equalizer = Equalizer(0, sid)
            } catch (e: Exception) {
                return mapOf(
                    "supported" to false,
                    "error" to "Equalizer tidak didukung perangkat ini: ${e.message}",
                    "bands" to emptyList<Map<String, Any?>>()
                )
            }
            bassBoost = try {
                BassBoost(0, sid)
            } catch (e: Exception) {
                null
            }
            virtualizer = try {
                Virtualizer(0, sid)
            } catch (e: Exception) {
                null
            }
        }
        val eq = equalizer!!
        val range = eq.bandLevelRange
        val bands = (0 until eq.numberOfBands.toInt()).map { i ->
            mapOf<String, Any?>(
                "index" to i,
                // getCenterFreq mengembalikan milliHz.
                "centerFreqHz" to eq.getCenterFreq(i.toShort()) / 1000,
                "minDb" to range[0] / 100.0,
                "maxDb" to range[1] / 100.0,
                "levelDb" to eq.getBandLevel(i.toShort()) / 100.0
            )
        }
        return mapOf(
            "supported" to true,
            "sessionId" to sid,
            "bands" to bands,
            "bassSupported" to (bassBoost?.strengthSupported == true),
            "virtualizerSupported" to (virtualizer?.strengthSupported == true)
        )
    }

    private fun releaseEffects() {
        try { equalizer?.release() } catch (_: Exception) {}
        try { bassBoost?.release() } catch (_: Exception) {}
        try { virtualizer?.release() } catch (_: Exception) {}
        equalizer = null
        bassBoost = null
        virtualizer = null
        sessionId = 0
    }

    private fun typeLabel(type: Int): Pair<String, String> = when (type) {
        AudioDeviceInfo.TYPE_USB_HEADSET,
        AudioDeviceInfo.TYPE_USB_DEVICE,
        AudioDeviceInfo.TYPE_USB_ACCESSORY -> "usb_dac" to "USB DAC"
        AudioDeviceInfo.TYPE_WIRED_HEADSET,
        AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "wired" to "Headphone kabel"
        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP -> "bluetooth" to "Bluetooth"
        AudioDeviceInfo.TYPE_BLE_HEADSET,
        AudioDeviceInfo.TYPE_BLE_SPEAKER -> "bluetooth" to "Bluetooth LE"
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "speaker" to "Speaker HP"
        AudioDeviceInfo.TYPE_HDMI -> "hdmi" to "HDMI"
        else -> "other" to "Output audio"
    }

    private fun priority(kind: String): Int = when (kind) {
        "usb_dac" -> 0
        "wired" -> 1
        "bluetooth" -> 2
        "hdmi" -> 3
        "speaker" -> 4
        else -> 5
    }

    private fun bitDepths(device: AudioDeviceInfo): List<String> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return emptyList()
        // encodings adalah IntArray; mapNotNull hanya ada untuk
        // Iterable/Array, jadi ubah ke List dulu.
        return device.encodings.toList().mapNotNull { enc ->
            when (enc) {
                AudioFormat.ENCODING_PCM_16BIT -> "16bit"
                AudioFormat.ENCODING_PCM_24BIT_PACKED -> "24bit"
                AudioFormat.ENCODING_PCM_32BIT -> "32bit"
                AudioFormat.ENCODING_PCM_FLOAT -> "32bit float"
                else -> null
            }
        }.distinct()
    }

    private fun deviceList(): List<Map<String, Any?>> {
        val audioManager =
            context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val devices = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            .filter { it.isSink }
        val mapped = devices.map { device ->
            val (kind, label) = typeLabel(device.type)
            val name = device.productName?.toString()?.trim().orEmpty()
            mapOf<String, Any?>(
                "id" to device.id,
                "name" to name.ifEmpty { label },
                "kind" to kind,
                "typeLabel" to label,
                "sampleRates" to device.sampleRates.toList(),
                "bitDepths" to bitDepths(device),
                "channelCounts" to device.channelCounts.toList(),
                "priority" to priority(kind)
            )
        }
        val sorted = mapped.sortedBy { it["priority"] as Int }
        // Output aktif diperkirakan dari prioritas perangkat terhubung
        // (USB > kabel > Bluetooth > speaker). Android tidak memberi tahu
        // rute pasti tanpa AudioTrack, jadi UI melabelinya apa adanya.
        return sorted.mapIndexed { index, map ->
            map + ("isActive" to (index == 0))
        }
    }

    // --- Folder scan pilihan (SAF) -----------------------------------

    private fun pickScanFolder(result: MethodChannel.Result) {
        val act = activity
        if (act == null) {
            result.error(
                "NO_ACTIVITY",
                "Pemilih folder tidak tersedia di perangkat ini.",
                null
            )
            return
        }
        if (pendingFolderResult != null) {
            result.error(
                "PICKER_BUSY",
                "Pemilih folder sedang terbuka.",
                null
            )
            return
        }
        pendingFolderResult = result
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                )
            }
            act.startActivityForResult(intent, REQUEST_PICK_FOLDER)
        } catch (e: Exception) {
            pendingFolderResult = null
            result.error("PICKER_FAILED", e.message, null)
        }
    }

    /** Dipanggil MainActivity.onActivityResult. True bila ditangani. */
    fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?
    ): Boolean {
        if (requestCode != REQUEST_PICK_FOLDER) return false
        val result = pendingFolderResult ?: return true
        pendingFolderResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            // User membatalkan: bukan error.
            result.success(null)
            return true
        }
        try {
            context.contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION
            )
        } catch (e: Exception) {
            result.error(
                "PERSIST_FAILED",
                "Izin folder tidak bisa disimpan: ${e.message}",
                null
            )
            return true
        }
        result.success(
            mapOf<String, Any?>(
                "uri" to uri.toString(),
                "name" to folderDisplayName(uri)
            )
        )
        return true
    }

    private fun folderDisplayName(treeUri: Uri): String {
        try {
            val docUri = DocumentsContract.buildDocumentUriUsingTree(
                treeUri,
                DocumentsContract.getTreeDocumentId(treeUri)
            )
            context.contentResolver.query(
                docUri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val name = cursor.getString(0)?.trim()
                    if (!name.isNullOrEmpty()) return name
                }
            }
        } catch (e: Exception) {
            // Jatuh ke fallback di bawah.
        }
        val segment = Uri.decode(treeUri.lastPathSegment ?: "")
        val tail = segment.substringAfterLast(':').substringAfterLast('/')
        return tail.ifEmpty { "Folder" }
    }

    /**
     * Traversal rekursif semua folder pilihan. Folder yang izinnya
     * hilang (SecurityException, mis. setelah install ulang)
     * dilaporkan di "errors" agar UI bisa meminta folder ditambah
     * lagi; folder lain tetap dipindai.
     */
    private fun scanFolders(
        folderUris: List<String>,
        extensions: Set<String>
    ): Map<String, Any?> {
        val songs = mutableListOf<Map<String, Any?>>()
        val errors = mutableListOf<Map<String, Any?>>()
        for (folderText in folderUris) {
            try {
                val treeUri = Uri.parse(folderText)
                val rootDocId = DocumentsContract.getTreeDocumentId(treeUri)
                scanDirectory(
                    treeUri,
                    folderText,
                    rootDocId,
                    extensions,
                    0,
                    mutableSetOf(),
                    songs
                )
            } catch (e: Exception) {
                errors.add(
                    mapOf<String, Any?>(
                        "folderUri" to folderText,
                        "message" to (e.message ?: e.javaClass.simpleName)
                    )
                )
            }
        }
        return mapOf<String, Any?>("songs" to songs, "errors" to errors)
    }

    private fun scanDirectory(
        treeUri: Uri,
        folderText: String,
        parentDocId: String,
        extensions: Set<String>,
        depth: Int,
        visited: MutableSet<String>,
        out: MutableList<Map<String, Any?>>
    ) {
        if (depth > MAX_SCAN_DEPTH || out.size >= MAX_SCAN_FILES) return
        if (!visited.add(parentDocId)) return
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(
            treeUri,
            parentDocId
        )
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
            DocumentsContract.Document.COLUMN_SIZE,
            DocumentsContract.Document.COLUMN_LAST_MODIFIED
        )
        context.contentResolver.query(
            childrenUri,
            projection,
            null,
            null,
            null
        )?.use { cursor ->
            val idIndex = cursor.getColumnIndexOrThrow(projection[0])
            val nameIndex = cursor.getColumnIndexOrThrow(projection[1])
            val mimeIndex = cursor.getColumnIndexOrThrow(projection[2])
            val sizeIndex = cursor.getColumnIndex(projection[3])
            val modifiedIndex = cursor.getColumnIndex(projection[4])
            while (cursor.moveToNext()) {
                if (out.size >= MAX_SCAN_FILES) return
                val docId = cursor.getString(idIndex) ?: continue
                val name = cursor.getString(nameIndex) ?: continue
                val mime = cursor.getString(mimeIndex) ?: ""
                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                    scanDirectory(
                        treeUri,
                        folderText,
                        docId,
                        extensions,
                        depth + 1,
                        visited,
                        out
                    )
                    continue
                }
                val extension = name.substringAfterLast('.', "")
                    .lowercase()
                if (extension.isEmpty() || extension !in extensions) {
                    continue
                }
                val docUri = DocumentsContract
                    .buildDocumentUriUsingTree(treeUri, docId)
                val size = if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) {
                    cursor.getLong(sizeIndex)
                } else {
                    0L
                }
                val modified = if (
                    modifiedIndex >= 0 && !cursor.isNull(modifiedIndex)
                ) {
                    cursor.getLong(modifiedIndex)
                } else {
                    0L
                }
                out.add(
                    readSongMetadata(
                        docUri,
                        folderText,
                        name,
                        extension,
                        size,
                        modified
                    )
                )
            }
        } ?: throw SecurityException("Folder tidak bisa dibaca")
    }

    /**
     * Metadata nyata satu file via MediaMetadataRetriever.
     * Bit depth/sample rate hanya diisi bila Android (API 31+)
     * benar-benar melaporkannya; tidak pernah dikarang.
     * Kegagalan baca metadata tidak membuang file: judul jatuh
     * ke nama file dan lagu tetap bisa diputar dari URI-nya.
     */
    private fun readSongMetadata(
        docUri: Uri,
        folderText: String,
        name: String,
        extension: String,
        sizeBytes: Long,
        lastModifiedMs: Long
    ): Map<String, Any?> {
        var title: String? = null
        var artist: String? = null
        var album: String? = null
        var durationMs: Long? = null
        var bitrateKbps: Int? = null
        var sampleRateHz: Int? = null
        var bitDepth: Int? = null
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(context, docUri)
            title = retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_TITLE
            )
            artist = retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_ARTIST
            ) ?: retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_ALBUMARTIST
            )
            album = retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_ALBUM
            )
            durationMs = retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_DURATION
            )?.toLongOrNull()
            val bitrate = retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_BITRATE
            )?.toLongOrNull()
            if (bitrate != null && bitrate > 0) {
                bitrateKbps = (bitrate / 1000).toInt()
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                sampleRateHz = retriever.extractMetadata(
                    MediaMetadataRetriever.METADATA_KEY_SAMPLERATE
                )?.toIntOrNull()?.takeIf { it > 0 }
                bitDepth = retriever.extractMetadata(
                    MediaMetadataRetriever.METADATA_KEY_BITS_PER_SAMPLE
                )?.toIntOrNull()?.takeIf { it > 0 }
            }
        } catch (e: Exception) {
            // Metadata gagal: fallback nama file di sisi Dart.
        } finally {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    retriever.close()
                } else {
                    @Suppress("DEPRECATION")
                    retriever.release()
                }
            } catch (e: Exception) {
                // Abaikan.
            }
        }
        return mapOf<String, Any?>(
            "uri" to docUri.toString(),
            "folderUri" to folderText,
            "name" to name,
            "title" to title,
            "artist" to artist,
            "album" to album,
            "extension" to extension,
            "durationMs" to durationMs,
            "sizeBytes" to sizeBytes,
            "lastModifiedMs" to lastModifiedMs,
            "bitrateKbps" to bitrateKbps,
            "sampleRateHz" to sampleRateHz,
            "bitDepth" to bitDepth
        )
    }

    /**
     * Sampul tertanam lagu folder, diperkecil ke maks 512px dan
     * dikompres JPEG agar ringan lewat platform channel.
     * Null bila file tidak punya sampul / gagal dibaca.
     */
    private fun folderArtwork(uriText: String): ByteArray? {
        if (uriText.isEmpty()) return null
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(context, Uri.parse(uriText))
            val picture = retriever.embeddedPicture ?: return null
            val bounds = BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
            BitmapFactory.decodeByteArray(picture, 0, picture.size, bounds)
            var sample = 1
            var width = bounds.outWidth
            var height = bounds.outHeight
            while (width > MAX_ARTWORK_PX * 2 || height > MAX_ARTWORK_PX * 2) {
                sample *= 2
                width /= 2
                height /= 2
            }
            val options = BitmapFactory.Options().apply {
                inSampleSize = sample
            }
            val bitmap = BitmapFactory.decodeByteArray(
                picture,
                0,
                picture.size,
                options
            ) ?: return null
            val scaled = if (
                bitmap.width > MAX_ARTWORK_PX ||
                bitmap.height > MAX_ARTWORK_PX
            ) {
                val scale = MAX_ARTWORK_PX.toFloat() /
                    maxOf(bitmap.width, bitmap.height)
                Bitmap.createScaledBitmap(
                    bitmap,
                    (bitmap.width * scale).toInt().coerceAtLeast(1),
                    (bitmap.height * scale).toInt().coerceAtLeast(1),
                    true
                )
            } else {
                bitmap
            }
            val stream = ByteArrayOutputStream()
            scaled.compress(Bitmap.CompressFormat.JPEG, 85, stream)
            if (scaled !== bitmap) scaled.recycle()
            bitmap.recycle()
            val bytes = stream.toByteArray()
            return if (bytes.isEmpty()) null else bytes
        } catch (e: Exception) {
            return null
        } finally {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    retriever.close()
                } else {
                    @Suppress("DEPRECATION")
                    retriever.release()
                }
            } catch (e: Exception) {
                // Abaikan.
            }
        }
    }

    companion object {
        private const val METHOD_CHANNEL = "com.kunam.noctune/audio_fx"
        private const val EVENT_CHANNEL = "com.kunam.noctune/audio_devices"
        private const val REQUEST_PICK_FOLDER = 0x4E43
        private const val MAX_SCAN_DEPTH = 16
        private const val MAX_SCAN_FILES = 20000
        private const val MAX_ARTWORK_PX = 512
    }
}
