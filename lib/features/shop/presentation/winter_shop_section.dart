// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/glow_panel.dart';
import '../../monitor/presentation/pet_texts.dart';
import '../../monitor/presentation/winter/seasonal_item_names.dart';
import '../application/shop_controller.dart';
import '../domain/seasonal_item.dart';
import 'shop_item_parts.dart';

/// December part of the star shop: the selected companion's winter clothes
/// and the shared decorations. Tree upgrades stay visible but locked
/// until the tree is owned.
class WinterShopSection extends StatelessWidget {
  /// Creates the section; the caller shows it only in season.
  const WinterShopSection({required this.controller, super.key});

  /// Wallet owner.
  final ShopController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            l10n.winterShopTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Text(l10n.winterShopHint),
        const SizedBox(height: 12),
        for (final item in SeasonalItem.values)
          if (item.isCompatibleWith(controller.wallet.selectedPet)) ...[
            _WinterItemCard(
              controller: controller,
              item: item,
              key: ValueKey(item),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _WinterItemCard extends StatelessWidget {
  const _WinterItemCard({
    required this.controller,
    required this.item,
    super.key,
  });

  final ShopController controller;
  final SeasonalItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wallet = controller.wallet;
    final visible = wallet.visibleSeasonal.contains(item);
    final pet = item.pet;
    return GlowPanel(
      color: visible ? AppColors.green : AppColors.tear,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShopItemSummary(
            name: item.describe(l10n),
            audience: pet == null
                ? null
                : l10n.winterForPet(PetTexts(pet, l10n).name),
            price: item.price,
            state: visible
                ? (pet == null ? l10n.winterPlaced : PetTexts(pet, l10n).worn)
                : wallet.ownedSeasonal.contains(item)
                ? l10n.shopOwned
                : null,
          ),
          const SizedBox(height: 12),
          _WinterItemAction(controller: controller, item: item),
        ],
      ),
    );
  }
}

class _WinterItemAction extends StatelessWidget {
  const _WinterItemAction({required this.controller, required this.item});

  final ShopController controller;
  final SeasonalItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final blocker = _blocker(l10n);
    if (blocker != null) return _button(blocker, null);
    final wallet = controller.wallet;
    final pet = item.pet;
    if (!wallet.ownedSeasonal.contains(item)) {
      return _button(l10n.shopBuy, () => _confirmAndBuy(context));
    }
    void toggle() => controller.toggleSeasonal(item);
    if (wallet.equippedSeasonal.contains(item)) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: toggle,
        child: Text(pet == null ? l10n.winterRemove : l10n.shopUnequip),
      );
    }
    return _button(
      pet == null ? l10n.winterPlace : PetTexts(pet, l10n).equip,
      toggle,
    );
  }

  Widget _button(String label, VoidCallback? onPressed) => FilledButton(
    style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
    onPressed: onPressed,
    child: Text(label, textAlign: TextAlign.center),
  );

  /// Why nothing can be done with the item right now, or null.
  String? _blocker(AppLocalizations l10n) {
    // Balance and owned items are unknown until the wallet has loaded.
    if (!controller.isReady) return l10n.shopBuy;
    final wallet = controller.wallet;
    final parent = item.parent;
    if (wallet.ownedSeasonal.contains(item)) {
      return parent != null && !wallet.equippedSeasonal.contains(parent)
          ? l10n.winterPlaceTree
          : null;
    }
    if (parent != null && !wallet.ownedSeasonal.contains(parent)) {
      return l10n.winterNeedsTree;
    }
    final missing = item.price - wallet.balance;
    return missing > 0 ? l10n.shopMissing(missing) : null;
  }

  Future<void> _confirmAndBuy(BuildContext context) async {
    final confirmed = await confirmPurchase(
      context,
      name: item.describe(AppLocalizations.of(context)),
      price: item.price,
    );
    // The wallet checks season, prerequisite and balance again.
    if (confirmed) controller.buySeasonal(item);
  }
}
