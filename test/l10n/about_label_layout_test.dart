// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/about/domain/app_info.dart';
import 'package:raumfreund/features/about/presentation/about_page.dart';
import 'package:raumfreund/features/settings/domain/app_language.dart';
import 'package:raumfreund/l10n/generated/app_localizations.dart';

import '../goldens/golden_fonts.dart';
import '../shared/widgets/test_app.dart';

/// The labels of the About page on a small phone. A break inside a word
/// raises no exception, so the widths are compared. This needs the real
/// Roboto: the box font of the tests is about twice as wide. The font stays
/// loaded for the whole file, hence a file of its own.
void main() {
  setUpAll(loadGoldenFonts);

  for (final language in AppLanguage.values) {
    for (final scale in const [1.0, 1.3, 1.5, 2.0]) {
      testWidgets('about labels fit in ${language.code} at ${scale}x', (
        tester,
      ) async {
        final locale = Locale(language.code);
        await _pumpAbout(tester, locale, scale);
        final tooWide = [
          for (final label in _labels(lookupAppLocalizations(locale)))
            ?_tooWide(tester, label),
        ];
        expect(tooWide, isEmpty);
      });
    }
  }

  for (final (scale, stacked) in const [(1.0, false), (2.0, true)]) {
    testWidgets('value is ${stacked ? 'below' : 'beside'} its label at '
        '${scale}x', (tester) async {
      await _pumpAbout(tester, const Locale('de'), scale);
      final label = tester.getRect(find.text(l10nDe.aboutVersion));
      final value = tester.getRect(find.text(_info.versionName));
      expect(value.top >= label.bottom, stacked);
      expect(value.left >= label.right, !stacked);
    });
  }
}

Future<void> _pumpAbout(
  WidgetTester tester,
  Locale locale,
  double scale,
) async {
  setScreenSize(tester, const Size(360, 780));
  await tester.pumpWidget(
    testApp(
      const AboutPage(info: _info),
      scaffold: false,
      textScale: scale,
      locale: locale,
    ),
  );
  await tester.pump();
  expect(tester.takeException(), isNull);
}

List<String> _labels(AppLocalizations l10n) => [
  l10n.aboutVersion,
  l10n.aboutBuild,
  l10n.aboutAuthor,
  l10n.aboutEmail,
  l10n.aboutProject,
  l10n.aboutLicense,
];

/// Describes [label] when it does not fit on one line, otherwise null.
///
/// Roboto has no Chinese glyphs and would measure placeholders. Chinese
/// characters are one em wide, so their width is calculated.
String? _tooWide(WidgetTester tester, String label) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.text(label), matching: find.byType(RichText)),
  );
  final em = paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
  final needed = _chinese.hasMatch(label)
      ? label.length * em
      : paragraph.getMaxIntrinsicWidth(double.infinity);
  final available = paragraph.constraints.maxWidth;
  return needed <= available
      ? null
      : '$label: ${needed.toStringAsFixed(1)} of $available px';
}

final RegExp _chinese = RegExp(r'^\p{Script=Han}+$', unicode: true);

const AppInfo _info = AppInfo(
  versionName: '0.8.0',
  buildNumber: 87,
  gitCommit: 'abc1234',
);
