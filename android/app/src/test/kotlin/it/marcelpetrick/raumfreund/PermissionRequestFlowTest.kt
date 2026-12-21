// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.content.pm.PackageManager
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PermissionRequestFlowTest {
    private class FakeMark(
        var value: Boolean = false,
    ) : RequestedMark {
        override fun get() = value

        override fun set(value: Boolean) {
            this.value = value
        }
    }

    private val mark = FakeMark()
    private var granted = false
    private var rationale = false
    private var launches = 0
    private val answers = mutableListOf<PermissionStatus>()

    private val flow =
        PermissionRequestFlow(
            mark = mark,
            currentStatus = { PermissionPolicy.decide(granted, mark.value, rationale) },
            launch = { launches++ },
        )

    private fun begin() = flow.begin { answers += it }

    @Test
    fun `a granted permission answers at once without a dialog`() {
        granted = true
        assertTrue(begin())
        assertEquals(listOf(PermissionStatus.GRANTED), answers)
        assertEquals(0, launches)
        assertFalse(mark.value)
    }

    @Test
    fun `a request is marked before the dialog and a second one is busy`() {
        assertTrue(begin())
        assertTrue(mark.value)
        assertEquals(1, launches)
        assertFalse(flow.begin { answers += it })
        assertEquals(emptyList<PermissionStatus>(), answers)
    }

    @Test
    fun `an interrupted first request stays retryable`() {
        begin()
        flow.finish(IntArray(0))
        assertEquals(listOf(PermissionStatus.DENIED), answers)
        assertFalse("the interrupted request must not count", mark.value)
        assertEquals(PermissionStatus.DENIED, PermissionPolicy.decide(granted, mark.value, rationale))
    }

    @Test
    fun `an interrupted later request is retryable, not permanent`() {
        mark.value = true
        begin()
        flow.finish(IntArray(0))
        assertEquals(listOf(PermissionStatus.DENIED), answers)
        assertTrue("earlier requests still count", mark.value)
    }

    @Test
    fun `an interrupted request reports a grant made meanwhile`() {
        begin()
        granted = true
        flow.finish(IntArray(0))
        assertEquals(listOf(PermissionStatus.GRANTED), answers)
    }

    @Test
    fun `a destroyed activity interrupts the request once`() {
        begin()
        flow.interrupt()
        flow.interrupt()
        assertEquals(listOf(PermissionStatus.DENIED), answers)
        assertFalse(mark.value)
    }

    @Test
    fun `a real denial without rationale is permanent`() {
        begin()
        flow.finish(intArrayOf(PackageManager.PERMISSION_DENIED))
        assertEquals(listOf(PermissionStatus.PERMANENTLY_DENIED), answers)
        assertTrue(mark.value)
    }

    @Test
    fun `a real denial with rationale is retryable`() {
        begin()
        rationale = true
        flow.finish(intArrayOf(PackageManager.PERMISSION_DENIED))
        assertEquals(listOf(PermissionStatus.DENIED), answers)
    }

    @Test
    fun `a real grant is reported and a result without a request is ignored`() {
        begin()
        granted = true
        flow.finish(intArrayOf(PackageManager.PERMISSION_GRANTED))
        flow.finish(intArrayOf(PackageManager.PERMISSION_GRANTED))
        assertEquals(listOf(PermissionStatus.GRANTED), answers)
        assertTrue(begin())
        assertEquals(listOf(PermissionStatus.GRANTED, PermissionStatus.GRANTED), answers)
    }
}
