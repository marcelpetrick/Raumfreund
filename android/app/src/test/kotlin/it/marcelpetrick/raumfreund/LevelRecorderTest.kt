// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit

@RunWith(RobolectricTestRunner::class)
@Config(shadows = [FakeAudioRecord::class])
class LevelRecorderTest {
    @get:Rule
    val microphone = FakeMicrophone()

    private class Listener : LevelRecorder.Listener {
        val events = LinkedBlockingQueue<String>()

        override fun onLevel(dbfs: Double) {
            events += "level:$dbfs"
        }

        override fun onAborted() {
            events += "aborted"
        }

        fun next(): String? = events.poll(FakeMicrophone.TIMEOUT_S, TimeUnit.SECONDS)
    }

    private val listener = Listener()

    private fun recorder() =
        LevelRecorder(
            AudioRecord(
                MediaRecorder.AudioSource.MIC,
                AudioRecordFactory.SAMPLE_RATE_HZ,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                AudioRecordFactory.WINDOW_SAMPLES * 2,
            ),
            listener,
        )

    /** Starts a recorder and stops it while its reader is inside a read that then does [lastRead]. */
    private fun stopDuringRead(lastRead: (size: Int) -> Int) {
        val reading = LinkedBlockingQueue<Unit>()
        microphone.onRead = { _, _, size ->
            reading += Unit
            microphone.awaitStop()
            lastRead(size)
        }
        val recorder = recorder()
        assertNull(recorder.start())
        assertNotNull("the reader never read", reading.poll(FakeMicrophone.TIMEOUT_S, TimeUnit.SECONDS))
        recorder.stop()
        assertEquals(emptyList<String>(), listener.events.toList())
        assertEquals("release", microphone.calls.last())
    }

    @Test
    fun `a window filled in several reads gives one level`() {
        val parts = LinkedBlockingQueue(listOf(1_000, 0, AudioRecordFactory.WINDOW_SAMPLES - 1_000))
        microphone.onRead = { buffer, offset, size ->
            val count = parts.poll() ?: 0
            assertTrue(count <= size)
            buffer.fill(Short.MIN_VALUE, offset, offset + count)
            count
        }
        val recorder = recorder()

        assertNull(recorder.start())
        assertEquals("level:0.0", listener.next())
        recorder.stop()
        recorder.stop()
        assertEquals(listOf("stop", "release"), microphone.calls.takeLast(2))
        assertEquals(1, microphone.calls.count { it == "release" })
    }

    @Test
    fun `a read error aborts`() {
        microphone.onRead = { _, _, _ -> AudioRecord.ERROR_DEAD_OBJECT }
        val recorder = recorder()

        assertNull(recorder.start())
        assertEquals("aborted", listener.next())
        recorder.stop()
        assertEquals(emptyList<String>(), listener.events.toList())
    }

    @Test
    fun `an exception while reading aborts`() {
        microphone.onRead = { _, _, _ -> error("released") }

        assertNull(recorder().start())
        assertEquals("aborted", listener.next())
    }

    @Test
    fun `an interrupted reader aborts`() {
        microphone.onRead = { _, _, _ ->
            Thread.currentThread().interrupt()
            0
        }

        assertNull(recorder().start())
        assertEquals("aborted", listener.next())
    }

    @Test
    fun `nothing is reported once the recorder is being stopped`() {
        stopDuringRead { size -> size }
    }

    @Test
    fun `a read error during the stop is silent`() {
        stopDuringRead { AudioRecord.ERROR_INVALID_OPERATION }
    }

    @Test
    fun `an exception during the stop is silent`() {
        stopDuringRead { error("released") }
    }

    @Test
    fun `an interruption during the stop is silent`() {
        stopDuringRead {
            Thread.currentThread().interrupt()
            0
        }
    }

    @Test
    fun `a microphone in use is busy and gets released`() {
        microphone.records = false

        assertEquals(LevelFailure.MICROPHONE_BUSY, recorder().start())
        assertEquals("release", microphone.calls.last())
    }

    @Test
    fun `a broken record is busy and gets released`() {
        microphone.broken = true

        assertEquals(LevelFailure.MICROPHONE_BUSY, recorder().start())
        assertEquals("release", microphone.calls.last())
    }
}
