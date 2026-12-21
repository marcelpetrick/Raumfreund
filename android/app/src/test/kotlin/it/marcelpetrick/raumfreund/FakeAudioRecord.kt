// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.media.AudioRecord
import org.junit.rules.ExternalResource
import org.robolectric.annotation.Implementation
import org.robolectric.annotation.Implements
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/** Script and protocol of all [FakeAudioRecord]s of one test. */
class FakeMicrophone : ExternalResource() {
    /** Reported minimum buffer size in bytes. */
    var minBufferBytes = 4_096

    /** Runs when a record for the given audio source is created; may throw. */
    var onCreate: (source: Int) -> Unit = {}

    /** Sources whose record stays uninitialized. */
    var unusableSources = emptySet<Int>()

    /** Whether startRecording reaches the recording state. */
    var records = true

    /** Whether startRecording and stop throw like a broken record. */
    var broken = false

    /** Answers one read of up to size samples into the buffer. */
    @Volatile
    var onRead: (buffer: ShortArray, offset: Int, size: Int) -> Int = { _, _, _ -> 0 }

    /** Audio sources, starts, stops and releases in order. */
    val calls = CopyOnWriteArrayList<String>()

    /** Opens when a record is stopped. */
    @Volatile
    var stopped = CountDownLatch(1)

    /** Requested buffer sizes in bytes. */
    val bufferSizes = CopyOnWriteArrayList<Int>()

    /** Blocks the reader thread until the record has been stopped. */
    fun awaitStop() = check(stopped.await(TIMEOUT_S, TimeUnit.SECONDS)) { "record was not stopped" }

    override fun before() {
        current = this
    }

    override fun after() {
        current = null
    }

    companion object {
        /** Longest wait for another thread before a test fails. */
        const val TIMEOUT_S = 10L

        @Volatile
        private var current: FakeMicrophone? = null

        /** The microphone of the running test. */
        fun current(): FakeMicrophone = checkNotNull(current) { "FakeMicrophone rule is missing" }
    }
}

/** Replaces the platform's AudioRecord by the script of [FakeMicrophone]. */
@Implements(AudioRecord::class)
class FakeAudioRecord {
    private val microphone = FakeMicrophone.current()
    private var source = 0

    @Volatile
    private var recording = false

    @Implementation
    @Suppress("ktlint:standard:function-naming", "FunctionNaming", "UnusedParameter")
    fun __constructor__(
        audioSource: Int,
        sampleRateInHz: Int,
        channelConfig: Int,
        audioFormat: Int,
        bufferSizeInBytes: Int,
    ) {
        source = audioSource
        microphone.calls += "create:$audioSource"
        microphone.bufferSizes += bufferSizeInBytes
        microphone.onCreate(audioSource)
    }

    @Implementation
    fun getState(): Int = if (source in microphone.unusableSources) AudioRecord.STATE_UNINITIALIZED else AudioRecord.STATE_INITIALIZED

    @Implementation
    fun startRecording() {
        check(!microphone.broken) { "startRecording() called on an uninitialized AudioRecord." }
        microphone.calls += "start"
        recording = microphone.records
    }

    @Implementation
    fun getRecordingState(): Int = if (recording) AudioRecord.RECORDSTATE_RECORDING else AudioRecord.RECORDSTATE_STOPPED

    @Implementation
    fun getAudioSessionId(): Int = SESSION_ID

    @Implementation
    @Suppress("UnusedParameter")
    fun read(
        audioData: ShortArray,
        offsetInShorts: Int,
        sizeInShorts: Int,
        readMode: Int,
    ): Int = microphone.onRead(audioData, offsetInShorts, sizeInShorts)

    @Implementation
    fun stop() {
        microphone.stopped.countDown()
        check(!microphone.broken) { "stop() called on an uninitialized AudioRecord." }
        microphone.calls += "stop"
        recording = false
    }

    @Implementation
    fun release() {
        microphone.calls += "release"
    }

    companion object {
        /** Audio session id of every fake record. */
        const val SESSION_ID = 77

        @Implementation
        @JvmStatic
        @Suppress("UnusedParameter")
        fun getMinBufferSize(
            sampleRateInHz: Int,
            channelConfig: Int,
            audioFormat: Int,
        ): Int = FakeMicrophone.current().minBufferBytes
    }
}
