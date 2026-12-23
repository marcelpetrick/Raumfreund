// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.content.ContextWrapper
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationAttributes
import android.os.VibratorManager
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.Implementation
import org.robolectric.annotation.Implements
import org.robolectric.shadows.ShadowMediaPlayer
import org.robolectric.shadows.ShadowSystemClock
import java.io.IOException
import java.time.Duration

@RunWith(RobolectricTestRunner::class)
class AlarmPlayerTest {
    @get:Rule
    val sdk = SdkLevelRule()

    /** A player that has lost its prepared state. */
    @Implements(MediaPlayer::class)
    class UnstartablePlayer : ShadowMediaPlayer() {
        @Implementation
        override fun start(): Unit = error("not prepared")
    }

    private val application = RuntimeEnvironment.getApplication()
    private val vibrator = shadowOf(application.getSystemService(VibratorManager::class.java).defaultVibrator)
    private val looper = shadowOf(Looper.getMainLooper())
    private val players = mutableListOf<ShadowMediaPlayer>()
    private val answers = mutableListOf<AlarmOutcome>()
    private val player = AlarmPlayer(application, Handler(Looper.getMainLooper()))
    private var soundMs = SOUND_MS

    @Before
    fun prepareOutputs() {
        vibrator.setHasVibrator(true)
        ShadowMediaPlayer.setMediaInfoProvider { ShadowMediaPlayer.MediaInfo(soundMs, 0) }
        ShadowMediaPlayer.setCreateListener { _, shadow -> players += shadow }
    }

    private fun play(
        sound: Boolean,
        vibrate: Boolean,
    ) = player.play(AlarmRequest(sound, vibrate)) { answers += it }

    private fun idleFor(ms: Long) = looper.idleFor(Duration.ofMillis(ms))

    private fun released() = players.all { it.state == ShadowMediaPlayer.State.END }

    @Test
    fun `the answer follows the real end of the sound`() {
        play(sound = true, vibrate = false)
        idleFor(SOUND_MS + 50L)
        assertEquals(emptyList<AlarmOutcome>(), answers)
        assertFalse(released())

        idleFor(60L)
        assertEquals(listOf(AlarmOutcome.PLAYED), answers)
        assertTrue(released())
        assertFalse(vibrator.isVibrating)

        idleFor(5_000L)
        assertEquals(listOf(AlarmOutcome.PLAYED), answers)
    }

    @Test
    fun `a player that never ends is cut off before Dart stops waiting`() {
        soundMs = 60_000
        play(sound = true, vibrate = true)
        idleFor(AlarmDurationPolicy.TONE_TIMEOUT_MS - 1L)
        assertEquals(emptyList<AlarmOutcome>(), answers)

        // Silent from the cut-off on; the echo gets the usual margin.
        idleFor(1L)
        assertEquals(0f, players.single().leftVolume)
        assertEquals(0f, players.single().rightVolume)
        idleFor(AlarmDurationPolicy.OUTPUT_LATENCY_MARGIN_MS - 1L)
        assertEquals(emptyList<AlarmOutcome>(), answers)
        idleFor(1L)
        assertEquals(listOf(AlarmOutcome.PLAYED), answers)
        assertTrue(released())
    }

    @Test
    fun `a playback error is reported after the vibration`() {
        play(sound = true, vibrate = true)
        idleFor(300L)
        players.single().invokeErrorListener(MediaPlayer.MEDIA_ERROR_SERVER_DIED, 0)
        idleFor(AlarmDurationPolicy.VIBRATION_MS - 301L)
        assertEquals(emptyList<AlarmOutcome>(), answers)

        idleFor(1L)
        assertEquals(listOf(AlarmOutcome.FAILED), answers)
        assertTrue(released())
        idleFor(5_000L)
        assertEquals(listOf(AlarmOutcome.FAILED), answers)
    }

    @Test
    @Config(shadows = [UnstartablePlayer::class])
    fun `a player that refuses to start fails and is released`() {
        play(sound = true, vibrate = false)
        idleFor(AlarmDurationPolicy.TONE_TIMEOUT_MS)

        assertEquals(1, players.size)
        assertEquals(listOf(AlarmOutcome.FAILED), answers)
        assertTrue(released())
    }

    @Test
    fun `a slow preparation delays neither the vibration nor the cut-off`() {
        val vibratingWhilePreparing = mutableListOf<Boolean>()
        ShadowMediaPlayer.setMediaInfoProvider {
            vibratingWhilePreparing += vibrator.isVibrating
            ShadowSystemClock.advanceBy(Duration.ofMillis(PREPARE_MS))
            ShadowMediaPlayer.MediaInfo(60_000, 0)
        }
        play(sound = true, vibrate = true)
        players.single().invokeErrorListener(MediaPlayer.MEDIA_ERROR_IO, 0)
        idleFor(AlarmDurationPolicy.VIBRATION_MS - PREPARE_MS - 1L)
        assertEquals(emptyList<AlarmOutcome>(), answers)
        idleFor(1L)
        assertEquals(listOf(AlarmOutcome.FAILED), answers)

        play(sound = true, vibrate = true)
        idleFor(AlarmDurationPolicy.TONE_TIMEOUT_MS - PREPARE_MS + AlarmDurationPolicy.OUTPUT_LATENCY_MARGIN_MS)
        assertEquals(listOf(AlarmOutcome.FAILED, AlarmOutcome.PLAYED), answers)
        assertTrue(vibratingWhilePreparing.isNotEmpty() && vibratingWhilePreparing.all { it })
    }

