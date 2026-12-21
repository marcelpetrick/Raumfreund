// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.content.pm.PackageInfo
import android.os.Build
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf

@RunWith(RobolectricTestRunner::class)
class PackageAppInfoTest {
    @get:Rule
    val sdk = SdkLevelRule()

    private val application = RuntimeEnvironment.getApplication()

    private fun install(name: String?) {
        val info =
            PackageInfo().apply {
                packageName = application.packageName
                versionName = name
                longVersionCode = 123L
            }
        shadowOf(application.packageManager).installPackage(info)
    }

    @Test
    fun `name and code are read on every supported API level`() {
        install("1.2.3")
        val levels = listOf(Build.VERSION.SDK_INT, Build.VERSION_CODES.S_V2, Build.VERSION_CODES.O)

        for (level in levels) {
            sdk.pretend(level)
            assertEquals(
                "API $level",
                mapOf("versionName" to "1.2.3", "versionCode" to 123L),
                PackageAppInfo(application).read(),
            )
        }
    }

    @Test
    fun `a package without a version name has an empty one`() {
        install(null)

        assertEquals("", PackageAppInfo(application).read()["versionName"])
    }
}
