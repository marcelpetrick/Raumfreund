<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# Measurement model

Raumfreund reads approximately 100 ms windows of mono 16-bit PCM through
Android `AudioRecord`. Kotlin calculates RMS and converts it to dBFS. The PCM
buffer is reused or discarded immediately; only a numeric level and session ID
cross into Dart.

The phone microphone has no calibrated sound-pressure reference. Raumfreund
therefore maps the digital result into its 0–130 display scale, applies the
user's bounded calibration correction and labels the result as estimated. It
is useful for room feedback, not occupational safety, legal evidence or
certified acoustic measurement.

Alarm decisions use unsmoothed calibrated values. The gauge uses a separate
display smoother, so animation can never delay or accelerate an alarm.

Zones use a fast-attack, slow-release hysteresis ([ADR
0004](adr/0004-zone-hysteresis.md)). Each sample is classified (a value
exactly on a limit belongs to the higher zone) and weighted with the time
since the previous sample, capped at 200 ms so that a delayed sample cannot
stand for a whole stall. A zone is entered when at least 50 % of the covered
part of the last second was at or above it, and left only when less than 15 %
of the last three seconds was; a window counts only once at least half of it
is covered. Noise peaks therefore show up within about 0.5 s, while a room
needs about 2.5 s of quiet to cool down. Bursts with pauses (e.g. 0.6 s loud
every 2 s, or 0.5 s shouts every 3 s), a level hovering around a limit or
short dips keep the zone and still alarm; a quiet room with occasional clicks
(one in eight samples) becomes green. The first sample after start, reset or a
gap over one second is adopted immediately and held for one second.

One noise phase covers yellow and red: once the room is too loud, the
countdown keeps running when the other threshold is crossed (owner decision
2026-12-21). The phase is measured from the first sample of the contiguous
loud run that led to its confirmation to the latest yellow or red sample.
Pauses between loud samples count (a classroom with a shout every few seconds
is loud), but a quiet tail does not: 8 s of shouting followed by silence never
alarms (default delay). The alarm fires only on a loud sample, at least the
configured alarm delay after the phase start (Settings, 3–60 s in whole
seconds, default 10 s; owner decision 2026-10-04). A changed delay applies
from the next measurement start. Samples that arrive too sparsely to fill the
three-second window (e.g. one per second) for more than three seconds are
treated like a gap and never trigger an alarm. So that this is not silent, the
status panel shows "Messung unsicher – zu wenige Messwerte" once readings have
covered less than half of the last three seconds for at least two seconds
(regular readings slower than one per 0.4 s); a single stall does not show it.
The hint disappears after three seconds with at least 60 % coverage (about one
reading per 0.33 s or faster) and on stop, reset or error, and does not change
any zone or alarm decision (ADR 0004). If readings stop altogether, or only
digital silence at the -100 dBFS floor arrives (a muted microphone), for 3 s
(5 s right after the start), the measurement ends with the headline "Keine
Messwerte" and an explanation instead of keeping the last zone on screen; the
own alarm tone pauses this check (ADR 0003). Confirmed green, a gap over one
second, session stop or the end of the app's own alarm output starts a new
phase. Each phase alarms at most once. With sound or vibration on, the output
ends the phase, so a room that stays loud gets the alarm again after another
delay; with both off, nothing is played, the alarm is only shown and stays
shown for the rest of that phase. The same holds with only vibration on if the
device has no vibrator, which is common for tablets. While the alarm tone
plays, readings are ignored: the displayed zone stays frozen and gauge and
timeline do not show the tone.

Once the alarm has fired and the room is red, the selected companion walks away. The
companion stays away, even if
the room drops to yellow, until green is settled (confirmed by the hysteresis,
or, right after the alarm tone, backed by at least 1.5 s with less than 15 %
above green) or the measurement stops, resets or fails.

The timeline covers the last 10 minutes and stores only timestamp/number pairs
in RAM. Every raw level feeds a peak envelope with instant attack and a 4 s
exponential release, so peaks show at once and cool down slowly. The chart
keeps one point per 10 s bucket (the mean of the envelope, at most 60 points);
the open bucket is shown as a live point refreshed at most once per second.
The gauge uses the same idea with a 100 ms attack and a 1 s release. Chart
colour shares describe these smoothed points, not the alarm's confirmed zone.
A pause of more than one bucket (10 s) between two readings, such as a stop,
the background or a lost recorder, breaks the line even where the
neighbouring buckets touch (readings at 0 s and 19.9 s); shorter pauses, such
as the alarm tone, stay below the chart's resolution and remain connected.
When no new point arrives because measuring stopped, paused or failed, the
right edge ("now") keeps advancing by one bucket every 10 s, so old points
slide out to the left, leave the screen-reader summary and are gone after ten
minutes instead of being shown as current.

All of these times include the time a locked phone sleeps: the app reads the
Linux clock `CLOCK_BOOTTIME`, which goes on while the device is suspended and
ignores changes of the date and time. Timers stand still meanwhile, so the
timeline also moves on at once when the app comes back. If the clock cannot be
read, a stopwatch bridges the time; it does not count sleep.

A quiet star needs one star interval (60 s, or 5 s in the quick-star test
mode) of confirmed green with the evidence the alarm needs: it is earned only
on a reading backed by readings that cover at least half of the last three
seconds, and the interval restarts wherever the alarm starts a new run (start,
gap over one second, readings too sparse for more than three seconds, a
confirmed change). Readings too sparse for an alarm therefore never earn a
star; once the normal rate returns, the interval can include up to about 4 s
of the last sparse run, exactly as an alarm phase would.
The current quiet-star interval and session counter are session-local; earned
stars are added to the persistent local wallet. Neither is an acoustic record.

## Calibrating

The calibration correction (Settings, −30 to +30 dB) is added to every
estimated level. Settings stops the measurement, so there is no live value
while the slider moves. To calibrate:

1. Put a sound level meter right next to the phone. Set it to C or Z
   weighting if it can: the app measures the unweighted signal, and A
   weighting reads lower for low-frequency sound such as a fan.
2. Play steady broadband noise through a speaker and start a measurement
   on the main screen.
3. Read both values, compute meter minus Raumfreund and open Settings.
4. Add that to the correction already set in Settings (correction +5,
   meter 63 dB, Raumfreund 60 dB: new correction +8), save, and measure
   again to check.

The loudest input a phone can deliver (0 dBFS) is shown as 90 dB plus the
correction. A limit above that is never reached; Settings then names the
highest reachable value but still saves the limit.

The in-app explanation says the same in all four languages. The result stays
an estimate: the phone's microphone, its automatic processing and the room
still differ from a certified meter.
