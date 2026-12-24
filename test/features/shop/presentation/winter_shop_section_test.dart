// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/presentation/pet_character.dart';
import 'package:raumfreund/features/monitor/presentation/reindeer/reindeer_character.dart';
import 'package:raumfreund/features/monitor/presentation/reindeer/reindeer_painter.dart';
import 'package:raumfreund/features/monitor/presentation/winter/seasonal_item_names.dart';
import 'package:raumfreund/features/monitor/presentation/winter/winter_scene.dart';
import 'package:raumfreund/features/shop/application/shop_controller.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/season.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';
import 'package:raumfreund/features/shop/domain/star_wallet.dart';
import 'package:raumfreund/features/shop/presentation/shop_page.dart';
import 'package:raumfreund/features/shop/presentation/winter_shop_section.dart';
import 'package:raumfreund/l10n/generated/app_localizations.dart';

import '../../../fakes/in_memory_shop_repository.dart';
import '../../../shared/widgets/test_app.dart';

const SeasonSnapshot _winter = SeasonSnapshot(isWinter: true, year: 2026);
const SeasonSnapshot _summer = SeasonSnapshot(isWinter: false, year: 2026);

Future<ShopController> _pump(
  WidgetTester tester, {
  StarWallet? wallet,
  SeasonSnapshot season = _winter,
  InMemoryShopRepository? repository,
  bool disableAnimations = true,
  double textScale = 1,
  Locale locale = const Locale('de'),
}) async {
  final controller = ShopController(
    repository ?? InMemoryShopRepository(wallet),
    season: season,
  );
  addTearDown(controller.dispose);
  await controller.load();
  await tester.pumpWidget(
    testApp(
      ShopPage(controller: controller),
      scaffold: false,
      disableAnimations: disableAnimations,
      textScale: textScale,
      locale: locale,
    ),
  );
  await tester.pump();
  return controller;
}

/// The button on the card of [item].
Finder _button(SeasonalItem item) => find.descendant(
  of: find.byKey(ValueKey(item)),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

Finder _label(SeasonalItem item, String text) =>
    find.descendant(of: _button(item), matching: find.text(text));

bool _enabled(WidgetTester tester, SeasonalItem item) =>
    tester.widget<ButtonStyleButton>(_button(item)).onPressed != null;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _buy(WidgetTester tester, SeasonalItem item) async {
  await _tap(tester, _button(item));
  await _tap(
    tester,
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(l10nDe.shopConfirmBuy),
    ),
  );
}

void main() {
  _seasonTests();
  _treeTests();
  _sceneTests();
  _petTests();
  _stateTests();
  _layoutTests();
}

void _seasonTests() {
  testWidgets('nothing of the winter edition shows outside December', (
    tester,
  ) async {
    await _pump(
      tester,
      season: _summer,
      wallet: StarWallet(balance: 99, ownedSeasonal: {SeasonalItem.tree}),
    );
    expect(find.byType(WinterShopSection), findsNothing);
    expect(find.text(l10nDe.winterShopTitle), findsNothing);
    expect(find.text(l10nDe.shopPetRudi), findsNothing);
    expect(find.text(l10nDe.winterTree), findsNothing);
  });

  testWidgets('December lists what fits the selected companion, priced', (
    tester,
  ) async {
    final shop = await _pump(tester, wallet: StarWallet(balance: 99));
    expect(find.text(l10nDe.winterShopTitle), findsOneWidget);
    for (final (pet, item) in [
      for (final pet in PetKind.values)
        for (final item in SeasonalItem.values) (pet, item),
    ]) {
      shop.selectPet(pet);
      await tester.pump();
      final audience = switch (item.pet) {
        PetKind.mia => 'für Mia, ',
        PetKind.flocke => 'für Flocke, ',
        PetKind.reindeer => 'für Rudi, ',
        null => '',
      };
      expect(
        find.bySemanticsLabel(
          '${item.describe(l10nDe)}, $audience${l10nDe.shopPrice(item.price)}',
        ),
        item.isCompatibleWith(pet) ? findsOneWidget : findsNothing,
        reason: '${item.name} for ${pet.name}',
      );
    }
  });

  testWidgets('the winter title alone is a heading', (tester) async {
    final handle = tester.ensureSemantics();
    setScreenSize(tester, const Size(400, 6000));
    await _pump(tester);
    expect(
      tester.getSemantics(find.text(l10nDe.winterShopTitle)),
      isSemantics(label: l10nDe.winterShopTitle, isHeader: true),
    );
    expect(
      tester.getSemantics(find.text(l10nDe.winterShopHint)),
      isSemantics(label: l10nDe.winterShopHint, isHeader: false),
    );
    expect(
      tester.semantics.simulatedAccessibilityTraversal().map(
        (node) => node.getSemanticsData().label,
      ),
      containsAllInOrder([
        l10nDe.shopPetHeading,
        startsWith(l10nDe.shopPetRudi),
        l10nDe.winterShopTitle,
        l10nDe.winterShopHint,
        startsWith(l10nDe.winterSantaHat),
        startsWith(l10nDe.accessoryBow),
      ]),
    );
    handle.dispose();
  });

  testWidgets('nothing can be bought while the wallet failed to load', (
    tester,
  ) async {
    final repository = InMemoryShopRepository()
      ..loadException = Exception('storage');
    final shop = await _pump(tester, repository: repository);
    shop.earn(99);
    await tester.pump();
    for (final item in _fitting(PetKind.mia)) {
      expect(_enabled(tester, item), isFalse, reason: item.name);
    }
    await _tap(tester, find.text(l10nDe.shopPetRudi));
    expect(shop.wallet.selectedPet, PetKind.mia);
  });

  testWidgets('a failed load says nothing about stars or an owned tree', (
    tester,
  ) async {
    final repository = InMemoryShopRepository(
      StarWallet(balance: 40, ownedSeasonal: {SeasonalItem.tree}),
    )..loadException = Exception('storage');
    await _pump(tester, repository: repository);
    for (final item in _fitting(PetKind.mia)) {
      expect(_label(item, l10nDe.shopBuy), findsOneWidget, reason: item.name);
      expect(_enabled(tester, item), isFalse, reason: item.name);
    }
  });
}

