package com.westonuchiha.waveform_painter

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Why the app last closed, for app_shell's crash catcher.
        ExitInfo.register(this, flutterEngine.dartExecutor.binaryMessenger)
    }
}
