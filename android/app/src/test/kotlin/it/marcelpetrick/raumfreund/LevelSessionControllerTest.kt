// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.Manifest
import android.media.AudioManager
import android.media.AudioRecordingConfiguration
import android.media.MediaRecorder.AudioSource
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.util.ReflectionHelpers
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

@RunWith(RobolectricTestRunner::class)
@Config(shadows = [FakeAudioRecord::class])
class LevelSessionControllerTest {
    @get:Rule
    val microphone = FakeMicrophone()

    @get:Rule
    val sdk = SdkLevelRule()

    private val application = RuntimeEnvironment.getApplication()
    private val audioManager = shadowOf(application.getSystemService(AudioManager::class.java))
    private val mainLooper = Looper.getMainLooper()
    private val sent = mutableListOf<Any?>()
    private val events = LevelEventSink()
    private val controller = LevelSessionController(application, events, Handler(mainLooper))

    @Before
    fun listenWithPermission() {
        shadowOf(application).grantPermissions(Manifest.permission.RECORD_AUDIO)
        events.onListen(
            null,
            object : EventChannel.EventSink {
                override fun success(event: Any?) {
                    sent += event
                }

                override fun error(
                    errorCode: String,
                    errorMessage: String?,
                    errorDetails: Any?,
                ) = throw AssertionError("unexpected error $errorCode")

                override fun endOfStream() = throw AssertionError("unexpected end")
            },
        )
    }

    private fun failure(
        sessionId: Long,
        failure: LevelFailure,
    ) = mapOf("sessionId" to sessionId, "error" to failure.code)

    private fun recording(silenced: Boolean): AudioRecordingConfiguration =
        audioManager
            .createActiveRecordingConfiguration(FakeAudioRecord.SESSION_ID, AudioSource.MIC, application.packageName)
            .also { ReflectionHelpers.setField(it, "mClientSilenced", silenced) }

    /** Lets the reader deliver one result, then waits until it is queued on the main thread. */
    private fun startWithOneRead(
        sessionId: Long,
        result: (size: Int) -> Int,
    ) {
        val second = CountDownLatch(1)
        var first = true
        microphone.onRead = { _, _, size ->
            if (first) {
                first = false
                result(size)
            } else {
                second.countDown()
                0
            }
        }
        assertNull(controller.start(sessionId))
        if (result(1) > 0) {
            assertTrue("the reader stopped reading", second.await(FakeMicrophone.TIMEOUT_S, TimeUnit.SECONDS))
        } else {
            joinReader()
        }
    }

    private fun joinReader() =
        Thread
            .getAllStackTraces()
            .keys
            .filter { it.name == "raumfreund-levels" }
            .forEach { it.join(TimeUnit.SECONDS.toMillis(FakeMicrophone.TIMEOUT_S)) }

    @Test
    fun `levels arrive on the main thread with their session`() {
        startWithOneRead(5L) { size -> size }
        assertEquals(emptyList<Any?>(), sent)
        shadowOf(mainLooper).idle()

        assertEquals(listOf(mapOf("sessionId" to 5L, "dbfs" to RmsCalculator.FLOOR_DBFS)), sent)
        controller.stop()
    }

    @Test
    fun `late results of a stopped session are dropped`() {
        startWithOneRead(5L) { size -> size }
        controller.stop()
        startWithOneRead(6L) { -1 }
        controller.stop()
        shadowOf(mainLooper).idle()

        assertEquals(emptyList<Any?>(), sent)
    }

    @Test
    fun `an aborted recording ends the session with its failure`() {
        startWithOneRead(5L) { -1 }
        shadowOf(mainLooper).idle()

        assertEquals(listOf(failure(5L, LevelFailure.RECORDING_ABORTED)), sent)
        assertEquals("release", microphone.calls.last())
    }

    @Test
    fun `the running session is kept and a new one replaces it`() {
        assertNull(controller.start(1L))
        assertNull(controller.start(1L))
        assertEquals(1, microphone.calls.count { it == "start" })

        assertNull(controller.start(2L))
        assertEquals(listOf("start", "stop", "release"), microphone.calls.filterNot { it.startsWith("create") }.take(3))
        controller.stop()
        controller.stop()
        assertEquals(2, microphone.calls.count { it == "release" })
    }

    @Test
    fun `no microphone access without the permission`() {
        shadowOf(application).denyPermissions(Manifest.permission.RECORD_AUDIO)

        assertEquals(LevelFailure.PERMISSION_MISSING, controller.start(1L))
        assertEquals(emptyList<String>(), microphone.calls)
    }

    @Test
    fun `a permission revoked while starting is reported as missing`() {
        microphone.onCreate = {
            shadowOf(application).denyPermissions(Manifest.permission.RECORD_AUDIO)
            throw SecurityException("revoked")
        }

        assertEquals(LevelFailure.PERMISSION_MISSING, controller.start(1L))
    }

    @Test
    fun `no usable audio source is unavailable`() {
        microphone.unusableSources = setOf(AudioSource.VOICE_RECOGNITION, AudioSource.MIC)

        assertEquals(LevelFailure.UNAVAILABLE, controller.start(1L))
    }

    @Test
    fun `a recorder that does not start is busy and can be retried`() {
        microphone.records = false
        assertEquals(LevelFailure.MICROPHONE_BUSY, controller.start(1L))

        microphone.records = true
        assertNull(controller.start(1L))
        controller.stop()
    }

    @Test
    fun `a recording silenced at once is busy`() {
        audioManager.setActiveRecordingConfigurations(listOf(recording(silenced = true)), false)

        assertEquals(LevelFailure.MICROPHONE_BUSY, controller.start(1L))
        assertEquals("release", microphone.calls.last())
    }

    @Test
    fun `a recording silenced later ends the session`() {
        assertNull(controller.start(3L))
        audioManager.setActiveRecordingConfigurations(listOf(recording(silenced = false)), true)
        shadowOf(mainLooper).idle()
        assertEquals(emptyList<Any?>(), sent)

        audioManager.setActiveRecordingConfigurations(listOf(recording(silenced = true)), true)
        shadowOf(mainLooper).idle()
        assertEquals(listOf(failure(3L, LevelFailure.MICROPHONE_BUSY)), sent)
    }

    @Test
    fun `silencing is not watched before Android 10`() {
        sdk.pretend(Build.VERSION_CODES.P)
        audioManager.setActiveRecordingConfigurations(listOf(recording(silenced = true)), false)

        assertNull(controller.start(1L))
        controller.stop()
    }
}