void _treeTests() {
  testWidgets('tree parts stay locked until the tree is bought', (
    tester,
  ) async {
    final shop = await _pump(tester, wallet: StarWallet(balance: 60));
    const parts = [
      SeasonalItem.treeCandles,
      SeasonalItem.treeLights,
      SeasonalItem.treeTopper,
    ];
    for (final part in parts) {
      expect(_label(part, l10nDe.winterNeedsTree), findsOneWidget);
      expect(_enabled(tester, part), isFalse);
    }
    await _buy(tester, SeasonalItem.tree);
    expect(shop.wallet.ownedSeasonal, {SeasonalItem.tree});
    expect(shop.wallet.balance, 20);
    for (final part in parts) {
      expect(_label(part, l10nDe.shopBuy), findsOneWidget);
    }
    await _buy(tester, SeasonalItem.treeTopper);
    // Owned, but it cannot float in the air.
    expect(
      _label(SeasonalItem.treeTopper, l10nDe.winterPlaceTree),
      findsOneWidget,
    );
    expect(_enabled(tester, SeasonalItem.treeTopper), isFalse);
    await _tap(tester, _button(SeasonalItem.tree));
    await _tap(tester, _button(SeasonalItem.treeTopper));
    expect(shop.wallet.visibleSeasonal, {
      SeasonalItem.tree,
      SeasonalItem.treeTopper,
    });
    await _tap(tester, _button(SeasonalItem.tree));
    expect(shop.wallet.visibleSeasonal, isEmpty);
    expect(shop.wallet.ownedSeasonal, hasLength(2));
  });
}

void _sceneTests() {
  testWidgets('cancel keeps the stars and missing stars are counted', (
    tester,
  ) async {
    final shop = await _pump(tester, wallet: StarWallet(balance: 6));
    await _tap(tester, _button(SeasonalItem.snow));
    expect(
      find.text(
        l10nDe.shopConfirmTitle(l10nDe.winterSnow, l10nDe.shopPrice(6)),
      ),
      findsOneWidget,
    );
    await _tap(tester, find.text(l10nDe.shopConfirmCancel));
    expect(shop.wallet.balance, 6);
    expect(shop.wallet.ownedSeasonal, isEmpty);
    expect(
      _label(SeasonalItem.nativity, l10nDe.shopMissing(6)),
      findsOneWidget,
    );
    expect(_enabled(tester, SeasonalItem.nativity), isFalse);
  });

  testWidgets('a bought decoration appears after placing it', (tester) async {
    final shop = await _pump(tester, wallet: StarWallet(balance: 20));
    await _buy(tester, SeasonalItem.snow);
    expect(shop.wallet.visibleSeasonal, isEmpty);
    expect(_label(SeasonalItem.snow, l10nDe.winterPlace), findsOneWidget);
    await _tap(tester, _button(SeasonalItem.snow));
    expect(tester.widget<WinterSky>(find.byType(WinterSky)).items, {
      SeasonalItem.snow,
    });
    expect(find.text(l10nDe.winterPlaced), findsOneWidget);
    expect(_label(SeasonalItem.snow, l10nDe.winterRemove), findsOneWidget);
    await _tap(tester, _button(SeasonalItem.snow));
    expect(shop.wallet.visibleSeasonal, isEmpty);
  });
}

