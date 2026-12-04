package com.yunitrish.taiwanbrawl

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SpeedOverlayTextTest {
    @Test fun showsDifferenceFromUpcomingLimit() {
        assertEquals("前方限速 60・低於 5", SpeedOverlayText.limit(55, 60))
        assertEquals("前方限速 60・超過 5", SpeedOverlayText.limit(65, 60))
        assertEquals("前方限速 60・符合速限", SpeedOverlayText.limit(60, 60))
    }

    @Test fun missingAndInvalidReadingsDoNotInventValues() {
        assertEquals("前方限速 60", SpeedOverlayText.limit(null, 60))
        assertNull(SpeedOverlayText.limit(70, null))
        assertNull(SpeedOverlayText.limit(70, 0))
        assertNull(SpeedOverlayText.distance(-1))
        assertEquals("剩餘 500 公尺", SpeedOverlayText.distance(500))
    }
}
