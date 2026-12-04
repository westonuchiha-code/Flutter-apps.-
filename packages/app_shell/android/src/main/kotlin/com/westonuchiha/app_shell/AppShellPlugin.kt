package com.westonuchiha.app_shell

import io.flutter.embedding.engine.plugins.FlutterPlugin

/**
 * app_shell's Android side: answers `app_shell/exit_info` (why the app's
 * process last ended) for the crash catcher, in every app.
 */
class AppShellPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        ExitInfo.register(binding.applicationContext, binding.binaryMessenger)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {}
}
