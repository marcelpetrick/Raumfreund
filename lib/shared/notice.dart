// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:material_ui/material_ui.dart';

/// Shows [text] as a short notice and replaces every earlier one.
///
/// The messenger belongs to the whole app, so queued notices would follow the
/// user to other pages. Hiding only the visible one is not enough: notices
/// that arrive during its exit animation would still line up behind it.
void showNotice(ScaffoldMessengerState messenger, String text) => messenger
  ..clearSnackBars()
  ..showSnackBar(SnackBar(content: Text(text)));
