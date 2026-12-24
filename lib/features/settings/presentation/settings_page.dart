// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/notice.dart';
import '../../../shared/widgets/glow_panel.dart';
import '../../../shared/widgets/night_sky_background.dart';
import '../../monitor/domain/calibration.dart';
import '../../monitor/domain/thresholds.dart';
import '../application/language_controller.dart';
import '../domain/app_language.dart';
import '../domain/app_settings.dart';

/// Outcome of the teacher's star reset, reported to the settings page.
enum StarResetResult {
  /// Cleared and stored.
  done,

  /// The stored stars could not be loaded, so nothing was changed.
  loadFailed,

  /// Cleared on screen, but writing to storage failed (retried later).
  saveFailed,
}

/// Sliders move only by dragging. By default a slider jumps to the finger as
/// soon as it is touched, even if the touch then scrolls the page; scrolling
/// down to Save would silently change a limit again (issue #21).
const SliderInteraction _sliderInteraction = SliderInteraction.slideOnly;

/// Editable settings page.
///
/// Save awaits application-layer persistence and closes only after success.
/// Cancel always discards the independent draft.
class SettingsPage extends StatefulWidget {
  /// Creates the page with an independent editable draft.
  const SettingsPage({
    required this.initialSettings,
    required this.onSave,
    this.onResetStars,
    this.languageController,
    this.initialLoadFailed = false,
    this.onRetryLoad,
    super.key,
  });

  /// Settings copied into the draft when the page opens.
  final AppSettings initialSettings;

  /// Validates and persists the draft, returning whether it was saved.
  final Future<bool> Function(AppSettings settings) onSave;

  /// Teacher reset of stars and shop items; completes with the outcome after
  /// the change has been stored. The section is hidden when null.
  ///
  /// Deliberately outside the Save/Cancel draft: it acts immediately on
  /// another store, so Cancel could not undo it.
  final Future<StarResetResult> Function()? onResetStars;

  /// Live UI language. The section is hidden when null.
  ///
  /// Also outside the draft: the app switches language the moment one is
  /// picked, so the teacher sees the result before deciding anything else.
  final LanguageController? languageController;

  /// Whether the stored settings could not be safely loaded.
  final bool initialLoadFailed;

