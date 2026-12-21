// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.Manifest
import android.app.Activity
import android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.StandardMethodCodec
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import java.nio.ByteBuffer

@RunWith(RobolectricTestRunner::class)
@Config(shadows = [FakeAudioRecord::class])
class PlatformBridgeTest {
    @get:Rule
    val microphone = FakeMicrophone()

    /** Keeps the channel handlers and plays the Dart side of a method call. */
    private class FakeMessenger : BinaryMessenger {
        val handlers = mutableMapOf<String, BinaryMessenger.BinaryMessageHandler>()

        override fun send(
            channel: String,
            message: ByteBuffer?,
        ) = Unit

        override fun send(
            channel: String,
            message: ByteBuffer?,
            callback: BinaryMessenger.BinaryReply?,
        ) = Unit

        override fun setMessageHandler(
            channel: String,
            handler: BinaryMessenger.BinaryMessageHandler?,
        ) {
            if (handler == null) handlers.remove(channel) else handlers[channel] = handler
        }

        /** Calls [method]; the returned list receives the decoded answer. */
        fun call(
            method: String,
            arguments: Any? = null,
        ): List<Any?> {
            val answers = mutableListOf<Any?>()
            val message = StandardMethodCodec.INSTANCE.encodeMethodCall(MethodCall(method, arguments))
            message.rewind()
            handlers.getValue(ChannelNames.CONTROL).onMessage(message) { reply ->
                val answer = checkNotNull(reply)
                answer.rewind()
                answers += StandardMethodCodec.INSTANCE.decodeEnvelope(answer)
            }
            return answers
        }
    }

    private val activity = Robolectric.buildActivity(Activity::class.java).setup().get()
    private val messenger = FakeMessenger()
    private val bridge = PlatformBridge(activity, messenger)

    @Before
    fun grantMicrophone() = shadowOf(RuntimeEnvironment.getApplication()).grantPermissions(Manifest.permission.RECORD_AUDIO)

    private fun measure() {
        assertEquals(listOf(null), messenger.call(Methods.START_LEVELS, mapOf("sessionId" to 1)))
        assertEquals(listOf(null), messenger.call(Methods.SET_KEEP_SCREEN_ON, mapOf("enabled" to true)))
        assertEquals("start", microphone.calls.last())
        assertEquals(FLAG_KEEP_SCREEN_ON, screenFlag())
    }

    private fun screenFlag() = activity.window.attributes.flags and FLAG_KEEP_SCREEN_ON

    @Test
    fun `every control call reaches its component`() {
        assertEquals(setOf(ChannelNames.CONTROL, ChannelNames.LEVELS), messenger.handlers.keys)
        assertEquals(listOf("granted"), messenger.call(Methods.PERMISSION_STATUS))
        assertEquals(listOf(null), messenger.call(Methods.PLAY_ALARM, mapOf("sound" to false, "vibrate" to false)))
        val info = messenger.call(Methods.APP_INFO).single() as Map<*, *>
        assertNotNull(info["versionCode"])
        measure()
        bridge.onStop()
    }

    @Test
    fun `leaving the app stops measuring and lets the screen turn off`() {
        measure()
        bridge.onStop()

        assertEquals("release", microphone.calls.last())
        assertEquals(0, screenFlag())
    }

    @Test
    fun `destroying the activity answers an open permission request`() {
        shadowOf(RuntimeEnvironment.getApplication()).denyPermissions(Manifest.permission.RECORD_AUDIO)
        val answers = messenger.call(Methods.REQUEST_PERMISSION)
        assertEquals(emptyList<Any?>(), answers)

        bridge.onDestroy()
        assertEquals(listOf("denied"), answers)
    }

    @Test
    fun `disposing stops measuring and detaches the channels`() {
        measure()
        bridge.dispose()

        assertEquals("release", microphone.calls.last())
        assertTrue(messenger.handlers.isEmpty())
    }
}
