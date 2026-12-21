// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import kotlin.math.max

/** Durations of the alarm output and when `playAlarm` may answer. */
object AlarmDurationPolicy {
    /**
     * Time after the call at which the alarm sound (res/raw/alarm_too_loud.ogg,
     * about 1.2 s) is cut off if the player has not reported its end. It leaves
     * a slow output time to finish and stays well below the 2.5 s after which
     * the Dart side stops waiting (MonitorController.alarmOutputTimeout).
     */
    const val TONE_TIMEOUT_MS = 1700L

    /**
     * Vibration as off/on timings in ms: three pulses. A single 300 ms pulse
     * was easy to miss with the phone lying on a desk; three distinct pulses
     * are noticeable and still end quickly, because the microphone is ignored
     * while the motor runs.
     */
    val VIBRATION_PATTERN_MS =
        longArrayOf(0L, PULSE_MS, PAUSE_MS, PULSE_MS, PAUSE_MS, LAST_PULSE_MS)

    /** One short vibration pulse. */
    const val PULSE_MS = 250L

    /** Pause between pulses; long enough to feel them as separate. */
    const val PAUSE_MS = 120L

    /** The last pulse is longer, so the pattern ends clearly. */
    const val LAST_PULSE_MS = 400L

    /** Length of the whole vibration pattern. */
    val VIBRATION_MS = VIBRATION_PATTERN_MS.sum()

    /**
     * The player may report the end slightly before the last samples leave
     * the speaker. The margin covers that and the echo in the room, so the
     * microphone is no longer influenced when the answer comes.
     */
    const val OUTPUT_LATENCY_MARGIN_MS = 100L

    /**
     * Time to wait after the sound ended (or failed) [elapsedMs] after the
     * alarm started: at least the margin, and until the vibration is over.
     */
    fun waitAfterToneMs(
        elapsedMs: Long,
        vibrate: Boolean,
    ): Long = max(OUTPUT_LATENCY_MARGIN_MS, (if (vibrate) VIBRATION_MS else 0L) - elapsedMs)
}
