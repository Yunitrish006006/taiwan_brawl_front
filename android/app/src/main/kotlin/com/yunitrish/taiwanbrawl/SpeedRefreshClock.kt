package com.yunitrish.taiwanbrawl

/** Predicts the next refresh interval from unique location timestamps only. */
internal class SpeedRefreshClock {
    private var previous: Long? = null

    fun sample(timestampMs: Long?): Long? {
        if (timestampMs == null) {
            previous = null
            return null
        }
        val last = previous
        if (timestampMs == last) return null
        previous = timestampMs
        val interval = if (last != null && timestampMs > last) timestampMs - last else 2000L
        return interval.coerceIn(500L, 5000L)
    }
}
