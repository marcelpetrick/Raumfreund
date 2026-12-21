// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import io.flutter.plugin.common.EventChannel
import org.junit.Assert.assertEquals
import org.junit.Test

class LevelEventSinkTest {
    @Test
    fun `events carry their session only while the listener is attached`() {
        val handler = LevelEventSink()
        val listener = RecordingSink()

        handler.reading(1L, -30.0)
        handler.failure(1L, LevelFailure.PERMISSION_MISSING)
        handler.onListen(null, listener)
        handler.reading(2L, -42.5)
        handler.failure(2L, LevelFailure.MICROPHONE_BUSY)
        handler.onCancel(null)
        handler.reading(3L, -50.0)
        handler.failure(3L, LevelFailure.RECORDING_ABORTED)

        assertEquals(
            listOf(
                mapOf("sessionId" to 2L, "dbfs" to -42.5),
                mapOf("sessionId" to 2L, "error" to LevelFailure.MICROPHONE_BUSY.code),
            ),
            listener.events,
        )
    }

    private class RecordingSink : EventChannel.EventSink {
        val events = mutableListOf<Any?>()

        override fun success(event: Any?) {
            events.add(event)
        }

        override fun error(
            errorCode: String,
            errorMessage: String?,
            errorDetails: Any?,
        ): Nothing = error("Unexpected channel error: $errorCode")

        override fun endOfStream(): Nothing = error("Unexpected end of stream")
    }
}
