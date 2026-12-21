// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/glow.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../shop/domain/kitty_accessory.dart';
import '../../../shop/domain/pet_kind.dart';
import '../../../shop/domain/seasonal_item.dart';
import '../winter/seasonal_item_names.dart';
import 'kitty_accessories.dart';
import 'kitty_mood.dart';
import 'kitty_painter.dart';

export 'kitty_mood.dart';

/// Mia, the kitty that shows how the room feels.
///
/// Pure presentation: the caller decides [mood] and [walkedAway] (see the
/// mood mapping of the monitor). When [walkedAway] turns true she first
/// whimpers (scared mood) and then runs off; when it turns false she walks
/// back calmly. When [mood] leaves [KittyMood.sleeping] while [wakeUp] is
/// set she wakes up (still asleep for a moment, then yawn, blink, stretch)
/// before showing the new mood; otherwise she only crossfades. With
/// [reduceMotion]
/// there is no walking, no waking up and no looping animation – changes
/// only crossfade.
class KittyCharacter extends StatefulWidget {
  /// Creates Mia.
  const KittyCharacter({
    required this.mood,
    this.walkedAway = false,
    this.reduceMotion = false,
    this.accessories = const <KittyAccessory>{},
    this.seasonal = const <SeasonalItem>{},
    this.wakeUp = false,
    super.key,
  });

  /// Current mood.
  final KittyMood mood;

  /// Whether Mia has left her stage because it was too loud for too long.
  final bool walkedAway;

  /// Disables walking and looping animations.
  final bool reduceMotion;

  /// Equipped shop items, drawn on or next to Mia.
  final Set<KittyAccessory> accessories;

  /// Winter items Mia wears or plays with.
  final Set<SeasonalItem> seasonal;

  /// Whether leaving [KittyMood.sleeping] plays the wake-up: true when the
  /// paused measurement runs again, false when it failed or was stopped.
  final bool wakeUp;

  /// Duration of the idle loop (blink, tail, purr, trembling).
  static const Duration loopDuration = Duration(seconds: 4);

  /// Duration of the scared run off the stage.
  static const Duration runDuration = Duration(milliseconds: 1400);

  /// Duration of the calm walk back onto the stage.
  static const Duration walkDuration = Duration(milliseconds: 2400);

  /// Duration of waking up from sleep, including [kKittyWakeLead].
  static const Duration wakeDuration = Duration(milliseconds: 2200);

  /// Duration of crossfades.
  static const Duration fadeDuration = Duration(milliseconds: 350);

  @override
  State<KittyCharacter> createState() => _KittyCharacterState();
}