  /// Reloads stored settings, or returns null if they remain unavailable.
  final Future<AppSettings?> Function()? onRetryLoad;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  /// What is stored; the draft differs from it while edits are unsaved.
  late AppSettings _stored = widget.initialSettings;
  late AppSettings _draft = _stored;
  final GlobalKey _saveErrorKey = GlobalKey();
  bool _defaultsApplied = false;
  bool _isSaving = false;
  bool _saveFailed = false;
  late bool _loadFailed = widget.initialLoadFailed;
  bool _retrying = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_isSaving && !_retrying && _draft == _stored,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSaving && !_retrying) unawaited(_askToSave());
      },
      child: NightSkyBackground(
        child: Scaffold(
          appBar: AppBar(title: Text(l10n.settingsTitle)),
          body: SafeArea(
            top: false,
            child: AbsorbPointer(
              absorbing: _isSaving,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_loadFailed) ...[
                          _loadError(l10n),
                          const SizedBox(height: 16),
                        ],
                        // Stored on its own, so it works without the rest.
                        if (widget.languageController case final language?) ...[
                          _LanguageSection(controller: language),
                          const SizedBox(height: 16),
                        ],
                        if (!_loadFailed) ...[
                          _thresholdsSection(l10n),
                          const SizedBox(height: 16),
                          _calibrationSection(l10n),
                          const SizedBox(height: 16),
                          _alarmSection(l10n),
                          const SizedBox(height: 16),
                          _starTestSection(l10n),
                          if (widget.onResetStars != null) ...[
                            const SizedBox(height: 16),
                            _StarResetSection(onReset: widget.onResetStars!),
                          ],
                          const SizedBox(height: 20),
                          if (_defaultsApplied) _defaultsHint(l10n),
                          if (_saveFailed) _saveError(l10n),
                          _actions(l10n),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _loadError(AppLocalizations l10n) => Semantics(
    liveRegion: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.settingsLoadError),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _retrying || widget.onRetryLoad == null
              ? null
              : _retryLoad,
          icon: const Icon(Icons.refresh_rounded),
          label: Text(l10n.settingsRetryLoad),
        ),
        TextButton(
          onPressed: _retrying ? null : () => Navigator.pop(context),
          child: Text(l10n.settingsCancel),
        ),
      ],
    ),
  );

  Future<void> _retryLoad() async {
    setState(() => _retrying = true);
    final settings = await widget.onRetryLoad!();
    if (!mounted) return;
    setState(() {
      _retrying = false;
      if (settings != null) {
        _stored = settings;
        _draft = settings;
        _loadFailed = false;
      }
    });
  }

  Widget _thresholdsSection(AppLocalizations l10n) => _SettingsSection(
    title: l10n.settingsThresholdsHeading,
    icon: Icons.traffic_rounded,
    color: AppColors.yellow,
    children: [
      // Yellow must stay below red and red above yellow, so each limit
      // reaches one step less than the scale at its far end.
      _ThresholdControl(
        name: l10n.settingsYellowLabel,
        value: _draft.thresholds.yellowDb,
        min: Thresholds.minDb,
        max: Thresholds.maxDb - 1,
        color: AppColors.yellow,
        onChanged: _setYellow,
      ),
      _ThresholdControl(
        name: l10n.settingsRedLabel,
        value: _draft.thresholds.redDb,
        min: Thresholds.minDb + 1,
        max: Thresholds.maxDb,
        color: AppColors.red,
        onChanged: _setRed,
      ),
      Text(l10n.settingsThresholdsHint),
    ],
  );

  /// Tells why a limit above the highest level never takes effect; null while
  /// both can be reached. It only informs, so such limits can still be saved.
  ///
  /// It stands below every slider that can trigger it, so none of them moves
  /// under the finger, and it is no live region: its number changes with each
  /// step of the correction and would be spoken every time.
  Widget? _unreachableHint(AppLocalizations l10n) {
    final highest = Calibration(correctionDb: _draft.calibrationCorrectionDb)
        .highestReachableDb;
    // Red is always the higher of the two limits.
    if (_draft.thresholds.redDb <= highest) return null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.yellow),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.settingsLimitUnreachable(highest.round()))),
        ],
      ),
    );
  }

  Widget _calibrationSection(AppLocalizations l10n) {
    final value = _draft.calibrationCorrectionDb;
    return _SettingsSection(
      title: l10n.settingsCalibrationHeading,
      icon: Icons.tune_rounded,
      color: AppColors.lavender,
      children: [
        // Wraps at large text, where the name does not fit beside the buttons.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.settingsCalibrationLabel,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            _StepButtons(
              name: l10n.settingsCalibrationLabel,
              value: value,
              valueText: _signedDb(l10n, value),
              min: AppSettings.minCalibrationDb,
              max: AppSettings.maxCalibrationDb,
              color: AppColors.lavender,
              onChanged: _setCalibration,
            ),
          ],
        ),
        _calibrationSlider(l10n, value),
        ?_unreachableHint(l10n),
        Text(l10n.settingsCalibrationExplanation),
      ],
    );
  }

  // Merged so screen readers announce name and dB value as one slider.
  Widget _calibrationSlider(AppLocalizations l10n, int value) => MergeSemantics(
    child: Semantics(
      label: l10n.settingsCalibrationLabel,
      child: Slider(
        value: value.toDouble(),
        min: AppSettings.minCalibrationDb.toDouble(),
        max: AppSettings.maxCalibrationDb.toDouble(),
        divisions: AppSettings.maxCalibrationDb - AppSettings.minCalibrationDb,
        allowedInteraction: _sliderInteraction,
        label: _signedDb(l10n, value),
        semanticFormatterCallback: (next) => _signedDb(l10n, next.round()),
        onChanged: (next) => _setCalibration(next.round()),
      ),
    ),
  );

  static String _signedDb(AppLocalizations l10n, int value) =>
      l10n.settingsCalibrationValue(value > 0 ? '+$value' : '$value');

  Widget _alarmSection(AppLocalizations l10n) => _SettingsSection(
    title: l10n.settingsAlarmHeading,
    icon: Icons.notifications_active_rounded,
    color: AppColors.green,
    children: [
      _AlarmDelayControl(
        value: _draft.alarmDelaySeconds,
        onChanged: (value) =>
            _update(_draft.copyWith(alarmDelaySeconds: value)),
      ),
      Text(
        l10n.settingsAlarmDelayRule(
          _draft.alarmDelaySeconds,
          AppSettings.minAlarmDelaySeconds,
          AppSettings.maxAlarmDelaySeconds,
          AppSettings.defaultAlarmDelaySeconds,
        ),
      ),
      const SizedBox(height: 8),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.settingsAlarmSound),
        subtitle: Text(l10n.settingsAlarmSoundHint),
        value: _draft.alarmSoundEnabled,
        onChanged: (value) =>
            _update(_draft.copyWith(alarmSoundEnabled: value)),
      ),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.settingsVibration),
        subtitle: Text(l10n.settingsVibrationHint),
        value: _draft.vibrationEnabled,
        onChanged: (value) => _update(_draft.copyWith(vibrationEnabled: value)),
      ),
    ],
  );

  Widget _starTestSection(AppLocalizations l10n) => _SettingsSection(
    title: l10n.settingsStarTestHeading,
    icon: Icons.science_outlined,
    color: AppColors.yellow,
    children: [
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.settingsStarTestMode),
        subtitle: Text(l10n.settingsStarTestModeHint),
        value: _draft.quickStarModeEnabled,
        onChanged: (value) =>
            _update(_draft.copyWith(quickStarModeEnabled: value)),
      ),
    ],
  );

  Widget _defaultsHint(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(l10n.settingsDefaultsApplied, textAlign: TextAlign.center),
  );

  Widget _saveError(AppLocalizations l10n) => Semantics(
    key: _saveErrorKey,
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        l10n.settingsSaveError,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.red),
      ),
    ),
  );

  Widget _actions(AppLocalizations l10n) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 10,
    runSpacing: 10,
    children: [
      TextButton.icon(
        onPressed: _isSaving ? null : _restoreDefaults,
        icon: const Icon(Icons.restore_rounded),
        label: Text(l10n.settingsDefaults),
      ),
      OutlinedButton(
        onPressed: _isSaving ? null : () => Navigator.pop(context),
        child: Text(l10n.settingsCancel),
      ),
      FilledButton.icon(
        onPressed: _isSaving ? null : _save,
        icon: Icon(_saveFailed ? Icons.refresh_rounded : Icons.save_rounded),
        label: Text(_saveFailed ? l10n.settingsRetrySave : l10n.settingsSave),
      ),
    ],
  );

  void _setYellow(int value) {
    final yellow = value.clamp(Thresholds.minDb, Thresholds.maxDb - 1);
    final red = yellow >= _draft.thresholds.redDb
        ? yellow + 1
        : _draft.thresholds.redDb;
    _update(
      _draft.copyWith(
        thresholds: Thresholds(yellowDb: yellow, redDb: red),
      ),
    );
  }

  void _setRed(int value) {
    final red = value.clamp(Thresholds.minDb + 1, Thresholds.maxDb);
    final yellow = red <= _draft.thresholds.yellowDb
        ? red - 1
        : _draft.thresholds.yellowDb;
    _update(
      _draft.copyWith(
        thresholds: Thresholds(yellowDb: yellow, redDb: red),
      ),
    );
  }

  void _setCalibration(int value) =>
      _update(_draft.copyWith(calibrationCorrectionDb: value));

  void _restoreDefaults() {
    setState(() {
      _draft = AppSettings.defaults;
      _defaultsApplied = true;
      _saveFailed = false;
    });
  }

  void _update(AppSettings settings) {
    setState(() {
      _draft = settings;
      _defaultsApplied = false;
      _saveFailed = false;
    });
  }

  /// Leaving with the back arrow must not drop edits silently: the Save
  /// button is below the fold on a phone. Cancel stays an explicit discard.
  Future<void> _askToSave() async {
    final l10n = AppLocalizations.of(context);
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.settingsUnsavedTitle),
        content: Text(l10n.settingsUnsavedBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.settingsUnsavedDiscard),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.settingsSave),
          ),
        ],
      ),
    );
    // Null: dismissed, so the user goes on editing.
    if (!mounted || save == null) return;
    if (!save) {
      Navigator.pop(context);
      return;
    }
    await _save();
    // The question was answered at the top of the page; show why it stays.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final error = _saveErrorKey.currentContext;
      if (error != null) unawaited(Scrollable.ensureVisible(error));
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
      _saveFailed = false;
    });
    var saved = false;
    try {
      saved = await widget.onSave(_draft);
    } on Exception {
      saved = false;
    }
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, _draft);
      return;
    }
    setState(() {
      _isSaving = false;
      _saveFailed = true;
    });
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.icon,
    required this.color,
    required this.children,
  });

  final String title;
  final IconData icon;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GlowPanel(
    color: color,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );
}

