// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.loader.FlutterLoader
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.util.ReflectionHelpers

/**
 * Drives the real activity with a Flutter engine whose native half is
 * stubbed: instrumenting the package turns its native methods into no-ops.
 */
@RunWith(RobolectricTestRunner::class)
@Config(instrumentedPackages = ["io.flutter.embedding.engine"])
class MainActivityTest {
    /** Skips loading the native Flutter library, which the JVM does not have. */
    private class NoLibraryLoader : FlutterLoader() {
        override fun initialized() = true

        override fun startInitialization(applicationContext: Context) = Unit

        override fun startInitialization(
            applicationContext: Context,
            settings: Settings,
        ) = Unit

        override fun ensureInitializationComplete(
            applicationContext: Context,
            args: Array<out String>?,
        ) = Unit

        override fun findAppBundlePath() = "flutter_assets"

        override fun automaticallyRegisterPlugins() = false
    }

    @Before
    fun stubFlutter() {
        val injector = FlutterInjector.Builder().setFlutterLoader(NoLibraryLoader()).build()
        // Building the loader reads the default injector, which locks it.
        FlutterInjector.reset()
        FlutterInjector.setInstance(injector)
    }

    @After
    fun resetFlutter() = FlutterInjector.reset()

    private val controller = Robolectric.buildActivity(MainActivity::class.java)
    private val activity = controller.get()

    private fun screenFlag() = activity.window.attributes.flags and FLAG_KEEP_SCREEN_ON

    private fun bridge(): PlatformBridge? = ReflectionHelpers.getField(activity, "bridge")

    @Test
    fun `the permission result reaches the waiting request`() {
        controller.setup()
        val answers = mutableListOf<PermissionStatus>()
        checkNotNull(bridge()).permission.request { answers += it }
        val requestCode = shadowOf(activity).lastRequestedPermission.requestCode
        shadowOf(RuntimeEnvironment.getApplication()).grantPermissions(Manifest.permission.RECORD_AUDIO)
        activity.onRequestPermissionsResult(
            requestCode,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            intArrayOf(PackageManager.PERMISSION_GRANTED),
        )

        assertEquals(listOf(PermissionStatus.GRANTED), answers)
    }

    @Test
    fun `leaving the app stops the bridge and destroying it answers the request`() {
        controller.setup()
        val answers = mutableListOf<PermissionStatus>()
        checkNotNull(bridge()).permission.request { answers += it }
        activity.window.addFlags(FLAG_KEEP_SCREEN_ON)

        controller.pause()
        assertEquals(FLAG_KEEP_SCREEN_ON, screenFlag())
        controller.stop()
        assertEquals(0, screenFlag())
        assertEquals(emptyList<PermissionStatus>(), answers)
        controller.destroy()
        assertEquals(listOf(PermissionStatus.DENIED), answers)
        assertNull(bridge())
    }

    @Test
    fun `late events without an engine are ignored`() {
        controller.setup()
        val engine = FlutterEngine(RuntimeEnvironment.getApplication())
        activity.cleanUpFlutterEngine(engine)
        activity.cleanUpFlutterEngine(engine)
        activity.window.addFlags(FLAG_KEEP_SCREEN_ON)

        activity.onRequestPermissionsResult(1, emptyArray(), intArrayOf())
        controller.pause().stop().destroy()
        assertEquals(FLAG_KEEP_SCREEN_ON, screenFlag())
    }
}
