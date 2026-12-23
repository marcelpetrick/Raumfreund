// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File

/** Compares the names in Protocol.kt with the ones the Dart adapters use. */
class ProtocolTest {
    private val ports = dartSource("monitor/infrastructure/platform_monitor_ports.dart")
    private val appInfo = dartSource("about/infrastructure/platform_app_info.dart")

    @Test
    fun `channel names match the Dart side`() {
        assertEquals(listOf(ChannelNames.CONTROL), find("controlChannelName =\\s*'([^']+)'", ports))
        assertEquals(listOf(ChannelNames.LEVELS), find("levelsChannelName =\\s*'([^']+)'", ports))
        assertEquals(listOf(ChannelNames.CONTROL), find("_controlChannelName =\\s*'([^']+)'", appInfo))
    }

    @Test
    fun `method names match the Dart side`() {
        val kotlinNames =
            listOf(
                Methods.PERMISSION_STATUS,
                Methods.REQUEST_PERMISSION,
                Methods.OPEN_APP_SETTINGS,
                Methods.START_LEVELS,
                Methods.STOP_LEVELS,
                Methods.PLAY_ALARM,
                Methods.SET_KEEP_SCREEN_ON,
                Methods.APP_INFO,
            )
        val dartNames = find("\\.invokeMethod<[^(]*>\\(\\s*'([^']+)'", ports + appInfo)
        assertEquals(kotlinNames.sorted(), dartNames.sorted())
    }

    @Test
    fun `the alarm answer without output matches the Dart side`() {
        assertEquals(listOf(AlarmAnswers.NO_OUTPUT), find("_noAlarmOutput =\\s*'([^']+)'", ports))
    }

    @Test
    fun `level failure codes match the Dart side`() {
        // Dart reads every other code as "unavailable", so that one is not in its source.
        val dartCodes = find("'([^']+)' => LevelFailure\\.\\w+", ports) + "unavailable"
        assertEquals(dartCodes, LevelFailure.entries.map { it.code })
        // The codes and the names of the Dart values are the same words.
        assertEquals(dartCodes - "unavailable", find("'[^']+' => LevelFailure\\.(\\w+)", ports))
    }

    private fun dartSource(path: String) = File("../../lib/features/$path").readText()

    private fun find(
        pattern: String,
        source: String,
    ) = Regex(pattern).findAll(source).map { it.groupValues[1] }.toList()
}
