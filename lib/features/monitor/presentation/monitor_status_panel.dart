// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/zone_palette.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/glow_panel.dart';
import '../../settings/domain/app_settings.dart';
import '../../shop/domain/pet_kind.dart';
import '../domain/zone.dart';
import 'monitor_view_data.dart';
import 'pet_texts.dart';
import 'stable_text.dart';

/// Status, alarm detail, error recovery and primary measurement action.
class MonitorStatusPanel extends StatelessWidget {
  /// Creates the panel.
  const MonitorStatusPanel({
    required this.data,
    required this.onToggleMeasurement,
    required this.onRetry,
    required this.onOpenAndroidSettings,
    super.key,
  });

  /// Current monitor snapshot.
  final MonitorViewData data;

  /// Starts or stops measurement according to [MonitorViewData.phase].
  final VoidCallback? onToggleMeasurement;

  /// Retries the last failed start.
  final VoidCallback? onRetry;

  /// Opens Android's app settings for a permanently denied permission.
  final VoidCallback? onOpenAndroidSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = ZonePalette.colorOf(data.zone);
    return GlowPanel(
      color: data.phase == MonitorPhase.error ? AppColors.red : color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatusHeadline(data: data),
          // The sleeping hint, the error body and the warnings (alarm output
          // failed, readings too sparse) stay height-variable on purpose:
          // they only occur in rare states, where a layout change is
          // expected and a permanently reserved slot would waste space.
          if (data.phase == MonitorPhase.sleeping) ...[
            const SizedBox(height: 8),
            Text(
              PetTexts(data.pet, l10n).sleepingHint,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          if (data.phase == MonitorPhase.error) ...[
            const SizedBox(height: 12),
            _ErrorBody(error: data.error),
          ],
          if (data.phase != MonitorPhase.error) ...[
            const SizedBox(height: 10),
            _alarmSlot(l10n),
          ],
          if (data.alarmOutputFailed) ...[
            const SizedBox(height: 10),
            _PanelWarning(
              icon: Icons.volume_off_rounded,
              message: l10n.alarmOutputFailed,
            ),
          ],
          if (data.isActive && data.signalThin) ...[
            const SizedBox(height: 10),
            _PanelWarning(
              icon: Icons.warning_amber_rounded,
              message: l10n.signalThin,
            ),
          ],
          const SizedBox(height: 12),
          _QuietStars(data: data),
          const SizedBox(height: 16),
          _action(l10n),
        ],
      ),
    );
  }

  /// Always reserved outside the error phase so that the zone change into
  /// yellow/red does not push the content below down.
  Widget _alarmSlot(AppLocalizations l10n) {
    final remaining = data.alarmSecondsRemaining;
    final counting =
        !data.alarmPlaying && !data.alarmFired && remaining != null;
    return StableText(
      text: _alarmText(l10n),
      // The longest configurable delay; fewer digits are never wider.
      variants: [
        l10n.alarmCountdown(AppSettings.maxAlarmDelaySeconds),
        l10n.alarmImminent,
        l10n.alarmFired,
        l10n.alarmPlaying,
      ],
      textAlign: TextAlign.center,
      // Screen readers say "Sekunden" instead of the abbreviated "s".
      semanticsLabel: counting && remaining > 0
          ? l10n.alarmCountdownSemantics(remaining)
          : null,
    );
  }

  String _alarmText(AppLocalizations l10n) {
    if (data.alarmPlaying) return l10n.alarmPlaying;
    if (data.alarmFired) return l10n.alarmFired;
    final remaining = data.alarmSecondsRemaining;
    if (remaining == null) return '';
    // The delay can be reached during a short pause; the alarm then fires
    // with the next loud reading, so "0 s" would look stuck.
    return remaining > 0 ? l10n.alarmCountdown(remaining) : l10n.alarmImminent;
  }

  Widget _action(AppLocalizations l10n) {
    if (data.phase == MonitorPhase.error) {
      final retry = FilledButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh_rounded),
        label: Text(l10n.errorRetry),
      );
      if (data.error != MonitorErrorKind.permanentlyDenied) return retry;
      // After granting access in the Android settings the teacher returns
      // here; there is no automatic start, so retrying must stay possible.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: onOpenAndroidSettings,
            icon: const Icon(Icons.settings_rounded),
            label: Text(l10n.errorOpenSettings),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l10n.errorRetry),
          ),
        ],
      );
    }
    return FilledButton.icon(
      onPressed: data.isBusy ? null : onToggleMeasurement,
      icon: Icon(data.isActive ? Icons.stop_rounded : Icons.mic_rounded),
      label: Text(_measurementAction(l10n)),
    );
  }

  String _measurementAction(AppLocalizations l10n) {
    if (data.isBusy) return l10n.measureBusy;
    return data.isActive ? l10n.measureStop : l10n.measureStart;
  }
}

