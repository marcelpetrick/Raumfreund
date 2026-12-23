// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/shared/notice.dart';

void main() {
  late ScaffoldMessengerState messenger;

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    messenger = tester.state(find.byType(ScaffoldMessenger));
  }

  testWidgets('a notice is shown and goes away', (tester) async {
    await pumpPage(tester);
    showNotice(messenger, 'one');
    await tester.pumpAndSettle();
    expect(find.text('one'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('one'), findsNothing);
  });

  testWidgets('a new notice replaces the visible one', (tester) async {
    await pumpPage(tester);
    showNotice(messenger, 'one');
    await tester.pumpAndSettle();
    showNotice(messenger, 'two');
    await tester.pumpAndSettle();
    expect(find.text('one'), findsNothing);
    expect(find.text('two'), findsOneWidget);
  });

  testWidgets('notices during the exit animation do not queue', (tester) async {
    await pumpPage(tester);
    showNotice(messenger, 'first');
    await tester.pumpAndSettle();
    // All within the exit animation of the first notice.
    for (final text in ['second', 'third', 'last']) {
      showNotice(messenger, text);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
    expect(find.text('last'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('an existing queue is dropped', (tester) async {
    await pumpPage(tester);
    for (final text in ['a', 'b', 'c']) {
      messenger.showSnackBar(SnackBar(content: Text(text)));
    }
    await tester.pumpAndSettle();
    showNotice(messenger, 'new');
    await tester.pumpAndSettle();
    expect(find.text('new'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });
}