/// Language choice, applied and stored at once (outside the draft).
class _LanguageSection extends StatelessWidget {
  const _LanguageSection({required this.controller});

  final LanguageController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SettingsSection(
      title: l10n.settingsLanguageHeading,
      icon: Icons.translate_rounded,
      color: AppColors.tear,
      children: [
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) => RadioGroup<AppLanguage>(
            groupValue: controller.language,
            onChanged: (language) => _select(context, language!),
            child: Column(
              children: [
                for (final language in AppLanguage.values)
                  RadioListTile<AppLanguage>(
                    contentPadding: EdgeInsets.zero,
                    value: language,
                    title: Text(_name(l10n, language)),
                  ),
              ],
            ),
          ),
        ),
        Text(l10n.settingsLanguageHint),
      ],
    );
  }

  Future<void> _select(BuildContext context, AppLanguage language) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await controller.select(language)) return;
    // The write can fail before the next frame has rebuilt this context in
    // the new language, so the notice takes the chosen language's texts.
    final l10n = lookupAppLocalizations(Locale(language.code));
    showNotice(messenger, l10n.settingsLanguageSaveFailed);
  }

  /// Every language is listed under its own name, so someone who cannot
  /// read the current language still finds theirs.
  static String _name(AppLocalizations l10n, AppLanguage language) =>
      switch (language) {
        AppLanguage.german => l10n.languageGerman,
        AppLanguage.english => l10n.languageEnglish,
        AppLanguage.croatian => l10n.languageCroatian,
        AppLanguage.chinese => l10n.languageChinese,
      };
}

