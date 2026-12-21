// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

/// The companion selected for the monitor.
enum PetKind {
  /// Mia, the cat available from the start.
  mia,

  /// Flocke, the husky unlocked through earned stars.
  flocke,

  /// The reindeer of the winter edition: free, but selectable only while the
  /// session's season is winter (see `SeasonSnapshot`).
  reindeer,
}
