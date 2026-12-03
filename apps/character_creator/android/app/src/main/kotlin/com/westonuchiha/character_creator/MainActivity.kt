package com.westonuchiha.character_creator

import android.view.InputDevice
import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.max

/**
 * Flutter gets a controller's buttons as keys, but not its sticks and
 * triggers: those arrive here as joystick motion and go to Dart
 * (lib/src/pad_core.dart, AndroidPadAxes) for the camera.
 */
class MainActivity : FlutterActivity() {
    private var pad: MethodChannel? = null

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
                ),
            )
        }
        return super.dispatchGenericMotionEvent(event)
    }
}
