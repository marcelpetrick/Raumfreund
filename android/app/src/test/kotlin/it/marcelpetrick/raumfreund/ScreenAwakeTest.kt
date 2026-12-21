// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.app.Activity
import android.view.Window
import android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ScreenAwakeTest {
    @Test
    fun `the window flag follows the setting`() {
        val activity = Robolectric.buildActivity(Activity::class.java).setup().get()
        val screen = ScreenAwake(activity)

        fun flag() = activity.window.attributes.flags and FLAG_KEEP_SCREEN_ON

        screen.setKeepScreenOn(true)
        assertEquals(FLAG_KEEP_SCREEN_ON, flag())
        screen.setKeepScreenOn(false)
        assertEquals(0, flag())
    }

    /** An activity before it is attached: it has no window yet. */
    private class DetachedActivity : Activity() {
        var asked = 0

        override fun getWindow(): Window? = null.also { asked++ }
    }

    @Test
    fun `an activity without a window is ignored`() {
        val detached = DetachedActivity()

        ScreenAwake(detached).setKeepScreenOn(true)
        assertEquals(1, detached.asked)
    }
}
