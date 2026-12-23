// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:math' as math;
import 'dart:ui';

import '../kitty/kitty_painter.dart' show kKittyDesignSize;

// Room around the design box for the hat, animated effects and blurred stage.
// All companions and the winter scene use it, so animal and scenery line up.
const double _padding = 40;

/// Scale from design units to a canvas of [size].
double petStageScale(Size size) => math.min(
  size.width / (kKittyDesignSize.width + 2 * _padding),
  size.height / (kKittyDesignSize.height + 2 * _padding),
);

/// Moves [canvas] into the centred design box of the companions.
void enterPetStage(Canvas canvas, Size size, double scale) => canvas
  ..translate(
    (size.width - kKittyDesignSize.width * scale) / 2,
    (size.height - kKittyDesignSize.height * scale) / 2,
  )
  ..scale(scale);
