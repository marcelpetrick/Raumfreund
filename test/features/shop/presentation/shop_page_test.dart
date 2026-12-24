// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/presentation/husky/husky_character.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_character.dart';
import 'package:raumfreund/features/shop/application/shop_controller.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/season.dart';
import 'package:raumfreund/features/shop/domain/star_wallet.dart';
import 'package:raumfreund/features/shop/presentation/shop_page.dart';

import '../../../fakes/in_memory_shop_repository.dart';
import '../../../shared/widgets/test_app.dart';

Future<ShopController> _pump(
  WidgetTester tester, {
  StarWallet? wallet,
  InMemoryShopRepository? repository,
  double textScale = 1,
  bool load = true,
  bool disableAnimations = true,
}) async {
  final repo = repository ?? InMemoryShopRepository(wallet);
  final controller = ShopController(
    repo,
    season: const SeasonSnapshot(isWinter: false, year: 2026),
  );
  addTearDown(controller.dispose);
  if (load) await controller.load();
  await tester.pumpWidget(
    testApp(
      ShopPage(controller: rt(controller)),
      scaffold: false,
      disableAnimations: disableAnimations,
      textScale: textScale,
    ),
  );
  await tester.pump();
  return controller;
}

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

void _purchaseTests() {
  testWidgets('buying asks first and cancel keeps the stars', (tester) async {
    final shop = await _pump(tester, wallet: StarWallet(balance: 5));
    await tester.ensureVisible(_button(l10nDe.shopBuy).first);
    await tester.pump();
    await tester.tap(_button(l10nDe.shopBuy).first);
    await tester.pumpAndSettle();
    expect(find.text('Schleife für 3 Sterne kaufen?'), findsOneWidget);
    await tester.tap(find.text(l10nDe.shopConfirmCancel));
    await tester.pumpAndSettle();
    expect(shop.wallet.balance, 5);
    expect(shop.wallet.owned, isEmpty);
  });

  testWidgets('confirmed purchase spends stars and offers equipping', (
    tester,
  ) async {
    final shop = await _pump(tester, wallet: StarWallet(balance: 5));
    await tester.ensureVisible(_button(l10nDe.shopBuy).first);
    await tester.pump();
    await tester.tap(_button(l10nDe.shopBuy).first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(l10nDe.shopConfirmBuy),
      ),
    );
    await tester.pumpAndSettle();
    expect(shop.wallet.balance, 2);
    expect(shop.wallet.owned, {KittyAccessory.bow});
    expect(find.text(l10nDe.shopBalance(2)), findsOneWidget);
    expect(find.text(l10nDe.shopOwned), findsOneWidget);
    expect(_button(l10nDe.shopEquip), findsOneWidget);
  });

  testWidgets(
    'not enough stars disables the button and shows what is missing',
    (tester) async {
      final shop = await _pump(tester, wallet: StarWallet(balance: 1));
      final button = tester.widget<ButtonStyleButton>(
        _button(l10nDe.shopMissing(2)),
      );
      expect(button.onPressed, isNull);
      await tester.tap(_button(l10nDe.shopMissing(2)), warnIfMissed: false);
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);
      expect(shop.wallet.balance, 1);
    },
  );
}

