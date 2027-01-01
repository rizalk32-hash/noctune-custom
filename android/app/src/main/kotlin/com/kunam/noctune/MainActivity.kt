package com.kunam.noctune

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import android.webkit.WebView
import androidx.core.app.NotificationCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var noctunePlugin: NoctuneAudioPlugin? = null
    private var keepAliveActive = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 1001)
            }
        }
        try {
            val plugin = NoctuneAudioPlugin(applicationContext, this)
            noctunePlugin = plugin
            plugin.register(flutterEngine)
        } catch (e: Throwable) {
            Log.e("Noctune", "Registrasi NoctuneAudioPlugin gagal", e)
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kunam.noctune/bg_keepalive")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        keepAliveActive = true
                        startKeepAliveService()
                        result.success(true)
                    }
                    "minimize" -> {
                    moveTaskToBack(true)
                    result.success(true)
                }
                "stop" -> {
                        keepAliveActive = false
                        stopService(Intent(this, NoctuneKeepAliveService::class.java))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun startKeepAliveService() {
        val intent = Intent(this, NoctuneKeepAliveService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // startForegroundService(intent) handled by AudioService
        } else {
            // startService(intent) handled by AudioService
        }
    }

    private fun forceResumeWebViews(view: android.view.View?) {
        if (view == null) return
        if (view is WebView) {
            try {
                view.onResume()
                view.resumeTimers()
            } catch (_: Throwable) {}
        } else if (view is android.view.ViewGroup) {
            for (i in 0 until view.childCount) {
                forceResumeWebViews(view.getChildAt(i))
            }
        }
    }

    override fun onPause() {
        super.onPause()
        if (keepAliveActive) {
            val root = window?.decorView
            forceResumeWebViews(root)
            root?.postDelayed({ if (keepAliveActive) forceResumeWebViews(root) }, 120L)
            root?.postDelayed({ if (keepAliveActive) forceResumeWebViews(root) }, 400L)
        }
    }

    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?
    ) {
        val handled = try {
            noctunePlugin?.onActivityResult(requestCode, resultCode, data) ?: false
        } catch (e: Throwable) {
            Log.e("Noctune", "onActivityResult folder scan gagal", e)
            false
        }
        if (!handled) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }
}

class NoctuneKeepAliveService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onCreate() {
        super.onCreate()
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Noctune::BgAudioWakeLock").apply {
            acquire(6 * 60 * 60 * 1000L)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "noctune_bg_audio",
                "Noctune Background Playback",
                NotificationManager.IMPORTANCE_LOW
            )
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
        val notification = NotificationCompat.Builder(this, "noctune_bg_audio")
            .setContentTitle("Noctune")
            .setContentText("Memutar audio di latar belakang")
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setOngoing(true)
            .build()
        startForeground(9921, notification)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int = START_STICKY

    override fun onDestroy() {
        try { wakeLock?.release() } catch (_: Throwable) {}
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