/// Non-fatal hint with an icon, announced by TalkBack when it appears.
class _PanelWarning extends StatelessWidget {
  const _PanelWarning({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      children: [
        Icon(icon, color: AppColors.yellow),
        const SizedBox(width: 8),
        Expanded(child: Text(message)),
      ],
    ),
  );
}

class _QuietStars extends StatefulWidget {
  const _QuietStars({required this.data});

  final MonitorViewData data;

  @override
  State<_QuietStars> createState() => _QuietStarsState();
}

class _QuietStarsState extends State<_QuietStars> {
  Timer? _celebration;
  int? _celebratedLevel;
  bool _starCelebrated = false;

  @override
  void didUpdateWidget(_QuietStars oldWidget) {
    super.didUpdateWidget(oldWidget);
    final data = widget.data;
    if (data.levelUpSequence != oldWidget.data.levelUpSequence &&
        data.isActive &&
        data.kittyLevel != null) {
      _celebratedLevel = data.kittyLevel;
      _startCelebration();
    } else if (!data.isActive) {
      _celebration?.cancel();
      _endCelebration();
    } else if (data.stars > oldWidget.data.stars && _celebratedLevel == null) {
      // The count, unlike an event of one reading (0.1 s), is still there if
      // several readings arrive before the next frame.
      _starCelebrated = true;
      _startCelebration();
    }
  }