void main() {
  testWidgets('Flocke unlocks and can be selected without spending stars', (
    tester,
  ) async {
    final shop = await _pump(tester, wallet: StarWallet(balance: 9));
    await tester.ensureVisible(find.text(l10nDe.shopPetFlocke));
    expect(find.text(l10nDe.shopPetFlockeLocked), findsOneWidget);
    await tester.tap(find.text(l10nDe.shopPetFlocke));
    expect(shop.wallet.selectedPet, PetKind.mia);
    shop.earn(1);
    await tester.pump();
    await tester.tap(find.text(l10nDe.shopPetFlocke));
    await tester.pump();
    expect(shop.wallet.selectedPet, PetKind.flocke);
    expect(shop.wallet.balance, 10);
    expect(find.byType(HuskyCharacter), findsOneWidget);
    expect(find.text(l10nDe.flockeShopLevel(3)), findsOneWidget);
    await tester.ensureVisible(find.text(l10nDe.shopPetMia));
    await tester.pump();
    await tester.tap(find.text(l10nDe.shopPetMia));
    await tester.pump();
    expect(shop.wallet.selectedPet, PetKind.mia);
  });

  testWidgets('shows balance, Mia and all five items', (tester) async {
    await _pump(tester, wallet: StarWallet(balance: 4));
    expect(find.text(l10nDe.shopBalance(4)), findsOneWidget);
    expect(find.byType(KittyCharacter), findsOneWidget);
    for (final item in KittyAccessory.values) {
      expect(find.text(l10nDe.shopPrice(item.price)), findsOneWidget);
    }
    expect(_button(l10nDe.shopBuy), findsOneWidget);
    expect(_button(l10nDe.shopMissing(1)), findsOneWidget);
  });

  _purchaseTests();
  _levelTests();
  _flockeDanceTests();
  testWidgets('owned items can be put on and taken off', (tester) async {
    final shop = await _pump(
      tester,
      wallet: StarWallet(owned: {KittyAccessory.bow}),
    );
    await tester.ensureVisible(_button(l10nDe.shopEquip));
    await tester.pump();
    await tester.tap(_button(l10nDe.shopEquip));
    await tester.pump();
    expect(shop.wallet.equipped, {KittyAccessory.bow});
    expect(find.text(l10nDe.shopWorn), findsOneWidget);
    expect(
      tester.widget<KittyCharacter>(find.byType(KittyCharacter)).accessories,
      {KittyAccessory.bow},
    );
    await tester.ensureVisible(_button(l10nDe.shopUnequip));
    await tester.pump();
    await tester.tap(_button(l10nDe.shopUnequip));
    await tester.pump();
    expect(shop.wallet.equipped, isEmpty);
    expect(find.text(l10nDe.shopWorn), findsNothing);
  });

  testWidgets('shows a progress indicator while loading', (tester) async {
    final repository = InMemoryShopRepository()..loadGate = Completer<void>();
    final shop = await _pump(tester, repository: repository, load: false);
    unawaited(shop.load());
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(KittyCharacter), findsNothing);
    _expectNoWalletClaims();
    repository.loadGate!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(KittyCharacter), findsOneWidget);
  });
  _failedLoadTests();
  _announcementTests();
  _hintAndLayoutTests();
}

void _flockeDanceTests() {
  StarWallet flockeWallet() =>
      StarWallet(balance: 10, selectedPet: PetKind.flocke);

  testWidgets('Flocke dances independently and returns to rest', (
    tester,
  ) async {
    await _pump(tester, wallet: flockeWallet(), disableAnimations: false);
    HuskyCharacter pet() => tester.widget(find.byType(HuskyCharacter));
    expect(pet().danceProgress, isNull);
    await tester.tap(_button(l10nDe.flockeDance));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(pet().danceProgress, greaterThan(0));
    expect(pet().danceProgress, lessThan(1));
    await tester.pump(const Duration(milliseconds: 2200));
    expect(pet().danceProgress, isNull);
  });

  testWidgets('switching pets cancels the dance', (tester) async {
    final shop = await _pump(
      tester,
      wallet: flockeWallet(),
      disableAnimations: false,
    );
    await tester.tap(_button(l10nDe.flockeDance));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.widget<HuskyCharacter>(find.byType(HuskyCharacter)).danceProgress,
      isNotNull,
    );
    expect(shop.selectPet(PetKind.mia), isTrue);
    await tester.pump();
    final transform = find
        .ancestor(
          of: find.byType(KittyCharacter),
          matching: find.byType(Transform),
        )
        .first;
    expect(tester.widget<Transform>(transform).transform[1], 0);
    expect(shop.selectPet(PetKind.flocke), isTrue);
    await tester.pump();
    expect(
      tester.widget<HuskyCharacter>(find.byType(HuskyCharacter)).danceProgress,
      isNull,
    );
  });

  testWidgets('reduced motion stops Flocke and offers an acknowledgement', (
    tester,
  ) async {
    final shop = await _pump(
      tester,
      wallet: flockeWallet(),
      disableAnimations: false,
    );
    await tester.tap(_button(l10nDe.flockeDance));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(
      testApp(
        ShopPage(controller: shop),
        scaffold: false,
        disableAnimations: true,
      ),
    );
    expect(
      tester.widget<HuskyCharacter>(find.byType(HuskyCharacter)).danceProgress,
      isNull,
    );
    await tester.tap(_button(l10nDe.flockeDance));
    await tester.pump();
    expect(find.text(l10nDe.flockeDanceReduced), findsOneWidget);
  });
}

