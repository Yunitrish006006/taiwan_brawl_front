package com.yunitrish.taiwanbrawl

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SpeedRefreshClockTest {
    @Test fun usesRealNewSamplesAndBoundsPredictedInterval() {
        val clock = SpeedRefreshClock()
        assertEquals(2000L, clock.sample(10000L))
        assertNull(clock.sample(10000L))
        assertEquals(1500L, clock.sample(11500L))
        assertEquals(500L, clock.sample(11600L))
        assertEquals(5000L, clock.sample(20000L))
        assertNull(clock.sample(null))
        assertEquals(2000L, clock.sample(22000L))
    }
}
