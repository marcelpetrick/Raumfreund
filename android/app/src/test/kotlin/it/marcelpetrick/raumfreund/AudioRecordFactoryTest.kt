// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.media.AudioManager
import android.media.MediaRecorder.AudioSource
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.Implementation
import org.robolectric.annotation.Implements
import org.robolectric.shadows.ShadowAudioManager

@RunWith(RobolectricTestRunner::class)
@Config(shadows = [FakeAudioRecord::class, AudioRecordFactoryTest.UnprocessedSource::class])
class AudioRecordFactoryTest {
    @get:Rule
    val microphone = FakeMicrophone()

    /** Audio manager of a device that declares the unprocessed source. */
    @Implements(AudioManager::class)
    class UnprocessedSource : ShadowAudioManager() {
        @Implementation
        fun getProperty(key: String): String? = "true".takeIf { supported && key == AudioManager.PROPERTY_SUPPORT_AUDIO_SOURCE_UNPROCESSED }

        companion object {
            /** Whether the device declares the source. */
            var supported = false
        }
    }

    private val audioManager = RuntimeEnvironment.getApplication().getSystemService(AudioManager::class.java)

    private fun supportUnprocessed() {
        UnprocessedSource.supported = true
    }

    @After
    fun resetSupport() {
        UnprocessedSource.supported = false
    }

    @Test
    fun `the unprocessed source is used when the device supports it`() {
        supportUnprocessed()

        assertNotNull(AudioRecordFactory(audioManager).create())
        assertEquals(listOf("create:${AudioSource.UNPROCESSED}"), microphone.calls)
    }

    @Test
    fun `rejected and uninitialized sources fall back to the next one`() {
        supportUnprocessed()
        microphone.onCreate = { source -> require(source != AudioSource.UNPROCESSED) { "unsupported" } }
        microphone.unusableSources = setOf(AudioSource.VOICE_RECOGNITION)

        assertNotNull(AudioRecordFactory(audioManager).create())
        assertEquals(
            listOf(
                "create:${AudioSource.UNPROCESSED}",
                "create:${AudioSource.VOICE_RECOGNITION}",
                "release",
                "create:${AudioSource.MIC}",
            ),
            microphone.calls,
        )
    }

    @Test
    fun `no record without a usable source`() {
        microphone.unusableSources = setOf(AudioSource.VOICE_RECOGNITION, AudioSource.MIC)

        assertNull(AudioRecordFactory(audioManager).create())
    }

    @Test
    fun `no record when the format is not supported`() {
        microphone.minBufferBytes = -2

        assertNull(AudioRecordFactory(audioManager).create())
        assertEquals(emptyList<String>(), microphone.calls)
    }

    @Test
    fun `the buffer holds two windows or the larger platform minimum`() {
        AudioRecordFactory(audioManager).create()
        microphone.minBufferBytes = 50_000
        AudioRecordFactory(audioManager).create()

        assertEquals(listOf(AudioRecordFactory.WINDOW_SAMPLES * 4, 50_000), microphone.bufferSizes)
    }
}
