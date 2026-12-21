// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.provider.Settings
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf

@RunWith(RobolectricTestRunner::class)
class MicrophonePermissionTest {
    private val application = shadowOf(RuntimeEnvironment.getApplication())
    private val activity = Robolectric.buildActivity(Activity::class.java).setup().get()
    private val permission = MicrophonePermission(activity)
    private val answers = mutableListOf<PermissionStatus>()

    private fun request() = permission.request { answers += it }

    private fun answer(vararg grantResults: Int): Boolean {
        val code = shadowOf(activity).lastRequestedPermission.requestCode
        return permission.onRequestPermissionsResult(code, grantResults)
    }

    @Test
    fun `the dialog asks for the microphone and its grant is reported`() {
        assertEquals(PermissionStatus.DENIED, permission.status())
        assertTrue(request())
        assertFalse(request())
        val asked = shadowOf(activity).lastRequestedPermission
        assertEquals(listOf(Manifest.permission.RECORD_AUDIO), asked.requestedPermissions.toList())

        application.grantPermissions(Manifest.permission.RECORD_AUDIO)
        assertTrue(answer(PackageManager.PERMISSION_GRANTED))
        assertEquals(listOf(PermissionStatus.GRANTED), answers)
    }

    @Test
    fun `a denial without rationale is permanent and survives a restart`() {
        request()
        answer(PackageManager.PERMISSION_DENIED)

        assertEquals(listOf(PermissionStatus.PERMANENTLY_DENIED), answers)
        assertEquals(PermissionStatus.PERMANENTLY_DENIED, MicrophonePermission(activity).status())
    }

    @Test
    fun `results of other requests are not ours`() {
        request()

        assertFalse(permission.onRequestPermissionsResult(1, intArrayOf(PackageManager.PERMISSION_GRANTED)))
        assertEquals(emptyList<PermissionStatus>(), answers)
    }

    @Test
    fun `an interrupted request stays retryable`() {
        request()
        assertTrue(answer())
        request()
        permission.completePending()
        permission.completePending()

        assertEquals(listOf(PermissionStatus.DENIED, PermissionStatus.DENIED), answers)
        assertEquals(PermissionStatus.DENIED, permission.status())
    }

    @Test
    fun `the app settings of this package are opened`() {
        assertTrue(permission.openAppSettings())

        val intent = application.nextStartedActivity
        assertEquals(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, intent.action)
        assertEquals("package:${activity.packageName}", intent.dataString)
    }

    @Test
    fun `a device without a settings page is reported`() {
        application.checkActivities(true)

        assertFalse(permission.openAppSettings())
        assertNull(application.nextStartedActivity)
    }
}