/// Teacher reset of the star shop, separated from the editable draft.
class _StarResetSection extends StatelessWidget {
  const _StarResetSection({required this.onReset});

  final Future<StarResetResult> Function() onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SettingsSection(
      title: l10n.settingsResetHeading,
      icon: Icons.star_outline_rounded,
      color: AppColors.red,
      children: [
        Text(l10n.settingsResetBody),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => _confirmAndReset(context),
          icon: const Icon(Icons.delete_outline_rounded),
          label: Text(l10n.settingsResetButton),
        ),
      ],
    );
  }

  Future<void> _confirmAndReset(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.settingsResetConfirmTitle),
        content: Text(l10n.settingsResetConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.shopConfirmCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.settingsResetConfirm),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false)) return;
    final result = await onReset();
    showNotice(messenger, switch (result) {
      StarResetResult.done => l10n.settingsResetDone,
      StarResetResult.loadFailed => l10n.settingsResetLoadFailed,
      StarResetResult.saveFailed => l10n.settingsResetSaveFailed,
    });
  }
}

/// One threshold: minus/plus buttons and a 1 dB slider over [min]..[max],
/// the values this limit can really take.
class _ThresholdControl extends StatelessWidget {
  const _ThresholdControl({
    required this.name,
    required this.value,
    required this.min,
    required this.max,
    required this.color,
    required this.onChanged,
  });

