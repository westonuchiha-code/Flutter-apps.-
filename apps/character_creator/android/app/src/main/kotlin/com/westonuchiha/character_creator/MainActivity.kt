package com.westonuchiha.character_creator

import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.abs
import kotlin.math.max

/**
 * Flutter gets a controller's buttons as keys, but not its sticks and
 * triggers: those arrive here as joystick motion and go to Dart
 * (lib/src/pad_core.dart, AndroidPadAxes) for the camera.
 *
 * Only the d-pad moves through the menus. Left alone, Android would turn
 * the left stick into d-pad key presses as well, so joystick motion is
 * kept here: the sticks go to Dart, and a d-pad that reports itself as a
 * "hat" (most external pads) is turned into d-pad keys by [Hat].
 */
class MainActivity : FlutterActivity() {
    private var pad: MethodChannel? = null
    private val hatX = Hat(KeyEvent.KEYCODE_DPAD_LEFT, KeyEvent.KEYCODE_DPAD_RIGHT)
    private val hatY = Hat(KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_DPAD_DOWN)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pad = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "character_creator/pad")
        // Why the app last closed, for app_shell's crash catcher.
        ExitInfo.register(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean {
        if (event.isFromSource(InputDevice.SOURCE_JOYSTICK) &&
            event.actionMasked == MotionEvent.ACTION_MOVE
        ) {
            pad?.invokeMethod(
                "axes",
                listOf(
                    event.getAxisValue(MotionEvent.AXIS_Z).toDouble(),
                    event.getAxisValue(MotionEvent.AXIS_RZ).toDouble(),
                    max(
                        event.getAxisValue(MotionEvent.AXIS_LTRIGGER),
                        event.getAxisValue(MotionEvent.AXIS_BRAKE),
                    ).toDouble(),
                    max(
                        event.getAxisValue(MotionEvent.AXIS_RTRIGGER),
                        event.getAxisValue(MotionEvent.AXIS_GAS),
                    ).toDouble(),
                    event.getAxisValue(MotionEvent.AXIS_X).toDouble(),
                    event.getAxisValue(MotionEvent.AXIS_Y).toDouble(),
                ),
            )
            hatX.update(event.getAxisValue(MotionEvent.AXIS_HAT_X), event)
            hatY.update(event.getAxisValue(MotionEvent.AXIS_HAT_Y), event)
            // (Handled: Android doesn't make d-pad keys of the stick.)
            return true
        }
        return super.dispatchGenericMotionEvent(event)
    }

    override fun onPause() {
        hatX.release()
        hatY.release()
        super.onPause()
    }

    /**
     * One axis of a hat d-pad as two d-pad keys: pressed past half way,
     * released at rest, repeated while held (Dart paces the repeats).
     */
    private inner class Hat(private val minus: Int, private val plus: Int) {
        private var held = 0
        private var downAt = 0L
        private var repeats = 0
        private var deviceId = 0
        private var source = InputDevice.SOURCE_GAMEPAD
        private val handler = Handler(Looper.getMainLooper())
        private val repeat = object : Runnable {
            override fun run() {
                if (held == 0) return
                repeats++
                send(KeyEvent.ACTION_DOWN, held, repeats)
                handler.postDelayed(this, 50)
            }
        }

        fun update(value: Float, event: MotionEvent) {
            val code = when {
                abs(value) < 0.5f -> 0
                value < 0 -> minus
                else -> plus
            }
            if (code == held) return
            deviceId = event.deviceId
            source = event.source
            release()
            if (code == 0) return
            held = code
            downAt = SystemClock.uptimeMillis()
            repeats = 0
            send(KeyEvent.ACTION_DOWN, code, 0)
            handler.postDelayed(repeat, 400)
        }

        fun release() {
            handler.removeCallbacks(repeat)
            if (held == 0) return
            send(KeyEvent.ACTION_UP, held, 0)
            held = 0
        }

        private fun send(action: Int, code: Int, repeat: Int) {
            dispatchKeyEvent(
                KeyEvent(
                    downAt, SystemClock.uptimeMillis(), action, code, repeat,
                    0, deviceId, 0, 0, source,
                ),
            )
        }
    }
}