void _stateTests() {
  testWidgets('the list keeps its place when snow starts and stops', (
    tester,
  ) async {
    await _pump(
      tester,
      wallet: StarWallet(balance: 5, ownedSeasonal: {SeasonalItem.snow}),
    );
    await tester.ensureVisible(_button(SeasonalItem.snow));
    await tester.pumpAndSettle();
    double offset() => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;
    final before = offset();
    expect(before, greaterThan(100));
    for (var i = 0; i < 2; i++) {
      await tester.tap(_button(SeasonalItem.snow));
      await tester.pumpAndSettle();
      expect(offset(), before);
    }
  });

  testWidgets('a covered regular hat counts as owned, not as worn', (
    tester,
  ) async {
    final wallet = StarWallet(
      owned: {KittyAccessory.hat},
      equipped: {KittyAccessory.hat},
      ownedSeasonal: {SeasonalItem.miaSantaHat},
    );
    final shop = await _pump(tester, wallet: wallet);
    final hat = '${l10nDe.accessoryHat}, ${l10nDe.shopPrice(8)}';
    expect(find.bySemanticsLabel('$hat, ${l10nDe.shopWorn}'), findsOneWidget);
    await _tap(tester, _button(SeasonalItem.miaSantaHat));
    expect(shop.wallet.equipped, {KittyAccessory.hat});
    expect(find.bySemanticsLabel('$hat, ${l10nDe.shopOwned}'), findsOneWidget);
  });
}

void _petTests() {
  testWidgets('Rudi is free, wears his clothes and hides those of others', (
    tester,
  ) async {
    final shop = await _pump(
      tester,
      wallet: StarWallet(
        balance: 10,
        totalEarned: 13,
        owned: {KittyAccessory.bow},
        equipped: {KittyAccessory.bow},
        ownedSeasonal: {SeasonalItem.miaYarn, SeasonalItem.reindeerHat},
      ),
    );
    expect(find.byKey(const ValueKey(SeasonalItem.reindeerHat)), findsNothing);
    expect(find.text(l10nDe.accessoryBow), findsOneWidget);
    await _tap(tester, _button(SeasonalItem.miaYarn));
    expect(shop.wallet.visibleSeasonal, {SeasonalItem.miaYarn});

    await _tap(tester, find.text(l10nDe.shopPetRudi));
    expect(shop.wallet.selectedPet, PetKind.reindeer);
    expect(shop.wallet.balance, 10);
    expect(find.byType(ReindeerCharacter), findsOneWidget);
    // Only his own things and the shared decorations are on offer.
    expect(find.byKey(const ValueKey(SeasonalItem.miaYarn)), findsNothing);
    expect(find.byKey(const ValueKey(SeasonalItem.tree)), findsOneWidget);
    expect(find.text(l10nDe.accessoryBow), findsNothing);
    expect(shop.wallet.equipped, {KittyAccessory.bow});

    await _tap(tester, _button(SeasonalItem.reindeerHat));
    expect(find.text(l10nDe.rudiWorn), findsOneWidget);
    expect(
      tester.widget<ReindeerCharacter>(find.byType(ReindeerCharacter)).seasonal,
      {SeasonalItem.reindeerHat},
    );
    expect(
      _label(SeasonalItem.reindeerHat, l10nDe.shopUnequip),
      findsOneWidget,
    );
    await _tap(tester, find.text(l10nDe.shopPetMia));
    expect(find.text(l10nDe.accessoryBow), findsOneWidget);
    expect(shop.wallet.visibleSeasonal, {SeasonalItem.miaYarn});
  });

  testWidgets('Rudi dances from level two', (tester) async {
    await _pump(
      tester,
      disableAnimations: false,
      wallet: StarWallet(balance: 5)
          .selectPet(PetKind.reindeer, season: _winter),
    );
    await tester.tap(find.text(l10nDe.rudiDance));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final PetFrame frame = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<ReindeerPainter>()
        .single
        .frame;
    expect(frame.danceProgress, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
  });
}

/// The seasonal items [pet] and the shared scene can show.
Iterable<SeasonalItem> _fitting(PetKind pet) =>
    SeasonalItem.values.where((item) => item.isCompatibleWith(pet));

/// Rudi with every item that he and the scene can show.
StarWallet _dressed() => _fitting(PetKind.reindeer).fold(
  StarWallet(
    balance: 5,
    totalEarned: 200,
    ownedSeasonal: SeasonalItem.values.toSet(),
  ).selectPet(PetKind.reindeer, season: _winter),
  (wallet, item) => wallet.toggleSeasonal(item, _winter),
);

void _layoutTests() {
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('$locale: fits a narrow phone with large text', (tester) async {
      setScreenSize(tester, const Size(320, 640));
      final shop = await _pump(
        tester,
        locale: locale,
        textScale: 2,
        wallet: _dressed(),
      );
      expect(shop.wallet.visibleSeasonal, contains(SeasonalItem.reindeerHat));
      expect(shop.wallet.visibleSeasonal, contains(SeasonalItem.treeLights));
      expect(tester.takeException(), isNull);
      for (final item in _fitting(PetKind.reindeer)) {
        await tester.ensureVisible(_button(item));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: item.name);
        expect(tester.getSize(_button(item)).height, greaterThanOrEqualTo(48));
      }
    });
  }
}
