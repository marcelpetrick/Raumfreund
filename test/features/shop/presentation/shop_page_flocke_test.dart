// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/shop/application/shop_controller.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/star_wallet.dart';
import 'package:raumfreund/features/shop/presentation/shop_page.dart';

import '../../../fakes/in_memory_shop_repository.dart';
import '../../../shared/widgets/test_app.dart';

/// Shop texts and actions that name Flocke instead of Mia.
void main() {
  testWidgets('Flocke wears the items and the buttons name her', (
    tester,
  ) async {
    final shop = await _pump(
      tester,
      StarWallet(
        balance: 10,
        owned: {KittyAccessory.bow},
        selectedPet: PetKind.flocke,
      ),
    );
    expect(find.text(l10nDe.shopEquip), findsNothing);
    await tester.ensureVisible(_button(l10nDe.flockeShopEquip));
    await tester.pump();
    await tester.tap(_button(l10nDe.flockeShopEquip));
    await tester.pump();
    expect(shop.wallet.equipped, {KittyAccessory.bow});
    expect(find.text(l10nDe.flockeShopWorn), findsOneWidget);
    expect(find.text(l10nDe.shopWorn), findsNothing);
  });
}

Future<ShopController> _pump(WidgetTester tester, StarWallet wallet) async {
  final controller = ShopController(InMemoryShopRepository(wallet));
  addTearDown(controller.dispose);
  await controller.load();
  await tester.pumpWidget(
    testApp(
      ShopPage(controller: rt(controller)),
      scaffold: false,
      disableAnimations: true,
    ),
  );
  await tester.pump();
  return controller;
}

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);
