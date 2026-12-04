package com.yunitrish.taiwanbrawl

/** Text for the upcoming camera's posted limit, never the current road limit. */
internal object SpeedOverlayText {
    fun limit(speed: Int?, limit: Int?): String? {
        if (limit == null || limit !in 10..130) return null
        val delta = speed?.takeIf { it in 0..250 }?.minus(limit)
        val comparison = when {
            delta == null -> null
            delta > 0 -> "超過 $delta"
            delta < 0 -> "低於 ${-delta}"
            else -> "符合速限"
        }
        return if (comparison == null) "前方限速 $limit" else "前方限速 $limit・$comparison"
    }

    fun distance(metres: Int?): String? = metres?.takeIf { it >= 0 }?.let { "剩餘 $it 公尺" }
}
