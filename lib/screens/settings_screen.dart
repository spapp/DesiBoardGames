import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/settings.dart';
import '../app/store.dart';
import '../l10n/l10n.dart';
import '../services/purchases.dart';
import '../widgets/board_theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final shop = ref.watch(shopProvider);
    final store = ref.watch(storeProvider);
    final code = Localizations.localeOf(context).languageCode;

    Widget line(String title, {Widget? end, VoidCallback? onTap}) => ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 56,
      title: Text(title, style: text.titleMedium),
      trailing: end,
      onTap: onTap,
    );
    Widget record(String game, String key) => line(
      game,
      end: Text(
        '${store.number('$key.won')} / ${store.number('$key.played')}',
        style: text.titleMedium,
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(words.settings)),
      body: PageBody(
        children: [
          line(
            words.language,
            end: Text(
              languageNames[code] ?? '',
              style: text.bodyLarge?.copyWith(color: Hue.turmeric),
            ),
            onTap: () => context.push('/language'),
          ),
          line(
            words.sound,
            end: Switch(value: settings.sound, onChanged: controller.setSound),
            onTap: () => controller.setSound(!settings.sound),
          ),
          line(
            words.vibration,
            end: Switch(
              value: settings.vibration,
              onChanged: controller.setVibration,
            ),
            onTap: () => controller.setVibration(!settings.vibration),
          ),
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Hue.slateUp,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: settings.adFree
                  ? Text(words.adFree, style: text.titleMedium)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(words.removeAds, style: text.titleLarge),
                        const SizedBox(height: 4),
                        Text(words.removeAdsLine, style: text.bodyLarge),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed:
                              shop.status == ShopStatus.ready &&
                                  shop.product != null
                              ? ref.read(shopProvider.notifier).buy
                              : null,
                          child: switch (shop.status) {
                            ShopStatus.loading ||
                            ShopStatus.buying => const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                              ),
                            ),
                            ShopStatus.unavailable => Text(words.notOnSale),
                            ShopStatus.ready => Text(
                              shop.product?.price ?? words.notOnSale,
                            ),
                          },
                        ),
                        TextButton(
                          onPressed: ref.read(shopProvider.notifier).restore,
                          child: Text(words.restore),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            words.record,
            style: text.bodyLarge?.copyWith(color: Hue.chalkDim),
          ),
          record(words.chess, 'chess'),
          record(words.ludo, 'ludo'),
          record(words.snakes, 'snakes'),
          record(words['carrom'], 'carrom'),
          record(words.business, 'business'),
          record(words.pachisi, 'pachisi'),
          const SizedBox(height: 14),
          Text(
            words.privacy,
            style: text.bodyMedium?.copyWith(color: Hue.chalkDim),
          ),
        ],
      ),
    );
  }
}
