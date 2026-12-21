// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

package it.marcelpetrick.raumfreund

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import android.util.Log
import androidx.core.content.edit

/**
 * RECORD_AUDIO permission status and request.
 *
 * At most one request runs at a time. Its result arrives through
 * [onRequestPermissionsResult]. The activity pause caused by the system
 * dialog does not touch the pending request; only [completePending] (called
 * when the activity is destroyed) answers it early.
 */
class MicrophonePermission(
    private val activity: Activity,
) : PermissionControl {
    private val preferences =
        activity.getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)
    private val flow =
        PermissionRequestFlow(
            mark = PreferencesRequestedMark(preferences),
            currentStatus = this::status,
            launch = { activity.requestPermissions(arrayOf(PERMISSION), REQUEST_CODE) },
        )

    override fun status(): PermissionStatus =
        PermissionPolicy.decide(
            granted = isGranted(),
            requestedBefore = preferences.getBoolean(KEY_REQUESTED, false),
            showRationale = activity.shouldShowRequestPermissionRationale(PERMISSION),
        )

    override fun request(onResult: (PermissionStatus) -> Unit): Boolean = flow.begin(onResult)

    /**
     * Forwarded from the activity; returns true if the result was ours.
     * [grantResults] is empty when the request was interrupted.
     */
    fun onRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_CODE) return false
        flow.finish(grantResults)
        return true
    }

    /** Answers a pending request early (idempotent); no result will follow. */
    fun completePending() = flow.interrupt()

    override fun openAppSettings(): Boolean {
        val intent =
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", activity.packageName, null))
        return try {
            activity.startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            Log.w(TAG, "No app details settings activity", e)
            false
        }
    }

    private fun isGranted(): Boolean = activity.checkSelfPermission(PERMISSION) == PackageManager.PERMISSION_GRANTED

    private class PreferencesRequestedMark(
        private val preferences: SharedPreferences,
    ) : RequestedMark {
        override fun get(): Boolean = preferences.getBoolean(KEY_REQUESTED, false)

        override fun set(value: Boolean) = preferences.edit { putBoolean(KEY_REQUESTED, value) }
    }

    private companion object {
        const val PERMISSION = Manifest.permission.RECORD_AUDIO
        const val REQUEST_CODE = 0x5246
        const val PREFERENCES_NAME = "raumfreund_native_permission"
        const val KEY_REQUESTED = "microphoneRequested"
        const val TAG = "Raumfreund.Permission"
    }
}

/** Persistent mark that the permission has been requested before. */
interface RequestedMark {
    /** Whether a request counts for the permanent-denial inference. */
    fun get(): Boolean

    /** Stores the mark. */
    fun set(value: Boolean)
}

/**
 * Bookkeeping of the single pending permission request, free of Android
 * framework classes so that its callbacks can be tested on the JVM.
 *
 * [currentStatus] must derive its answer from [mark] (see [PermissionPolicy]).
 */
class PermissionRequestFlow(
    private val mark: RequestedMark,
    private val currentStatus: () -> PermissionStatus,
    private val launch: () -> Unit,
) {
    private var pending: ((PermissionStatus) -> Unit)? = null
    private var markBeforeRequest = false

    /** Starts a request; false without calling [onResult] while one runs. */
    fun begin(onResult: (PermissionStatus) -> Unit): Boolean {
        if (pending != null) return false
        if (currentStatus() == PermissionStatus.GRANTED) {
            onResult(PermissionStatus.GRANTED)
            return true
        }
        pending = onResult
        // Stored before the dialog: if the process dies meanwhile, the
        // request still counts for the permanentlyDenied inference.
        markBeforeRequest = mark.get()
        mark.set(true)
        launch()
        return true
    }

    /** The system answered; [grantResults] is empty when interrupted. */
    fun finish(grantResults: IntArray) {
        if (grantResults.isEmpty()) interrupt() else answer(interrupted = false)
    }

    /** No user answer will arrive for the pending request (idempotent). */
    fun interrupt() = answer(interrupted = true)

    private fun answer(interrupted: Boolean) {
        val callback = pending ?: return
        pending = null
        if (!interrupted) {
            callback(currentStatus())
            return
        }
        // The user gave no answer, so this request proves nothing about a
        // permanent denial: restore the earlier mark and keep it retryable.
        mark.set(markBeforeRequest)
        val status = currentStatus()
        callback(if (status == PermissionStatus.PERMANENTLY_DENIED) PermissionStatus.DENIED else status)
    }
}
