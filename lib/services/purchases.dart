import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../app/settings.dart';

/// The one thing on sale: a single payment that removes full-screen ads,
/// opens every board and makes undo unlimited.
///
/// Create a non-consumable product with this id in Play Console and App Store
/// Connect. Until it exists the button explains that it is not on sale yet.
const removeAdsId = 'remove_ads';

enum ShopStatus { loading, unavailable, ready, buying }

@immutable
class Shop {
  const Shop(this.status, {this.product});

  final ShopStatus status;
  final ProductDetails? product;
}

final shopProvider = NotifierProvider<ShopController, Shop>(ShopController.new);

class ShopController extends Notifier<Shop> {
  StreamSubscription<List<PurchaseDetails>>? _updates;

  @override
  Shop build() {
    ref.onDispose(() => _updates?.cancel());
    return const Shop(ShopStatus.loading);
  }

  /// Listens for purchases (including ones finished outside the app) and
  /// fetches the price.
  Future<void> start() async {
    try {
      final store = InAppPurchase.instance;
      _updates ??= store.purchaseStream.listen(_onPurchases, onError: (_) {});
      if (!await store.isAvailable()) return _set(ShopStatus.unavailable);
      final found = await store.queryProductDetails({removeAdsId});
      if (found.productDetails.isEmpty) return _set(ShopStatus.unavailable);
      _set(ShopStatus.ready, found.productDetails.first);
    } on Object catch (e) {
      debugPrint('Shop did not start: $e');
      _set(ShopStatus.unavailable);
    }
  }

  void _set(ShopStatus status, [ProductDetails? product]) {
    if (ref.mounted) state = Shop(status, product: product ?? state.product);
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.productID != removeAdsId) continue;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await ref.read(settingsProvider.notifier).setAdFree();
          _set(ShopStatus.ready);
        case PurchaseStatus.error:
        case PurchaseStatus.canceled:
          _set(ShopStatus.ready);
        case PurchaseStatus.pending:
          _set(ShopStatus.buying);
      }
      if (p.pendingCompletePurchase) {
        await InAppPurchase.instance.completePurchase(p);
      }
    }
  }

  Future<void> buy() async {
    final product = state.product;
    if (product == null) return;
    _set(ShopStatus.buying);
    try {
      final opened = await InAppPurchase.instance.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
      if (!opened) _set(ShopStatus.ready);
    } on Object catch (e) {
      debugPrint('Purchase did not open: $e');
      _set(ShopStatus.ready);
    }
  }

  Future<void> restore() async {
    try {
      await InAppPurchase.instance.restorePurchases();
    } on Object catch (e) {
      debugPrint('Restore failed: $e');
    }
  }
}
