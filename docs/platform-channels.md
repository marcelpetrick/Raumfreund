# Platform channel protocol

Contract between the Dart app (`lib/features/*/infrastructure/platform_*.dart`)
and the Kotlin host (`android/app/src/main/kotlin/it/marcelpetrick/raumfreund/`).
Each side has its own tests, and `ProtocolTest` reads the Dart adapters and
compares the channel names, method names, level failure codes and the
`noOutput` answer with `Protocol.kt`. No test reads this document. Changing it
requires changing both sides in the same commit.

## Method channel `it.marcelpetrick.raumfreund/control`

All methods run on the Android main thread and answer exactly once.

| Method | Arguments | Success result | Errors (`code`) |
| --- | --- | --- | --- |
| `permissionStatus` | – | `"granted"` \| `"denied"` \| `"permanentlyDenied"` | – |
| `requestPermission` | – | same as above | `busy` (a request is already running) |
| `openAppSettings` | – | `null` | `unavailable` |
| `startLevels` | `{"sessionId": int}` | `null` once `AudioRecord` is recording | `permissionMissing`, `microphoneBusy`, `unavailable`, `invalidArguments` |
| `stopLevels` | – | `null` (idempotent) | – |
| `playAlarm` | `{"sound": bool, "vibrate": bool}` | `null` **after** the sound and vibration have ended (a sound without a reported end is cut off after 1.7 s), or `"noOutput"` at once if there was nothing to play or vibrate with | `unavailable`, `invalidArguments` |
| `setKeepScreenOn` | `{"enabled": bool}` | `null` | `invalidArguments` |
| `appInfo` | – | `{"versionName": String, "versionCode": int}` | – |

Notes:

- `invalidArguments` is defensive: a conforming Dart side never triggers it.
- `permanentlyDenied` is reported when the permission was requested before,
  is not granted and `shouldShowRequestPermissionRationale` is false. Before
  the first request the status is `denied`.
- An interrupted request (the system result has no grant results, or the
  activity is destroyed before the result arrives) carries no answer of the
  user. `requestPermission` then answers `granted` or `denied`, never
  `permanentlyDenied`, and the request does not count as an earlier request
  for later `permissionStatus` calls. The Dart side treats `denied` as
  retryable. Whether Android delivers empty results in every interruption is
  only verifiable on a device.
- When `openAppSettings` fails, the app tells the user to open the Android
  settings themselves and allow the microphone there.
- `requestPermission` must not start recording; the Dart controller starts
  recording only after a grant **and** while the app is in the foreground.
  The activity's pause caused by the permission dialog is not a background
  change and must not cancel the request.
- `startLevels` with a new `sessionId` stops a running session first.
- `playAlarm` without a vibrator (or with `vibrate: false`) only plays the
  tone. A sound that cannot be played answers `unavailable`, after the
  vibration if there is one.
- `playAlarm` with `sound: false` and `vibrate: true` on a device without a
  vibrator answers `"noOutput"`. The Dart side then behaves as if both were
  switched off: the alarm stays shown for the rest of the phase, without a
  warning. `null` and every unknown result mean that the output was played.
  With both `false`, which the Dart side never sends, the answer is `null`.

## Event channel `it.marcelpetrick.raumfreund/levels`

Each event is a map:

| Event | Payload |
| --- | --- |
| Reading | `{"sessionId": int, "dbfs": double}` – RMS of one ~100 ms window, `<= 0` |
| Failure | `{"sessionId": int, "error": "microphoneBusy" \| "recordingAborted"}` – the native session has ended |

The native side stops recording silently when the activity is stopped (real
background) or destroyed, because the Dart lifecycle observes the same
expected transition. Unexpected read failures emit `recordingAborted`; an
unexpectedly closed event stream is handled the same way. Events of an old
session may still arrive after a new one has started; the Dart side discards
them by `sessionId`.
