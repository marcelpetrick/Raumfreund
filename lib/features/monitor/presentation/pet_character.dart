// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:material_ui/material_ui.dart';

import 'kitty/kitty_character.dart' show AwaySign, KittyCharacter;
import 'kitty/kitty_mood.dart';

/// One animation frame of a companion, handed to its painter.
typedef PetFrame = ({
  KittyMood mood,
  double phase,
  double walk,
  bool running,
  double? wake,
  double? danceProgress,
});

/// Animates a companion with Mia's timing: idle loop, running away, walking
/// back and waking up. [painter] draws the animal, so every companion reacts
/// to the room in the same way.
class PetCharacter extends StatefulWidget {
  /// Creates an animated companion.
  const PetCharacter({
    required this.mood,
    required this.semanticLabel,
    required this.awayLabel,
    required this.painter,
    this.walkedAway = false,
    this.reduceMotion = false,
    this.wakeUp = false,
    this.danceProgress,
    super.key,
  });

  /// Current room mood.
  final KittyMood mood;

  /// Complete screen-reader text, including visible items.
  final String semanticLabel;

  /// Text of the sign shown while the companion is away.
  final String awayLabel;

  /// Creates the painter of one frame.
  final CustomPainter Function(PetFrame frame) painter;

  /// Whether the companion has left because the room was too loud.
  final bool walkedAway;

  /// Whether animation is disabled for accessibility.
  final bool reduceMotion;

  /// Whether leaving sleep animates waking up.
  final bool wakeUp;

  /// Optional shop dance progress from zero to one.
  final double? danceProgress;

  @override
  State<PetCharacter> createState() => _PetCharacterState();
}

class _PetCharacterState extends State<PetCharacter>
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
    // A late-mounted pet may already be away; do not animate from the stage.
    _walk.value = widget.walkedAway ? 1 : 0;
    _syncLoop();
  }

  @override
  void didUpdateWidget(PetCharacter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotion != widget.reduceMotion) _syncLoop();
    _syncWake(oldWidget.mood);
    if (oldWidget.walkedAway != widget.walkedAway ||
        oldWidget.reduceMotion != widget.reduceMotion) {
      final target = widget.walkedAway ? 1.0 : 0.0;
      if (widget.reduceMotion) {
        _walk.value = target;
      } else {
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

  void _syncWake(KittyMood oldMood) {
    if (widget.mood == KittyMood.sleeping ||
        widget.reduceMotion ||
        widget.walkedAway) {
      _wake
        ..stop()
        ..value = 0;
    } else if (oldMood == KittyMood.sleeping && widget.wakeUp) {
      _wake.forward(from: 0).ignore();
    }
  }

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
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    image: true,
    container: true,
    child: ExcludeSemantics(
      child: ClipRect(
        child: widget.reduceMotion ? _staticScene() : _animatedScene(),
      ),
    ),
  );

  Widget _staticScene() => AnimatedSwitcher(
    duration: KittyCharacter.fadeDuration,
    child: _PetScene(
      key: ValueKey((widget.mood, widget.walkedAway)),
      mood: widget.mood,
      phase: 0,
      walk: widget.walkedAway ? 1 : 0,
      running: false,
      painter: widget.painter,
      awayLabel: widget.awayLabel,
    ),
  );

  Widget _animatedScene() {
    final mood = widget.mood;
    return AnimatedSwitcher(
      duration: KittyCharacter.fadeDuration,
      child: AnimatedBuilder(
        key: ValueKey(mood),
        animation: Listenable.merge([_loop, _walk, _wake]),
        builder: (context, _) => _PetScene(
          mood: mood,
          phase: _loop.value,
          walk: Curves.easeInOut.transform(_walk.value),
          running: widget.walkedAway,
          painter: widget.painter,
          awayLabel: widget.awayLabel,
          wake: _wake.isAnimating ? _wake.value : null,
          danceProgress:
              widget.walkedAway ||
                  mood == KittyMood.sleeping ||
                  _wake.isAnimating
              ? null
              : widget.danceProgress,
        ),
      ),
    );
  }
}

class _PetScene extends StatelessWidget {
  const _PetScene({
    required this.mood,
    required this.phase,
    required this.walk,
    required this.running,
    required this.painter,
    required this.awayLabel,
    this.wake,
    this.danceProgress,
    super.key,
  });

  final KittyMood mood;
  final double phase;
  final double walk;
  final bool running;
  final CustomPainter Function(PetFrame frame) painter;
  final String awayLabel;
  final double? wake;
  final double? danceProgress;

  @override
  Widget build(BuildContext context) {
    final signOpacity = ((walk - 0.6) / 0.4).clamp(0.0, 1.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: painter((
            mood: mood,
            phase: phase,
            walk: walk,
            running: running,
            wake: wake,
            danceProgress: danceProgress,
          )),
        ),
        if (signOpacity > 0)
          Align(
            alignment: const Alignment(0, -0.1),
            child: Opacity(
              opacity: signOpacity,
              child: AwaySign(text: awayLabel),
            ),
          ),
      ],
    );
  }
}