  final String name;
  final int value;
  final int min;
  final int max;
  final Color color;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(name, style: Theme.of(context).textTheme.titleMedium),
            ),
            _StepButtons(
              name: name,
              value: value,
              valueText: l10n.settingsDbValue(value),
              min: min,
              max: max,
              color: color,
              onChanged: onChanged,
            ),
          ],
        ),
        _slider(l10n),
      ],
    );
  }

  // Merged so screen readers announce the limit's name with its dB value
  // instead of an unnamed percentage.
  Widget _slider(AppLocalizations l10n) => MergeSemantics(
    child: Semantics(
      label: name,
      child: Slider(
        value: value.toDouble(),
        min: min.toDouble(),
        max: max.toDouble(),
        divisions: max - min,
        activeColor: color,
        allowedInteraction: _sliderInteraction,
        label: l10n.settingsDbValue(value),
        semanticFormatterCallback: (next) => l10n.settingsDbValue(next.round()),
        onChanged: (next) => onChanged(next.round()),
      ),
    ),
  );
}

/// Minus and plus buttons around a dB value, disabled at [min] and [max].
class _StepButtons extends StatelessWidget {
  const _StepButtons({
    required this.name,
    required this.value,
    required this.valueText,
    required this.min,
    required this.max,
    required this.color,
    required this.onChanged,
  });

  final String name;
  final int value;
  final String valueText;
  final int min;
  final int max;
  final Color color;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: value <= min ? null : () => onChanged(value - 1),
          tooltip: l10n.settingsDecrease(name),
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(
          width: 72,
          child: Text(
            valueText,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: color),
          ),
        ),
        IconButton(
          onPressed: value >= max ? null : () => onChanged(value + 1),
          tooltip: l10n.settingsIncrease(name),
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}

/// Alarm delay stepper: minus/plus buttons around a 1 s slider.
///
/// Unlike the threshold rows the value sits above the slider in a [Wrap],
/// because "60 Sekunden" is too wide for a fixed slot next to the buttons at
/// large text scales.
class _AlarmDelayControl extends StatelessWidget {
  const _AlarmDelayControl({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final valueText = l10n.settingsSecondsValue(value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l10n.settingsAlarmDelayLabel, style: textTheme.titleMedium),
            Text(
              valueText,
              style: textTheme.titleMedium?.copyWith(color: AppColors.green),
            ),
          ],
        ),
        Row(
          children: [
            IconButton(
              onPressed: value <= AppSettings.minAlarmDelaySeconds
                  ? null
                  : () => onChanged(value - 1),
              tooltip: l10n.settingsAlarmDelayDecrease,
              icon: const Icon(Icons.remove_rounded),
            ),
            Expanded(child: _slider(l10n, valueText)),
            IconButton(
              onPressed: value >= AppSettings.maxAlarmDelaySeconds
                  ? null
                  : () => onChanged(value + 1),
              tooltip: l10n.settingsAlarmDelayIncrease,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ],
    );
  }

  // Merged so screen readers announce name and value as one slider.
  Widget _slider(AppLocalizations l10n, String valueText) => MergeSemantics(
    child: Semantics(
      label: l10n.settingsAlarmDelayLabel,
      child: Slider(
        value: value.toDouble(),
        min: AppSettings.minAlarmDelaySeconds.toDouble(),
        max: AppSettings.maxAlarmDelaySeconds.toDouble(),
        divisions:
            AppSettings.maxAlarmDelaySeconds - AppSettings.minAlarmDelaySeconds,
        activeColor: AppColors.green,
        allowedInteraction: _sliderInteraction,
        label: valueText,
        semanticFormatterCallback: (next) =>
            l10n.settingsSecondsValue(next.round()),
        onChanged: (next) => onChanged(next.round()),
      ),
    ),
  );
}
