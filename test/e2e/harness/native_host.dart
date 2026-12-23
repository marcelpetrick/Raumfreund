// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answer of the user in the system permission dialog.
enum DialogAnswer {
  /// "Allow".
  allow,

  /// "Deny"; Android may ask again.
  deny,

  /// "Deny" for the second time; Android never asks again.
  denyForever,
}

/// The Android side of `docs/platform-channels.md`, on the real channel names
/// and with the real message encoding.
///
/// It follows the Kotlin host: one level session at a time, readings only for
/// the running session and only while Dart listens, a failure ends the session
/// before it is reported, and leaving the app stops recording silently.
final class NativeHost {
  /// Creates the host and connects it to the channels of [_messenger].
  NativeHost(this._messenger) {
    _messenger
      ..setMockMethodCallHandler(_control, _onControlCall)
      ..setMockMethodCallHandler(_levels, _onLevelsCall);
  }

  static const _control = MethodChannel('it.marcelpetrick.raumfreund/control');

  /// The method-call half of the event channel (`listen` and `cancel`).
  static const _levels = MethodChannel('it.marcelpetrick.raumfreund/levels');

  /// Length of the alarm on a device: three pulses or about 1.2 s of sound.
  static const alarmLength = Duration(milliseconds: 1300);

  final TestDefaultBinaryMessenger _messenger;

  /// Every call in order, e.g. `startLevels 1` or `alarm sound+vibration`.
  final List<String> calls = [];

  /// Whether the microphone permission is granted.
  bool granted = true;

  /// What the user taps in the dialog; null leaves the dialog open until
  /// [answerDialog].
  DialogAnswer? dialogAnswer = DialogAnswer.allow;

  /// How long the recorder needs until `startLevels` is answered.
  Duration startupTime = Duration.zero;

  /// Error code of the next `startLevels` calls, or null.
  String? startError;

  /// Whether the alarm output answers `unavailable`.
  bool alarmFails = false;

  /// Whether the device has a vibrator; many tablets have none.
  bool hasVibrator = true;

  /// Whether the Android app settings cannot be opened.
  bool settingsFail = false;

  /// Whether reading the package information fails.
  bool appInfoFails = false;

  bool _permanentlyDenied = false;
  Completer<String>? _dialog;
  int? _session;
  bool _listening = false;

  /// Id of the running level session, or null while nothing records.
  int? get recordingSession => _session;

  /// Whether Android was told to keep the screen on.
  bool screenOn = false;

  /// The alarm calls in [calls].
  List<String> get alarms => [
    for (final call in calls)
      if (call.startsWith('alarm')) call,
  ];

  /// The session starts in [calls].
  List<String> get starts => [
    for (final call in calls)
      if (call.startsWith('startLevels')) call,
  ];

  String get _permission => granted
      ? 'granted'
      : _permanentlyDenied
      ? 'permanentlyDenied'
      : 'denied';

  /// The user answers the open permission dialog.
  void answerDialog(DialogAnswer answer) {
    granted = answer == DialogAnswer.allow;
    _permanentlyDenied = answer == DialogAnswer.denyForever;
    final dialog = _dialog!;
    _dialog = null;
    dialog.complete(_permission);
  }

  /// Delivers one 100 ms window of the running session.
  void reading(double dbfs) {
    if (_session case final session?) staleReading(session, dbfs);
  }

  /// Delivers a reading tagged with [session], whether or not it still runs.
  void staleReading(int session, double dbfs) {
    assert(dbfs <= 0, 'the recorder never reports more than 0 dBFS');
    _send({'sessionId': session, 'dbfs': dbfs});
  }

  /// The running session ends with the documented error [code].
  void failRecording(String code) {
    final session = _session!;
    _session = null;
    _send({'sessionId': session, 'error': code});
  }

  /// The event stream itself reports an error.
  void breakStream() => _sendRaw(
    const StandardMethodCodec().encodeErrorEnvelope(code: 'broken stream'),
  );

  /// The event stream closes unexpectedly.
  void endStream() => _sendRaw(null);

  /// The activity is no longer visible: `PlatformBridge.onStop`.
  void onActivityStopped() {
    _session = null;
    screenOn = false;
  }

  /// The process ended; the permission and the user's answers stay.
  void onProcessEnded() {
    onActivityStopped();
    _listening = false;
    calls.clear();
  }

  void _send(Map<String, Object> event) =>
      _sendRaw(const StandardMethodCodec().encodeSuccessEnvelope(event));

  void _sendRaw(ByteData? message) {
    if (!_listening) return;
    unawaited(_messenger.handlePlatformMessage(_levels.name, message, (_) {}));
  }

  Future<Object?> _onLevelsCall(MethodCall call) async {
    calls.add(call.method);
    _listening = call.method == 'listen';
    return null;
  }

  Future<Object?> _onControlCall(MethodCall call) async {
    final arguments = call.arguments as Map<Object?, Object?>? ?? const {};
    switch (call.method) {
      case 'permissionStatus':
        calls.add('permissionStatus');
        return _permission;
      case 'requestPermission':
        return _requestPermission();
      case 'openAppSettings':
        calls.add('openAppSettings');
        if (settingsFail) throw PlatformException(code: 'unavailable');
        return null;
      case 'startLevels':
        await _startLevels(arguments['sessionId']! as int);
        return null;
      case 'stopLevels':
        calls.add('stopLevels');
        _session = null;
        return null;
      case 'playAlarm':
        return _playAlarm(
          sound: arguments['sound']! as bool,
          vibrate: arguments['vibrate']! as bool,
        );
      case 'setKeepScreenOn':
        screenOn = arguments['enabled']! as bool;
        calls.add('screenOn $screenOn');
        return null;
      case 'appInfo':
        calls.add('appInfo');
        if (appInfoFails) throw PlatformException(code: 'unavailable');
        return {'versionName': '9.8.7', 'versionCode': 654};
    }
    throw MissingPluginException('undocumented method ${call.method}');
  }

  Future<String> _requestPermission() async {
    calls.add('requestPermission');
    if (_dialog != null) throw PlatformException(code: 'busy');
    if (granted || _permanentlyDenied) return _permission;
    final dialog = _dialog = Completer<String>();
    if (dialogAnswer case final answer?) answerDialog(answer);
    return dialog.future;
  }

  Future<void> _startLevels(int session) async {
    calls.add('startLevels $session');
    _session = null;
    if (!granted) throw PlatformException(code: 'permissionMissing');
    if (startError case final code?) throw PlatformException(code: code);
    _session = session;
    if (startupTime > Duration.zero) await Future<void>.delayed(startupTime);
  }

  Future<String?> _playAlarm({
    required bool sound,
    required bool vibrate,
  }) async {
    final parts = [if (sound) 'sound', if (vibrate) 'vibration'];
    calls.add('alarm ${parts.join('+')}');
    if (alarmFails) throw PlatformException(code: 'unavailable');
    if (!sound && vibrate && !hasVibrator) return 'noOutput';
    await Future<void>.delayed(alarmLength);
    return null;
  }
}
