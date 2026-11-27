package com.yunitrish.taiwanbrawl

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.WindowManager
import android.widget.TextView
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.roundToInt

internal class SpeedOverlay(private val activity: Activity) {
    private val windows = activity.getSystemService(WindowManager::class.java)
    private var background = false
    private var reading: String? = null
    private var panel: TextView? = null
    private fun dp(value: Int) = (activity.resources.displayMetrics.density * value).roundToInt()

    @Suppress("DEPRECATION")
    private val layout = WindowManager.LayoutParams(
        WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT,
        if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else WindowManager.LayoutParams.TYPE_PHONE,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE, PixelFormat.TRANSLUCENT
    ).apply {
        gravity = Gravity.TOP or Gravity.LEFT
        x = dp(12)
        y = dp(88)
        title = "Taiwan Brawl 測速浮窗"
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "allowed" -> return result.success(Settings.canDrawOverlays(activity))
                "settings" -> activity.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:" + activity.packageName)))
                "clear" -> clear()
                "update" -> {
                    val speed = call.argument<Int>("speed")
                    val distance = call.argument<Int>("distance")
                    val limit = call.argument<Int>("limit")
                    val candidate = if (distance == null) "附近候選點  —" else "候選點  ${distance} m"
                    reading = "${speed ?: "—"} km/h\n$candidate" +
                        (if (limit == null) "" else "\n公告速限  $limit km/h")
                    refresh()
                }
                else -> return result.notImplemented()
            }
            result.success(null)
        } catch (e: RuntimeException) {
            result.error("overlay", e.javaClass.simpleName, null)
        }
    }

    fun setBackground(value: Boolean) {
        background = value
        refresh()
    }

    fun clear() {
        reading = null
        refresh()
    }

    private fun refresh() {
        val text = reading
        if (!background || text == null || !Settings.canDrawOverlays(activity)) {
            panel?.let { if (it.isAttachedToWindow) windows.removeViewImmediate(it) }
            panel = null
            return
        }
        panel?.let { it.text = text; return }
        val view = TextView(activity).apply {
            this.text = text
            textSize = 18f
            setTextColor(Color.WHITE)
            setPadding(dp(14), dp(8), dp(14), dp(8))
            background = GradientDrawable().apply {
                setColor(Color.rgb(17, 31, 43))
                cornerRadius = dp(14).toFloat()
            }
        }
        var offsetX = 0f
        var offsetY = 0f
        view.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    offsetX = event.rawX - layout.x
                    offsetY = event.rawY - layout.y
                }
                MotionEvent.ACTION_MOVE -> {
                    val display = activity.resources.displayMetrics
                    layout.x = (event.rawX - offsetX).roundToInt().coerceIn(0, (display.widthPixels - view.width).coerceAtLeast(0))
                    layout.y = (event.rawY - offsetY).roundToInt().coerceIn(0, (display.heightPixels - view.height).coerceAtLeast(0))
                    windows.updateViewLayout(view, layout)
                }
            }
            true
        }
        try {
            windows.addView(view, layout)
            panel = view
        } catch (_: WindowManager.BadTokenException) {
            // Android can revoke overlay access between the permission check and addView.
        } catch (_: SecurityException) {
            // Permission was revoked while the activity moved into the background.
        }
    }
}