void _levelTests() {
  testWidgets('level and progress survive a purchase', (tester) async {
    await _pump(tester, wallet: StarWallet(balance: 7));
    expect(find.text(l10nDe.shopLevel(2)), findsOneWidget);
    expect(find.text(l10nDe.shopLevelProgress(2, 5)), findsOneWidget);
    await tester.ensureVisible(_button(l10nDe.shopBuy).first);
    await tester.pump();
    await tester.tap(_button(l10nDe.shopBuy).first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(l10nDe.shopConfirmBuy),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l10nDe.shopLevel(2)), findsOneWidget);
    expect(find.text(l10nDe.shopLevelProgress(2, 5)), findsOneWidget);
  });

  testWidgets('dance unlocks at level two and respects reduced motion', (
    tester,
  ) async {
    final shop = await _pump(tester, wallet: StarWallet(balance: 4));
    expect(find.text(l10nDe.shopDanceLocked), findsOneWidget);
    expect(
      tester.widget<ButtonStyleButton>(_button(l10nDe.shopDance)).onPressed,
      isNull,
    );
    shop.earn(1);
    await tester.pump();
    expect(find.text(l10nDe.shopDanceLocked), findsNothing);
    await tester.tap(_button(l10nDe.shopDance));
    await tester.pump();
    expect(find.text(l10nDe.shopDanceReduced), findsOneWidget);
  });

  testWidgets('dance animates Mia and returns to rest', (tester) async {
    await _pump(
      tester,
      wallet: StarWallet(balance: 5),
      disableAnimations: false,
    );
    final transform = find
        .ancestor(
          of: find.byType(KittyCharacter),
          matching: find.byType(Transform),
        )
        .first;
    await tester.tap(_button(l10nDe.shopDance));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<Transform>(transform).transform[1], isNot(0));
    await tester.pump(const Duration(milliseconds: 2200));
    expect(
      tester.widget<Transform>(transform).transform[1],
      closeTo(0, 0.0001),
    );
  });

  testWidgets('enabling reduced motion stops an ongoing dance', (tester) async {
    final shop = await _pump(
      tester,
      wallet: StarWallet(balance: 5),
      disableAnimations: false,
    );
    await tester.tap(_button(l10nDe.shopDance));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(
      testApp(
        ShopPage(controller: shop),
        scaffold: false,
        disableAnimations: true,
      ),
    );
    final transform = find
        .ancestor(
          of: find.byType(KittyCharacter),
          matching: find.byType(Transform),
        )
        .first;
    expect(tester.widget<Transform>(transform).transform[1], 0);
  });
}

/// Without a loaded wallet, nothing may be said about its stars.
void _expectNoWalletClaims() {
  for (var stars = 0; stars <= 41; stars++) {
    expect(find.text(l10nDe.shopBalance(stars)), findsNothing);
    expect(find.text(l10nDe.shopMissing(stars)), findsNothing);
  }
  expect(find.text(l10nDe.shopPetFlockeLocked), findsNothing);
}

