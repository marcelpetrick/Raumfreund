// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.os.Build
import org.junit.rules.ExternalResource
import org.robolectric.util.ReflectionHelpers

/**
 * Lets a test run the code path of another API level on the installed
 * platform and restores the real level afterwards.
 */
class SdkLevelRule : ExternalResource() {
    private val realLevel = Build.VERSION.SDK_INT

    /** Reports [level] as the API level of the device. */
    fun pretend(level: Int) = ReflectionHelpers.setStaticField(Build.VERSION::class.java, "SDK_INT", level)

    override fun after() = pretend(realLevel)
}
