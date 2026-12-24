// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/about/domain/app_info.dart';
import 'package:raumfreund/features/about/presentation/about_page.dart';

import '../../../shared/widgets/test_app.dart';

void main() {
  testWidgets('shows privacy, build and project information', (tester) async {
    await pumpTestApp(
      tester,
      const AboutPage(
        info: AppInfo(
          versionName: '1.2.3',
          buildNumber: 42,
          gitCommit: 'abc1234',
        ),
      ),
      scaffold: false,
    );
    expect(find.text(l10nDe.aboutTitle), findsOneWidget);
    expect(find.text('1.2.3'), findsOneWidget);
    expect(find.text(l10nDe.aboutBuildValue(42, 'abc1234')), findsOneWidget);
    expect(find.text('Marcel Petrick'), findsOneWidget);
    expect(find.text('mail@marcelpetrick.it'), findsOneWidget);
    expect(find.text('github.com/marcelpetrick/Raumfreund'), findsOneWidget);
    expect(find.text(l10nDe.aboutPrivacyBody), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(l10nDe.aboutMeasurementBody),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(l10nDe.aboutMeasurementBody), findsOneWidget);
  });

  _screenReaderTests();

  testWidgets('opens the Flutter licence page', (tester) async {
    await pumpTestApp(
      tester,
      const AboutPage(
        info: AppInfo(versionName: '1.0.0', buildNumber: 1, gitCommit: 'dev'),
      ),
      scaffold: false,
    );
    await tester.scrollUntilVisible(
      find.text(l10nDe.aboutLicensesButton),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text(l10nDe.aboutLicensesButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10nDe.aboutLicensesButton));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    expect(find.text('Raumfreund'), findsWidgets);
    expect(find.text('1.0.0'), findsOneWidget);
  });
}

void _screenReaderTests() {
  testWidgets('screen readers get headings and named values', (tester) async {
    final handle = tester.ensureSemantics();
    for (final scale in [1.0, 2.0]) {
      setScreenSize(tester, const Size(400, 4000));
      await tester.pumpWidget(
        testApp(
          const AboutPage(
            info: AppInfo(
              versionName: '1.2.3',
              buildNumber: 42,
              gitCommit: 'a',
            ),
          ),
          scaffold: false,
          textScale: scale,
        ),
      );
      await tester.pump();
      for (final (label, value) in [
        (l10nDe.aboutVersion, '1.2.3'),
        (l10nDe.aboutAuthor, 'Marcel Petrick'),
        (l10nDe.aboutLicense, l10nDe.aboutLicenseValue),
      ]) {
        expect(
          tester.getSemantics(find.text(label)),
          isSemantics(label: label, value: value),
          reason: '$label at $scale',
        );
      }
      for (final heading in [
        l10nDe.aboutPrivacyHeading,
        l10nDe.aboutMeasurementHeading,
      ]) {
        expect(
          tester.getSemantics(find.text(heading)),
          isSemantics(label: heading, isHeader: true),
        );
      }
      expect(
        tester.getSemantics(find.text(l10nDe.aboutPrivacyBody)),
        isSemantics(label: l10nDe.aboutPrivacyBody, isHeader: false),
      );
      expect(
        tester.semantics.simulatedAccessibilityTraversal().map(
          (node) => node.getSemanticsData().label,
        ),
        containsAllInOrder([
          l10nDe.appTitle,
          l10nDe.aboutTagline,
          l10nDe.aboutVersion,
          l10nDe.aboutLicense,
          l10nDe.aboutPrivacyHeading,
          l10nDe.aboutPrivacyBody,
          l10nDe.aboutMeasurementHeading,
          l10nDe.aboutMeasurementBody,
          l10nDe.aboutLicensesButton,
        ]),
        reason: 'reading order at $scale',
      );
    }
    handle.dispose();
  });
}
