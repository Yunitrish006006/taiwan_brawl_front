package com.yunitrish.taiwanbrawl

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.widget.TextView

/** Draws a bounded circular progress indicator; it does not generate GPS updates. */
internal class SpeedOverlayView(context: Context) : TextView(context) {
    var refreshProgress = 0f
        set(value) { field = value.coerceIn(0f, 1f); invalidate() }
    var refreshVisible = false
        set(value) { field = value; invalidate() }
    var ringColor = Color.WHITE
        set(value) { field = value; invalidate() }
    private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
    }

    override fun onDraw(canvas: Canvas) {
        if (refreshVisible) {
            ring.strokeWidth = resources.displayMetrics.density * 3f
            val inset = ring.strokeWidth / 2f + resources.displayMetrics.density * 2f
            val diameter = minOf(width, height).toFloat() - inset * 2f
            if (diameter > 0) {
                val left = (width - diameter) / 2f
                val top = (height - diameter) / 2f
                val bounds = RectF(left, top, left + diameter, top + diameter)
                ring.color = (ringColor and 0x00ffffff) or 0x55000000
                canvas.drawArc(bounds, 0f, 360f, false, ring)
                ring.color = ringColor
                canvas.drawArc(bounds, -90f + refreshProgress * 360f, 60f, false, ring)
            }
        }
        super.onDraw(canvas)
    }
}