  void _startCelebration() {
    _celebration?.cancel();
    _celebration = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(_endCelebration);
    });
  }

  void _endCelebration() {
    _celebratedLevel = null;
    _starCelebrated = false;
  }

  String? _celebrationText(AppLocalizations l10n) {
    final level = _celebratedLevel;
    if (level != null) return PetTexts(widget.data.pet, l10n).levelUp(level);
    return _starCelebrated ? l10n.starsJustEarned : null;
  }

  @override
  void dispose() {
    _celebration?.cancel();
    super.dispose();
  }

  /// While a measurement runs: its stars, plus the wallet total once it is
  /// known. Otherwise only the wallet total, because the count of the last
  /// measurement read like a daily total ("2 Sterne heute") and disagreed
  /// with the Sternenladen after a reset; null while the wallet is unknown.
  String? _starText(AppLocalizations l10n) {
    final data = widget.data;
    final total = data.walletStars;
    if (!data.showsSessionStars) {
      return total == null ? null : l10n.starsInShop(total);
    }
    return total == null
        ? l10n.starsCount(data.stars)
        : l10n.starsWithTotal(data.stars, total);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = widget.data;
    final percent = (data.starProgress * 100).round();
    final starText = _starText(l10n);
    final progress = l10n.starsProgress(percent);
    final celebration = _celebrationText(l10n);
    return Semantics(
      label: [?starText, progress].join('. '),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.star_rounded, color: AppColors.yellow),
              const SizedBox(width: 6),
              // Flexible so large text scales wrap instead of overflowing.
              Flexible(
                // A node of its own: the changing progress next to it would
                // make a screen reader repeat the celebration.
                child: Semantics(
                  container: celebration != null,
                  liveRegion: celebration != null,
                  // The outer label already speaks the star count.
                  child: ExcludeSemantics(
                    excluding: celebration == null,
                    child: StableText(
                      text: celebration ?? starText ?? '',
                      variants: [
                        for (final pet in PetKind.values)
                          PetTexts(pet, l10n).levelUp(999),
                        l10n.starsJustEarned,
                        ?starText,
                        // Longest realistic texts: no stars yet with a
                        // 3-digit wallet, the widest session count with it,
                        // and the wallet alone, so starting or stopping
                        // never jumps.
                        l10n.starsWithTotal(0, 999),
                        l10n.starsWithTotal(data.stars, 999),
                        l10n.starsInShop(999),
                      ],
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // The outer label already speaks the percentage.
          ExcludeSemantics(
            child: LinearProgressIndicator(value: data.starProgress),
          ),
          const SizedBox(height: 4),
          Text(
            data.quickStarMode ? l10n.starsHintQuickTest : l10n.starsHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _StatusHeadline extends StatelessWidget {
  const _StatusHeadline({required this.data});

  final MonitorViewData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = data.zone == null ? null : ZonePalette.of(data.zone!);
    final isError = data.phase == MonitorPhase.error;
    return Row(
      children: [
        Icon(
          style?.icon ?? _phaseIcon(),
          color: style?.color ?? ZonePalette.colorOf(data.zone),
          size: 34,
        ),
        const SizedBox(width: 12),
        Expanded(
          // Announced only for an error: monitoring and the alarm have stopped.
          // Announcing every zone change would talk into the lesson.
          child: Semantics(
            container: isError,
            liveRegion: isError,
            child: StableText(
              text: _status(l10n),
              variants: [
                l10n.statusIdle,
                l10n.statusStarting,
                l10n.statusStopping,
                for (final pet in PetKind.values) ...[
                  PetTexts(pet, l10n).statusSleeping,
                  PetTexts(pet, l10n).statusWaking,
                ],
                l10n.statusGreen,
                l10n.statusYellow,
                l10n.statusRed,
                l10n.statusError,
                ..._errorTitles(l10n),
              ],
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ),
      ],
    );
  }

  IconData _phaseIcon() => switch (data.phase) {
    MonitorPhase.starting ||
    MonitorPhase.stopping => Icons.hourglass_top_rounded,
    MonitorPhase.error => Icons.error_outline_rounded,
    MonitorPhase.sleeping => Icons.bedtime_rounded,
    MonitorPhase.idle || MonitorPhase.measuring => Icons.pets_rounded,
  };

  String _status(AppLocalizations l10n) => switch (data.phase) {
    MonitorPhase.idle => l10n.statusIdle,
    MonitorPhase.starting =>
      data.waking ? PetTexts(data.pet, l10n).statusWaking : l10n.statusStarting,
    MonitorPhase.stopping => l10n.statusStopping,
    MonitorPhase.sleeping => PetTexts(data.pet, l10n).statusSleeping,
    MonitorPhase.error => _errorTitle(l10n, data.error),
    MonitorPhase.measuring => switch (data.zone) {
      null => l10n.statusStarting,
      Zone.green => l10n.statusGreen,
      Zone.yellow => l10n.statusYellow,
      Zone.red => l10n.statusRed,
    },
  };
}

/// Headline of an error: names the cause, so the teacher sees at a glance
/// what to fix; the body below explains how.
String _errorTitle(AppLocalizations l10n, MonitorErrorKind? error) =>
    switch (error) {
      MonitorErrorKind.permissionDenied => l10n.errorPermissionDeniedTitle,
      MonitorErrorKind.permanentlyDenied => l10n.errorPermanentlyDeniedTitle,
      MonitorErrorKind.microphoneBusy => l10n.errorMicrophoneBusyTitle,
      MonitorErrorKind.recordingAborted => l10n.errorRecordingAbortedTitle,
      MonitorErrorKind.noReadings => l10n.errorNoReadingsTitle,
      MonitorErrorKind.unavailable => l10n.errorUnavailableTitle,
      null => l10n.statusError,
    };

/// Every error headline, so the reserved headline height covers them all.
Iterable<String> _errorTitles(AppLocalizations l10n) =>
    MonitorErrorKind.values.map((error) => _errorTitle(l10n, error));

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.error});

  final MonitorErrorKind? error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final message = switch (error) {
      MonitorErrorKind.permissionDenied => l10n.errorPermissionDeniedBody,
      MonitorErrorKind.permanentlyDenied => l10n.errorPermanentlyDeniedBody,
      MonitorErrorKind.microphoneBusy => l10n.errorMicrophoneBusyBody,
      MonitorErrorKind.recordingAborted => l10n.errorRecordingAbortedBody,
      MonitorErrorKind.noReadings => l10n.errorNoReadingsBody,
      MonitorErrorKind.unavailable || null => l10n.errorUnavailableBody,
    };
    return Text(message, style: Theme.of(context).textTheme.bodyMedium);
  }
}
