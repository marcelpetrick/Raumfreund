// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Name, price and state of a shop item as one spoken sentence; the visible
/// parts are excluded from semantics so nothing is announced twice.
class ShopItemSummary extends StatelessWidget {
  /// Creates the summary.
  const ShopItemSummary({
    required this.name,
    required this.price,
    this.state,
    this.audience,
    super.key,
  });

  /// Localized item name.
  final String name;

  /// Price in stars.
  final int price;

  /// Owned or in use; a text keeps the state readable without colour.
  final String? state;

  /// The only companion the item fits, if any.
  final String? audience;

  @override
  Widget build(BuildContext context) {
    final cost = AppLocalizations.of(context).shopPrice(price);
    return Semantics(
      container: true,
      label: [name, ?audience, cost, ?state].join(', '),
      child: ExcludeSemantics(
        child: Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(name, style: Theme.of(context).textTheme.titleMedium),
            if (audience case final text?)
              _IconText(icon: Icons.pets_rounded, text: text),
            _IconText(
              icon: Icons.star_rounded,
              text: cost,
              color: AppColors.yellow,
            ),
            if (state case final text?)
              _IconText(icon: Icons.check_circle_outline_rounded, text: text),
          ],
        ),
      ),
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 20, color: color),
      const SizedBox(width: 4),
      Flexible(child: Text(text)),
    ],
  );
}

/// Asks before spending stars, so a stray tap never buys anything.
Future<bool> confirmPurchase(
  BuildContext context, {
  required String name,
  required int price,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(l10n.shopConfirmTitle(name, l10n.shopPrice(price))),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.shopConfirmCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.shopConfirmBuy),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
