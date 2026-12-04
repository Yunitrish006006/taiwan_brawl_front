package com.yunitrish.taiwanbrawl

import android.animation.ValueAnimator
import android.app.Activity
import android.content.Intent
import android.util.TypedValue
import android.graphics.Paint
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.RelativeSizeSpan
import android.view.Gravity
import android.view.MotionEvent
import android.view.WindowManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.ceil
import kotlin.math.hypot
import kotlin.math.roundToInt

internal class SpeedOverlay(private val activity: Activity) {
    private val windows = activity.getSystemService(WindowManager::class.java)
    private val measure = Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = Typeface.DEFAULT_BOLD }
    private var ink = Color.WHITE
    private var fill = Color.rgb(17, 31, 43)
    private var speedPx = 0f
    private var detailPx = 0f
    private fun sp(value: Float) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, value, activity.resources.displayMetrics)
    private var background = false
    private var reading: CharSequence? = null
    private var panel: SpeedOverlayView? = null
    private val refreshClock = SpeedRefreshClock()
    private var animator: ValueAnimator? = null
    private var refreshProgress = 0f
    private var refreshVisible = false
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
                    val requestedSp = (call.argument<Int>("sizeSp") ?: 176).coerceIn(32, 352)
                    val speedValue = call.argument<Int>("speed")
                    val speed = speedValue?.toString() ?: "—"
                    ink = call.argument<Number>("ink")?.toInt() ?: Color.WHITE
                    val rgb = call.argument<Number>("fill")?.toInt() ?: Color.rgb(17, 31, 43)
                    val transparency = (call.argument<Int>("transparency") ?: 0).coerceIn(0, 100)
                    fill = Color.argb(((100 - transparency) * 2.55).roundToInt(),
                        Color.red(rgb), Color.green(rgb), Color.blue(rgb))
                    sizePanel(requestedSp, speed)
                    val sample = call.argument<Number>("sampleTimeMs")?.toLong()
                    updateRefresh(if (speedValue == null) null else sample)
                    val limit = SpeedOverlayText.limit(speedValue, call.argument<Int>("limit"))
                    val distance = SpeedOverlayText.distance(call.argument<Int>("distance"))
                    reading = SpannableStringBuilder(speed).apply {
                        for (detail in listOfNotNull(limit, distance)) {
                            append('\n')
                            val start = length
                            append(detail)
                            setSpan(RelativeSizeSpan(detailPx / speedPx), start, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                        }
                    }
                    refresh()
                }
                else -> return result.notImplemented()
            }
            result.success(null)
        } catch (e: RuntimeException) {
            result.error("overlay", e.javaClass.simpleName, null)
        }
    }

    private fun sizePanel(requestedSp: Int, speed: String) {
        val display = activity.resources.displayMetrics
        val available = (minOf(display.widthPixels, display.heightPixels) - dp(8)).coerceAtLeast(1)
        measure.textSize = sp(requestedSp.toFloat())
        val pairWidth = measure.measureText("88")
        val pairSize = measure.textSize * (available / pairWidth).coerceAtMost(1f)
        measure.textSize = pairSize
        val scaledPairWidth = measure.measureText("88")
        val pairHeight = measure.descent() - measure.ascent()
        val speedWidth = measure.measureText(speed).coerceAtLeast(1f)
        measure.textSize = sp(22f)
        val detailWidth = maxOf(measure.measureText("剩餘 9999 公尺"),
            measure.measureText("前方限速 130・超過 250"))
        val detailHeight = measure.fontSpacing
        val contentWidth = maxOf(scaledPairWidth, detailWidth)
        val contentHeight = pairHeight + 2f * detailHeight
        // A circle encloses the fixed two-digit speed and both optional detail
        // rows. Reduce the whole panel only when it would exceed the screen.
        val desiredDiameter = hypot(contentWidth.toDouble(), contentHeight.toDouble()).toFloat() + dp(24)
        val scale = (available / desiredDiameter).coerceAtMost(1f)
        speedPx = pairSize * scale * (scaledPairWidth / speedWidth).coerceAtMost(1f)
        detailPx = sp(22f) * scale
        val side = ceil(desiredDiameter * scale).toInt().coerceAtLeast(1)
        if (layout.width != side || layout.height != side) {
            layout.width = side
            layout.height = side
            layout.x = layout.x.coerceIn(0, (display.widthPixels - side).coerceAtLeast(0))
            layout.y = layout.y.coerceIn(0, (display.heightPixels - side).coerceAtLeast(0))
            panel?.let { windows.updateViewLayout(it, layout) }
        }
    }

    private fun updateRefresh(timestamp: Long?) {
        if (timestamp == null) {
            animator?.cancel()
            animator = null
            refreshClock.sample(null)
            refreshVisible = false
            refreshProgress = 0f
            panel?.refreshVisible = false
            return
        }
        val intervalMillis = refreshClock.sample(timestamp) ?: return
        animator?.cancel()
        refreshVisible = true
        refreshProgress = 0f
        panel?.refreshVisible = true
        animator = ValueAnimator.ofFloat(0f, 1f).apply {
            this.duration = intervalMillis
            interpolator = android.view.animation.LinearInterpolator()
            addUpdateListener {
                refreshProgress = it.animatedValue as Float
                panel?.refreshProgress = refreshProgress
            }
            start()
        }
    }

    fun setBackground(value: Boolean) {
        background = value
        refresh()
    }

    fun clear() {
        updateRefresh(null)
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
        panel?.let {
            it.setTextSize(TypedValue.COMPLEX_UNIT_PX, speedPx)
            it.setTextColor(ink)
            it.ringColor = ink
            it.refreshVisible = refreshVisible
            it.refreshProgress = refreshProgress
            (it.background as GradientDrawable).setColor(fill)
            it.text = text
            return
        }
        val view = SpeedOverlayView(activity).apply {
            ringColor = ink
            refreshVisible = this@SpeedOverlay.refreshVisible
            refreshProgress = this@SpeedOverlay.refreshProgress
            this.text = text
            setTextSize(TypedValue.COMPLEX_UNIT_PX, speedPx)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            includeFontPadding = false
            setTextColor(ink)
            setPadding(dp(8), dp(8), dp(8), dp(8))
            background = GradientDrawable().apply {
                setColor(fill)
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
