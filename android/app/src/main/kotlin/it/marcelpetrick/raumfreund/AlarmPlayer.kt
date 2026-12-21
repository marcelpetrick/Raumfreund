// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.SystemClock
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import androidx.annotation.RequiresApi

/**
 * Short alarm: a whistle followed by a hushing "sch-sch-schhh"
 * (about 1.2 s) and, if the device has a vibrator, the pulse pattern
 * [AlarmDurationPolicy.VIBRATION_PATTERN_MS]. The whistle cuts through
 * the noise; the hush tells children in any language that it is too loud.
 *
 * The sound has the alarm usage: the user switched the alarm tone on explicitly
 * in the app, so it must stay audible when the ringer is muted or set to
 * vibrate (typical in classrooms), and the alarm volume is independent of
 * media/notification volume. The notification usage would silently drop the
 * alarm in exactly those situations. The in-app switch is the way to mute it.
 * The vibration carries the alarm usage for the same reason: without
 * attributes Android 13+ treats it as "unknown" usage, which the system may
 * scale down or suppress, for example in silent mode.
 *
 * Completion is reported once on [handler]'s thread after the vibration and
 * after the end, a failure or the cut-off of the sound, so the caller can
 * ignore the microphone while its own tone is playing. [play] must be called
 * on that thread as well.
 */
class AlarmPlayer(
    private val context: Context,
    private val handler: Handler,
) : AlarmControl {
    override fun play(
        request: AlarmRequest,
        onDone: (success: Boolean) -> Unit,
    ) {
        // Before the player is prepared, because the Dart side is already waiting.
        val cutOffAt = SystemClock.uptimeMillis() + AlarmDurationPolicy.TONE_TIMEOUT_MS
        val vibrator = if (request.vibrate) availableVibrator() else null
        val tone = if (request.sound) createTone() else null
        vibrator?.let(::vibrate)
        when {
            tone != null -> playTone(tone, cutOffAt, vibrator != null, onDone)
            vibrator != null -> handler.postDelayed({ onDone(!request.sound) }, AlarmDurationPolicy.VIBRATION_MS)
            else -> onDone(!request.sound)
        }
    }

    /**
     * Plays [tone] and answers after its real end: the output of some devices
     * starts late, and a fixed delay would cut the hush off and let the
     * microphone hear the rest of it. The first of end, error and timeout
     * decides; it cancels the others. The vibration, if any, starts now.
     */
    private fun playTone(
        tone: MediaPlayer,
        cutOffAt: Long,
        vibrate: Boolean,
        onDone: (success: Boolean) -> Unit,
    ) {
        val startedAt = SystemClock.uptimeMillis()

        fun answer(success: Boolean) {
            tone.release()
            onDone(success)
        }
        // A sound that is still running was heard for the most part, so
        // cutting it off here counts as played.
        val timeout =
            Runnable {
                Log.w(TAG, "Alarm sound did not report its end")
                answer(success = true)
            }

        fun end(success: Boolean) {
            tone.setOnCompletionListener(null)
            tone.setOnErrorListener(null)
            handler.removeCallbacks(timeout)
            val elapsed = SystemClock.uptimeMillis() - startedAt
            handler.postDelayed({ answer(success) }, AlarmDurationPolicy.waitAfterToneMs(elapsed, vibrate))
        }
        tone.setOnCompletionListener { end(success = true) }
        tone.setOnErrorListener { _, what, extra ->
            Log.w(TAG, "Alarm sound failed ($what, $extra)")
            end(success = false)
            true
        }
        handler.postAtTime(timeout, cutOffAt)
        try {
            tone.start()
        } catch (e: IllegalStateException) {
            Log.w(TAG, "Alarm sound did not start", e)
            end(success = false)
        }
    }

    /** The prepared alarm sound; null if no player could be created for it. */
    private fun createTone(): MediaPlayer? {
        val attributes =
            AudioAttributes
                .Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        // Prepares the short bundled file synchronously; logs and returns null on failure.
        val player =
            MediaPlayer.create(context, R.raw.alarm_too_loud, attributes, AudioManager.AUDIO_SESSION_ID_GENERATE)
        if (player == null) Log.w(TAG, "Alarm sound unavailable")
        return player
    }

    private fun availableVibrator(): Vibrator? {
        val vibrator =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                context.getSystemService(VibratorManager::class.java)?.defaultVibrator
            } else {
                legacyVibrator()
            }
        return vibrator?.takeIf { it.hasVibrator() }
    }

    // Before API 31 there is no VibratorManager; the Vibrator service is used directly.
    private fun legacyVibrator(): Vibrator? = context.getSystemService(Vibrator::class.java)

    private fun vibrate(vibrator: Vibrator) {
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU -> vibrateAsAlarm(vibrator)
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O -> vibrateWithAudioUsage(vibrator)
            else -> legacyVibrate(vibrator)
        }
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun pattern(): VibrationEffect = VibrationEffect.createWaveform(AlarmDurationPolicy.VIBRATION_PATTERN_MS, NO_REPEAT)

    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    private fun vibrateAsAlarm(vibrator: Vibrator) {
        vibrator.vibrate(pattern(), VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM))
    }

    // API 26-32 classify a vibration through AudioAttributes; that overload is
    // deprecated from API 33, which uses VibrationAttributes above instead.
    @RequiresApi(Build.VERSION_CODES.O)
    @Suppress("DEPRECATION")
    private fun vibrateWithAudioUsage(vibrator: Vibrator) {
        val attributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build()
        vibrator.vibrate(pattern(), attributes)
    }

    // VibrationEffect exists from API 26; API 24-25 only have vibrate(pattern, repeat).
    @Suppress("DEPRECATION")
    private fun legacyVibrate(vibrator: Vibrator) {
        vibrator.vibrate(AlarmDurationPolicy.VIBRATION_PATTERN_MS, NO_REPEAT)
    }

    private companion object {
        const val TAG = "Raumfreund.Alarm"
        const val NO_REPEAT = -1
    }
}