void _failedLoadTests() {
  testWidgets('a failed load shows a non-blocking hint', (tester) async {
    final repository = InMemoryShopRepository()
      ..loadException = Exception('storage');
    await _pump(tester, repository: repository);
    expect(find.text(l10nDe.shopLoadFailed), findsOneWidget);
    _expectNoWalletClaims();
    expect(find.text(l10nDe.shopLevel(1)), findsNothing);
    expect(find.text(l10nDe.shopDance), findsNothing);
    expect(find.byType(KittyCharacter), findsOneWidget);
  });

  testWidgets('a failed load never offers purchases with unmerged stars', (
    tester,
  ) async {
    final repository = InMemoryShopRepository()
      ..loadException = Exception('storage');
    final shop = await _pump(tester, repository: repository);
    shop.earn(12);
    await tester.pump();
    expect(shop.wallet.balance, 12);
    expect(shop.isReady, isFalse);
    final buy = tester.widget<ButtonStyleButton>(_button(l10nDe.shopBuy).first);
    expect(buy.onPressed, isNull);
    await tester.tap(_button(l10nDe.shopBuy).first, warnIfMissed: false);
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a failed load says nothing about the stored stars', (
    tester,
  ) async {
    final repository = InMemoryShopRepository(StarWallet(balance: 40))
      ..loadException = Exception('storage');
    final shop = await _pump(tester, repository: repository);
    _expectNoWalletClaims();
    shop.earn(1);
    await tester.pump();
    _expectNoWalletClaims();
    final buttons = tester.widgetList<ButtonStyleButton>(
      _button(l10nDe.shopBuy),
    );
    expect(buttons, hasLength(KittyAccessory.values.length));
    expect(buttons.map((button) => button.onPressed), everyElement(isNull));
  });

  testWidgets('the balance stays hidden until a repeated load succeeds', (
    tester,
  ) async {
    final repository = InMemoryShopRepository(StarWallet(balance: 40))
      ..loadException = Exception('storage');
    final shop = await _pump(tester, repository: repository);
    repository
      ..loadException = null
      ..loadGate = Completer<void>();
    final retry = shop.retryPending();
    await tester.pump();
    expect(find.text(l10nDe.shopLoadFailed), findsOneWidget);
    _expectNoWalletClaims();
    repository.loadGate!.complete();
    await retry;
    await tester.pump();
    expect(find.text(l10nDe.shopLoadFailed), findsNothing);
    expect(find.text(l10nDe.shopBalance(40)), findsOneWidget);
    expect(_button(l10nDe.shopBuy), findsNWidgets(5));
  });

  testWidgets('the load hint is in view above everything else', (tester) async {
    setScreenSize(tester, const Size(360, 640));
    final repository = InMemoryShopRepository()
      ..loadException = Exception('storage');
    await _pump(tester, repository: repository);
    final hint = tester.getRect(find.text(l10nDe.shopLoadFailed));
    expect(hint.bottom, lessThan(640));
    expect(
      hint.bottom,
      lessThan(tester.getRect(find.byType(KittyCharacter)).top),
    );
  });
}

void _announcementTests() {
  testWidgets('only the hint is announced, not the texts around it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    setScreenSize(tester, const Size(400, 4000));
    final repository = InMemoryShopRepository(
      StarWallet(balance: 4, owned: {KittyAccessory.bow}),
    )..saveException = Exception('disk full');
    final shop = await _pump(tester, repository: repository);
    shop.toggleEquipped(KittyAccessory.bow);
    await tester.pump();
    await shop.flush();
    await tester.pump();
    expect(
      tester.getSemantics(find.text(l10nDe.shopSaveFailed)),
      isSemantics(label: l10nDe.shopSaveFailed, isLiveRegion: true),
    );
    // The bow's three stars count as earned: seven in all.
    for (final text in [
      l10nDe.shopBalance(4),
      l10nDe.shopLevel(2),
      l10nDe.shopLevelProgress(2, 5),
    ]) {
      expect(
        tester.getSemantics(find.text(text)),
        isSemantics(label: text, isLiveRegion: false, isHeader: false),
        reason: text,
      );
    }
    expect(
      tester.semantics.simulatedAccessibilityTraversal().map(
        (node) => node.getSemanticsData().label,
      ),
      containsAllInOrder([
        l10nDe.shopTitle,
        l10nDe.shopBalance(4),
        l10nDe.shopLevel(2),
        l10nDe.shopLevelProgress(2, 5),
        startsWith(l10nDe.kittyIdle),
        l10nDe.shopDance,
        l10nDe.shopPetHeading,
        startsWith(l10nDe.shopPetMia),
        startsWith(l10nDe.shopPetFlocke),
        l10nDe.shopSaveFailed,
        l10nDe.shopDismiss,
        startsWith(l10nDe.accessoryBow),
        l10nDe.shopUnequip,
        startsWith(l10nDe.accessoryScarf),
      ]),
    );
    handle.dispose();
  });
}

