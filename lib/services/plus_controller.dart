import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../data/reading_repository.dart';

/// Non-consumable one-time upgrade「本ごよみ Plus（¥600）」.
///
/// Core reading logging, unlimited books, 4 statuses, rereads, monthly cover
/// calendar, and CSV backup/restore stay 100% free with zero ads.
/// Plus unlocks paper themes and yearly reading summary PNG cards.
class PlusController extends ChangeNotifier {
  PlusController({
    required ReadingRepository repository,
    bool enableStoreListener = true,
  }) : _repository = repository,
       _enableStoreListener = enableStoreListener,
       _isPlus = repository.loadPreferences()[prefKey] == true;

  static const String productId = 'com.hikuzawa.hongoyomi.plus';
  static const String fallbackPriceLabel = '¥600';
  static const String prefKey = 'plus_unlocked';

  final ReadingRepository _repository;
  final bool _enableStoreListener;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  bool _disposed = false;

  bool _isPlus;
  bool _isBusy = false;
  bool _storeAvailable = false;
  ProductDetails? _productDetails;
  String? _statusMessage;

  bool get isPlus => _isPlus;
  bool get isBusy => _isBusy;
  bool get storeAvailable => _storeAvailable;
  String get priceLabel => _productDetails?.price ?? fallbackPriceLabel;
  String? get statusMessage => _statusMessage;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    if (!_enableStoreListener || kIsWeb) return;
    try {
      final iap = InAppPurchase.instance;
      _storeAvailable = await iap.isAvailable();
      if (!_storeAvailable) {
        _notify();
        return;
      }
      _subscription = iap.purchaseStream.listen(
        _handlePurchases,
        onError: (Object _) {
          _isBusy = false;
          _statusMessage = '購入状態の確認に失敗しました。時間をおいて再度お試しください。';
          _notify();
        },
      );
      final response = await iap.queryProductDetails({productId});
      if (response.productDetails.isNotEmpty) {
        _productDetails = response.productDetails.first;
      }
      _notify();
    } catch (_) {
      _storeAvailable = false;
      _notify();
    }
  }

  Future<void> buyPlus() async {
    if (_isPlus || _isBusy) return;
    if (!_enableStoreListener || kIsWeb) {
      _statusMessage = 'ストアに接続できませんでした。実機またはTestFlightでお試しください。';
      _notify();
      return;
    }
    _isBusy = true;
    _statusMessage = null;
    _notify();
    try {
      final iap = InAppPurchase.instance;
      if (_productDetails == null) {
        final response = await iap.queryProductDetails({productId});
        if (response.productDetails.isNotEmpty) {
          _productDetails = response.productDetails.first;
        }
      }
      final product = _productDetails;
      if (product == null) {
        _isBusy = false;
        _statusMessage = 'App Store で商品情報を準備中です。公開後に購入できるようになります。';
        _notify();
        return;
      }
      final param = PurchaseParam(productDetails: product);
      await iap.buyNonConsumable(purchaseParam: param);
    } catch (_) {
      _isBusy = false;
      _statusMessage = '購入手続きを開始できませんでした。再度お試しください。';
      _notify();
    }
  }

  Future<void> restorePurchases() async {
    if (_isBusy) return;
    if (!_enableStoreListener || kIsWeb) {
      _statusMessage = '復元機能は App Store 接続環境で利用できます。';
      _notify();
      return;
    }
    _isBusy = true;
    _statusMessage = null;
    _notify();
    try {
      await InAppPurchase.instance.restorePurchases();
      Future<void>.delayed(const Duration(seconds: 3), () {
        if (_disposed || !_isBusy) return;
        _isBusy = false;
        _statusMessage ??= _isPlus
            ? '本ごよみ Plus を復元しました。'
            : '復元対象の購入履歴が見つかりませんでした。';
        _notify();
      });
    } catch (_) {
      _isBusy = false;
      _statusMessage = '購入の復元に失敗しました。';
      _notify();
    }
  }

  Future<void> _handlePurchases(List<PurchaseDetails> detailsList) async {
    for (final details in detailsList) {
      if (details.productID != productId) continue;
      switch (details.status) {
        case PurchaseStatus.pending:
          _isBusy = true;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _unlockPlus();
          _isBusy = false;
          _statusMessage = details.status == PurchaseStatus.restored
              ? '本ごよみ Plus を復元しました。ありがとうございます。'
              : '本ごよみ Plus を有効にしました。応援ありがとうございます。';
        case PurchaseStatus.error:
          _isBusy = false;
          _statusMessage = '購入処理でエラーが発生しました。再度お試しください。';
        case PurchaseStatus.canceled:
          _isBusy = false;
          _statusMessage = '購入がキャンセルされました。';
      }
      if (details.pendingCompletePurchase) {
        await InAppPurchase.instance.completePurchase(details);
      }
      _notify();
    }
  }

  Future<void> _unlockPlus() async {
    _isPlus = true;
    await _repository.savePreference(prefKey, true);
  }

  @visibleForTesting
  Future<void> setPlusForTesting(bool value) async {
    _isPlus = value;
    await _repository.savePreference(prefKey, value);
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