    @Test
    fun `a sound that ends late keeps its margin beyond the timeout`() {
        soundMs = AlarmDurationPolicy.TONE_TIMEOUT_MS.toInt() - 20
        play(sound = true, vibrate = false)
        idleFor(AlarmDurationPolicy.TONE_TIMEOUT_MS + 50L)
        assertEquals(emptyList<AlarmOutcome>(), answers)

        idleFor(50L)
        assertEquals(listOf(AlarmOutcome.PLAYED), answers)
    }

    @Test
    fun `two alarms in a row answer once each`() {
        repeat(2) {
            play(sound = true, vibrate = true)
            idleFor(5_000L)
        }
        assertEquals(listOf(AlarmOutcome.PLAYED, AlarmOutcome.PLAYED), answers)
        assertEquals(2, players.size)
        assertTrue(released())
    }

    @Test
    fun `vibration alone plays the pulses as an alarm`() {
        play(sound = false, vibrate = true)
        assertTrue(vibrator.isVibrating)
        assertEquals(AlarmDurationPolicy.VIBRATION_PATTERN_MS.toList(), vibrator.pattern.toList())
        val attributes = vibrator.vibrationAttributesFromLastVibration as VibrationAttributes
        assertEquals(VibrationAttributes.USAGE_ALARM, attributes.usage)

        idleFor(AlarmDurationPolicy.VIBRATION_MS - 1L)
        assertEquals(emptyList<AlarmOutcome>(), answers)
        idleFor(1L)
        assertEquals(listOf(AlarmOutcome.PLAYED), answers)
        assertEquals(0, players.size)
    }

    // The simulated Android 16 turns the older call's audio usage into the same
    // vibration usage, so this checks the usage and not which overload ran.
    @Test
    fun `Android 8 to 12 vibrate with the alarm usage`() {
        for (level in listOf(Build.VERSION_CODES.S_V2, Build.VERSION_CODES.R)) {
            sdk.pretend(level)
            play(sound = false, vibrate = true)
            val attributes = vibrator.vibrationAttributesFromLastVibration as VibrationAttributes
            assertEquals(VibrationAttributes.USAGE_ALARM, attributes.usage)
            idleFor(AlarmDurationPolicy.VIBRATION_MS)
        }
        assertEquals(listOf(AlarmOutcome.PLAYED, AlarmOutcome.PLAYED), answers)
    }

    @Test
    fun `Android 7 vibrates with the plain pattern`() {
        sdk.pretend(Build.VERSION_CODES.N)
        play(sound = false, vibrate = true)

        assertEquals(AlarmDurationPolicy.VIBRATION_PATTERN_MS.toList(), vibrator.pattern.toList())
        assertEquals(-1, vibrator.repeat)
    }

    @Test
    fun `nothing to play is answered at once`() {
        vibrator.setHasVibrator(false)
        play(sound = false, vibrate = true)
        play(sound = false, vibrate = false)

        assertEquals(listOf(AlarmOutcome.NO_OUTPUT, AlarmOutcome.PLAYED), answers)
        assertFalse(vibrator.isVibrating)
    }

    @Test
    fun `without a vibrator the sound still plays`() {
        vibrator.setHasVibrator(false)
        play(sound = true, vibrate = true)
        idleFor(AlarmDurationPolicy.TONE_TIMEOUT_MS)
        assertEquals(listOf(AlarmOutcome.PLAYED), answers)
    }

    @Test
    fun `without a vibrator an unavailable sound fails at once`() {
        vibrator.setHasVibrator(false)
        breakPlayer()
        play(sound = true, vibrate = true)
        assertEquals(listOf(AlarmOutcome.FAILED), answers)
    }

    /** Lets every later player fail to open the bundled sound. */
    private fun breakPlayer() {
        play(sound = true, vibrate = false)
        idleFor(AlarmDurationPolicy.TONE_TIMEOUT_MS)
        ShadowMediaPlayer.addException(players.single().dataSource, IOException("no codec"))
        answers.clear()
    }

    @Test
    fun `a device without a vibrator service still answers`() {
        val noVibrator =
            object : ContextWrapper(application) {
                override fun getSystemService(name: String): Any? = null
            }
        val silent = AlarmPlayer(noVibrator, Handler(Looper.getMainLooper()))
        for (level in listOf(Build.VERSION_CODES.S, Build.VERSION_CODES.R)) {
            sdk.pretend(level)
            silent.play(AlarmRequest(sound = false, vibrate = true)) { answers += it }
        }

        assertEquals(listOf(AlarmOutcome.NO_OUTPUT, AlarmOutcome.NO_OUTPUT), answers)
    }

    @Test
    fun `an unavailable player fails, after the vibration if there is one`() {
        breakPlayer()
        play(sound = true, vibrate = false)
        assertEquals(listOf(AlarmOutcome.FAILED), answers)

        play(sound = true, vibrate = true)
        assertEquals(1, answers.size)
        idleFor(AlarmDurationPolicy.VIBRATION_MS)
        assertEquals(listOf(AlarmOutcome.FAILED, AlarmOutcome.FAILED), answers)
    }

    private companion object {
        const val SOUND_MS = 1_180
        const val PREPARE_MS = 800L
    }
}