class _KittyCharacterState extends State<KittyCharacter>
    with TickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: KittyCharacter.loopDuration,
  );
  late final AnimationController _walk = AnimationController(
    vsync: this,
    duration: KittyCharacter.walkDuration,
    value: widget.walkedAway ? 1 : 0,
  );
  late final AnimationController _wake = AnimationController(
    vsync: this,
    duration: KittyCharacter.wakeDuration,
  );

  @override
  void initState() {
    super.initState();
    _syncLoop();
  }

  @override
  void didUpdateWidget(KittyCharacter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotion != widget.reduceMotion) _syncLoop();
    _syncWake(oldWidget.mood);
    if (oldWidget.walkedAway != widget.walkedAway ||
        oldWidget.reduceMotion != widget.reduceMotion) {
      final target = widget.walkedAway ? 1.0 : 0.0;
      if (widget.reduceMotion) {
        _walk.value = target;
      } else {
        // The returned future completes when the walk ends; nothing waits.
        _walk
            .animateTo(
              target,
              duration: widget.walkedAway
                  ? KittyCharacter.runDuration
                  : KittyCharacter.walkDuration,
            )
            .ignore();
      }
    }
  }

  /// Starts waking up when the mood leaves sleep; stops it when she falls
  /// asleep again, runs away or motion is reduced.
  void _syncWake(KittyMood oldMood) {
    final asleep = widget.mood == KittyMood.sleeping;
    if (asleep || widget.reduceMotion || widget.walkedAway) {
      _wake
        ..stop()
        ..value = 0;
    } else if (oldMood == KittyMood.sleeping && widget.wakeUp) {
      // The returned future completes when she is awake; nothing waits.
      _wake.forward(from: 0).ignore();
    }
  }

  /// Wake-up progress while waking, otherwise null.
  double? get _wakeProgress => _wake.isAnimating ? _wake.value : null;

  void _syncLoop() {
    if (widget.reduceMotion) {
      _loop
        ..stop()
        ..value = 0;
    } else {
      _loop.repeat().ignore();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _walk.dispose();
    _wake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = widget.walkedAway
        ? l10n.kittyAwaySign
        : widget.mood.describe(l10n);
    return Semantics(
      label: _withAccessories(l10n, label),
      image: true,
      container: true,
      child: ExcludeSemantics(
        child: ClipRect(
          child: widget.reduceMotion
              ? _buildStatic(l10n)
              : _buildAnimated(l10n),
        ),
      ),
    );
  }

  /// Appends the visible items, in catalog order, to the screen-reader
  /// label. Only the toys stay behind while Mia is away.
  String _withAccessories(AppLocalizations l10n, String label) {
    final worn = [
      for (final item in KittyAccessory.values)
        if (widget.accessories.contains(item) &&
            !widget.seasonal.any((other) => other.covers(item)) &&
            (!widget.walkedAway || item == KittyAccessory.mouse))
          item.describe(l10n),
      for (final item in SeasonalItem.values)
        if (widget.seasonal.contains(item) &&
            item.pet == PetKind.mia &&
            (!widget.walkedAway || item.slot == SeasonalSlot.toy))
          item.describe(l10n),
    ];
    if (worn.isEmpty) return label;
    return '$label. ${l10n.kittyWearing(worn.join(', '))}';
  }

  Widget _buildStatic(AppLocalizations l10n) => AnimatedSwitcher(
    duration: KittyCharacter.fadeDuration,
    child: _KittyScene(
      key: ValueKey((widget.mood, widget.walkedAway)),
      mood: widget.mood,
      phase: 0,
      walk: widget.walkedAway ? 1 : 0,
      running: false,
      accessories: widget.accessories,
      seasonal: widget.seasonal,
      signText: l10n.kittyAwaySign,
    ),
  );

  Widget _buildAnimated(AppLocalizations l10n) {
    // Captured, so the outgoing scene keeps its own mood while it fades out.
    final mood = widget.mood;
    return AnimatedSwitcher(
      duration: KittyCharacter.fadeDuration,
      child: AnimatedBuilder(
        key: ValueKey(mood),
        animation: Listenable.merge([_loop, _walk, _wake]),
        builder: (context, _) => _KittyScene(
          mood: mood,
          phase: _loop.value,
          walk: Curves.easeInOut.transform(_walk.value),
          running: widget.walkedAway,
          accessories: widget.accessories,
          seasonal: widget.seasonal,
          signText: l10n.kittyAwaySign,
          wake: _wakeProgress,
        ),
      ),
    );
  }
}

/// Mia's stage at one animation frame plus the "gone" sign.
class _KittyScene extends StatelessWidget {
  const _KittyScene({
    required this.mood,
    required this.phase,
    required this.walk,
    required this.running,
    required this.accessories,
    required this.seasonal,
    required this.signText,
    this.wake,
    super.key,
  });

  final KittyMood mood;
  final double phase;
  final double walk;
  final bool running;
  final Set<KittyAccessory> accessories;
  final Set<SeasonalItem> seasonal;
  final String signText;
  final double? wake;

  @override
  Widget build(BuildContext context) {
    // The sign fades in during the last part of the walk.
    final signOpacity = ((walk - 0.6) / 0.4).clamp(0.0, 1.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: KittyPainter(
            mood: mood,
            phase: phase,
            walk: walk,
            running: running,
            accessories: accessories,
            seasonal: seasonal,
            wake: wake,
          ),
        ),
        if (signOpacity > 0)
          Align(
            alignment: const Alignment(0, -0.1),
            child: Opacity(
              opacity: signOpacity,
              child: AwaySign(text: signText),
            ),
          ),
      ],
    );
  }
}

/// Small glowing sign that tells why Mia is gone.
class AwaySign extends StatelessWidget {
  /// Creates the sign.
  const AwaySign({required this.text, super.key});

  /// Text on the sign.
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.red, width: 2),
      boxShadow: Glow.shadows(AppColors.red, strength: 0.6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.pets_rounded, color: AppColors.red),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ],
    ),
  );
}
