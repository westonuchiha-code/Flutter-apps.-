package com.westonuchiha.character_creator

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * app_shell's crash catcher asks why the app's process last ended
 * (packages/app_shell/lib/src/crash_catcher.dart, androidExitInfo):
 * `app_shell/exit_info`, method `lastExits`, answers Android's
 * ApplicationExitInfo (API 30+) for the last few exits, newest first, with
 * the trace of a native crash (its readable strings: the tombstone is
 * binary) or an ANR (text). Older Android answers an empty list.
 *
 * Copy this file into another app's package and call [ExitInfo.register]
 * from its MainActivity's configureFlutterEngine.
 */
object ExitInfo {
    private const val MAX_EXITS = 3
    private const val MAX_TRACE = 6000

    fun register(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        MethodChannel(messenger, "app_shell/exit_info").setMethodCallHandler { call, result ->
            if (call.method == "lastExits") {
                try {
                    result.success(lastExits(app))
                } catch (e: Exception) {
                    result.success(emptyList<Map<String, Any?>>())
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun lastExits(context: Context): List<Map<String, Any?>> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return emptyList()
        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        return am.getHistoricalProcessExitReasons(context.packageName, 0, MAX_EXITS)
            .map { describe(it) }
    }

    private fun describe(e: ApplicationExitInfo): Map<String, Any?> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return emptyMap()
        val trace = when (e.reason) {
            ApplicationExitInfo.REASON_CRASH_NATIVE -> readTrace(e, binary = true)
            ApplicationExitInfo.REASON_ANR -> readTrace(e, binary = false)
            else -> null
        }
        return mapOf(
            "timestamp" to e.timestamp,
            "reason" to e.reason,
            "reasonName" to reasonName(e.reason),
            "status" to e.status,
            "description" to e.description,
            "importance" to importanceName(e.importance),
            "pss" to "${e.pss / 1024} MB",
            "rss" to "${e.rss / 1024} MB",
            "trace" to trace,
        )
    }

    /**
     * The trace: an ANR's is text; a native crash's is a tombstone in
     * protobuf form, so only its readable runs (library and function
     * names, the signal, the abort message) are kept.
     */
    private fun readTrace(e: ApplicationExitInfo, binary: Boolean): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        val bytes = try {
            e.traceInputStream?.use { it.readBytes() }
        } catch (ex: Exception) {
            null
        } ?: return null
        if (!binary) return String(bytes, Charsets.UTF_8).take(MAX_TRACE)
        val out = StringBuilder()
        val run = StringBuilder()
        fun endRun() {
            if (run.length >= 5) out.append(run).append('\n')
            run.setLength(0)
        }
        for (b in bytes) {
            val c = b.toInt() and 0xFF
            if (c in 32..126) run.append(c.toChar()) else endRun()
            if (out.length >= MAX_TRACE) break
        }
        endRun()
        return out.toString().take(MAX_TRACE)
    }

    private fun reasonName(reason: Int): String = when (reason) {
        ApplicationExitInfo.REASON_EXIT_SELF -> "EXIT_SELF"
        ApplicationExitInfo.REASON_SIGNALED -> "SIGNALED"
        ApplicationExitInfo.REASON_LOW_MEMORY -> "LOW_MEMORY"
        ApplicationExitInfo.REASON_CRASH -> "CRASH"
        ApplicationExitInfo.REASON_CRASH_NATIVE -> "CRASH_NATIVE"
        ApplicationExitInfo.REASON_ANR -> "ANR"
        ApplicationExitInfo.REASON_INITIALIZATION_FAILURE -> "INITIALIZATION_FAILURE"
        ApplicationExitInfo.REASON_PERMISSION_CHANGE -> "PERMISSION_CHANGE"
        ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE -> "EXCESSIVE_RESOURCE_USAGE"
        ApplicationExitInfo.REASON_USER_REQUESTED -> "USER_REQUESTED"
        ApplicationExitInfo.REASON_USER_STOPPED -> "USER_STOPPED"
        ApplicationExitInfo.REASON_DEPENDENCY_DIED -> "DEPENDENCY_DIED"
        ApplicationExitInfo.REASON_OTHER -> "OTHER"
        else -> "UNKNOWN"
    }

    private fun importanceName(importance: Int): String = when (importance) {
        ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND -> "foreground"
        ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND_SERVICE -> "foreground service"
        ActivityManager.RunningAppProcessInfo.IMPORTANCE_VISIBLE -> "visible"
        ActivityManager.RunningAppProcessInfo.IMPORTANCE_PERCEPTIBLE -> "perceptible"
        ActivityManager.RunningAppProcessInfo.IMPORTANCE_SERVICE -> "service"
        ActivityManager.RunningAppProcessInfo.IMPORTANCE_CACHED -> "cached (background)"
        ActivityManager.RunningAppProcessInfo.IMPORTANCE_GONE -> "gone"
        else -> "$importance"
    }
}