void _hintAndLayoutTests() {
  testWidgets('a failed save shows a hint that can be dismissed', (
    tester,
  ) async {
    final repository = InMemoryShopRepository(
      StarWallet(owned: {KittyAccessory.bow}),
    )..saveException = Exception('disk full');
    final shop = await _pump(tester, repository: repository);
    await tester.ensureVisible(_button(l10nDe.shopEquip));
    await tester.pump();
    await tester.tap(_button(l10nDe.shopEquip));
    await tester.pump();
    await shop.flush();
    await tester.pump();
    expect(find.text(l10nDe.shopSaveFailed), findsOneWidget);
    await tester.ensureVisible(find.text(l10nDe.shopDismiss));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10nDe.shopDismiss));
    await tester.pump();
    expect(find.text(l10nDe.shopSaveFailed), findsNothing);
  });

  testWidgets('item summary is one spoken sentence with the state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      wallet: StarWallet(
        owned: {KittyAccessory.bow},
        equipped: {KittyAccessory.bow},
      ),
    );
    expect(
      find.bySemanticsLabel(
        '${l10nDe.accessoryBow}, ${l10nDe.shopPrice(3)}, ${l10nDe.shopWorn}',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('${l10nDe.accessoryScarf}, ${l10nDe.shopPrice(5)}'),
      findsOneWidget,
    );
    handle.dispose();
  });

  // 200 % text makes every button tall, so normal text is checked too.
  for (final scale in [1.0, 2.0]) {
    testWidgets('fits 320 dp at text scale $scale and keeps 48 dp', (
      tester,
    ) async {
      setScreenSize(tester, const Size(320, 640));
      // One item each to take off, put on and buy; the others cost too much.
      final wallet = StarWallet(
        balance: 5,
        owned: {KittyAccessory.bow, KittyAccessory.hat},
        equipped: {KittyAccessory.bow},
      );
      await _pump(tester, wallet: wallet, textScale: scale);
      expect(
        await _checkWholeList(tester),
        containsAll([
          l10nDe.shopDance,
          l10nDe.shopUnequip,
          l10nDe.shopEquip,
          l10nDe.shopBuy,
          l10nDe.shopMissing(5),
        ]),
      );
    });
  }
}

/// Runs [_checkedButtons] on every screenful, because the list builds lazily.
Future<Set<String>> _checkWholeList(WidgetTester tester) async {
  final position = tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  final seen = {..._checkedButtons(tester)};
  while (position.pixels < position.maxScrollExtent) {
    position.jumpTo(math.min(position.pixels + 300, position.maxScrollExtent));
    await tester.pump();
    seen.addAll(_checkedButtons(tester));
  }
  return seen;
}

/// Checks that nothing overflows and that the drawn shape of every built
/// button, without its invisible tap padding, is at least 48 dp high.
/// Returns the button texts.
Iterable<String> _checkedButtons(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  return [
    for (final button in find.bySubtype<ButtonStyleButton>().evaluate())
      _checkedButton(tester, find.byElementPredicate((e) => e == button)),
  ];
}

String _checkedButton(WidgetTester tester, Finder button) {
  Finder part(Type type) =>
      find.descendant(of: button, matching: find.byType(type));
  final text = tester.widget<Text>(part(Text)).data!;
  final height = tester.getSize(part(Material)).height;
  expect(height, greaterThanOrEqualTo(48), reason: text);
  return text;
}
