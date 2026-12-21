// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.media.MediaRecorder
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder

class PermissionPolicyTest {
    @Test
    fun `granted wins over everything`() {
        for (requested in listOf(false, true)) {
            for (rationale in listOf(false, true)) {
                assertEquals(PermissionStatus.GRANTED, PermissionPolicy.decide(true, requested, rationale))
            }
        }
    }

    @Test
    fun `never requested is denied`() {
        assertEquals(PermissionStatus.DENIED, PermissionPolicy.decide(false, false, false))
        assertEquals(PermissionStatus.DENIED, PermissionPolicy.decide(false, false, true))
    }

    @Test
    fun `requested with rationale is denied`() {
        assertEquals(PermissionStatus.DENIED, PermissionPolicy.decide(false, true, true))
    }

    @Test
    fun `requested without rationale is permanently denied`() {
        assertEquals(PermissionStatus.PERMANENTLY_DENIED, PermissionPolicy.decide(false, true, false))
    }

    @Test
    fun `wire values match the protocol`() {
        assertEquals(
            listOf("granted", "denied", "permanentlyDenied"),
            PermissionStatus.entries.map { it.wire },
        )
    }
}

class AlarmDurationPolicyTest {
    @Test
    fun `the end of the sound is followed by the output latency`() {
        assertEquals(100L, AlarmDurationPolicy.waitAfterToneMs(elapsedMs = 1200L, vibrate = false))
        assertEquals(100L, AlarmDurationPolicy.waitAfterToneMs(elapsedMs = 1200L, vibrate = true))
    }

    @Test
    fun `the timeout leaves a late output time to finish the sound`() {
        // The granule position in the header of the last Ogg page is the length in samples (48 kHz).
        val bytes = File("src/main/res/raw/alarm_too_loud.ogg").readBytes()
        val lastPage = String(bytes, Charsets.ISO_8859_1).lastIndexOf("OggS")
        val samples = ByteBuffer.wrap(bytes, lastPage + 6, 8).order(ByteOrder.LITTLE_ENDIAN).long
        val lengthMs = samples / 48
        assertEquals(true, lengthMs in 1000L..(AlarmDurationPolicy.TONE_TIMEOUT_MS - 500L))
    }

    @Test
    fun `Dart waits clearly longer than the timeout`() {
        val source = File("../../lib/features/monitor/application/monitor_controller.dart").readText()
        val pattern = Regex("alarmOutputTimeout = Duration\\(\\s*milliseconds: (\\d+)")
        val dartMs = checkNotNull(pattern.find(source)).groupValues[1].toLong()
        assertEquals(true, dartMs - AlarmDurationPolicy.TONE_TIMEOUT_MS >= 700L)
    }

    @Test
    fun `a sound that fails early still waits for the vibration`() {
        assertEquals(1140L, AlarmDurationPolicy.waitAfterToneMs(elapsedMs = 0L, vibrate = true))
        assertEquals(840L, AlarmDurationPolicy.waitAfterToneMs(elapsedMs = 300L, vibrate = true))
        assertEquals(100L, AlarmDurationPolicy.waitAfterToneMs(elapsedMs = 0L, vibrate = false))
    }

    @Test
    fun `vibration is three noticeable pulses that start at once`() {
        val pattern = AlarmDurationPolicy.VIBRATION_PATTERN_MS
        assertEquals(0L, pattern.first())
        val pulses = pattern.filterIndexed { index, _ -> index % 2 == 1 }
        assertEquals(3, pulses.size)
        assertEquals(true, pulses.all { it >= 250L })
        assertEquals(pattern.sum(), AlarmDurationPolicy.VIBRATION_MS)
    }
}

class AudioSourcePolicyTest {
    @Test
    fun `unprocessed first when supported`() {
        assertEquals(
            listOf(
                MediaRecorder.AudioSource.UNPROCESSED,
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                MediaRecorder.AudioSource.MIC,
            ),
            AudioSourcePolicy.candidates(unprocessedSupported = true),
        )
    }

    @Test
    fun `voice recognition then mic otherwise`() {
        assertEquals(
            listOf(MediaRecorder.AudioSource.VOICE_RECOGNITION, MediaRecorder.AudioSource.MIC),
            AudioSourcePolicy.candidates(unprocessedSupported = false),
        )
    }
}

class SilencePolicyTest {
    @Test
    fun `our silenced session is detected`() {
        val clients = listOf(RecordingClient(7, silenced = false), RecordingClient(42, silenced = true))
        assertTrue(SilencePolicy.isSilenced(clients, 42))
    }

    @Test
    fun `other silenced sessions or active ours are ignored`() {
        val clients = listOf(RecordingClient(7, silenced = true), RecordingClient(42, silenced = false))
        assertFalse(SilencePolicy.isSilenced(clients, 42))
        assertFalse(SilencePolicy.isSilenced(emptyList(), 42))
    }
}
