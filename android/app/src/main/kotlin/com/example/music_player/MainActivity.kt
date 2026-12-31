package com.example.music_player

import android.content.Intent
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
    private var noctunePlugin: NoctuneAudioPlugin? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        try {
            // Activity diteruskan untuk pemilih folder SAF
            // (startActivityForResult); konteks aplikasi untuk
            // ContentResolver/equalizer.
            val plugin = NoctuneAudioPlugin(applicationContext, this)
            noctunePlugin = plugin
            plugin.register(flutterEngine)
        } catch (e: Throwable) {
            Log.e("Noctune", "Registrasi NoctuneAudioPlugin gagal", e)
        }
    }

    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?
    ) {
        val handled = try {
            noctunePlugin?.onActivityResult(requestCode, resultCode, data)
                ?: false
        } catch (e: Throwable) {
            Log.e("Noctune", "onActivityResult folder scan gagal", e)
            false
        }
        if (!handled) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }
}
