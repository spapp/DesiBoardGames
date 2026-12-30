import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../app/settings.dart';
import 'ad_ids.dart';

final adsProvider = Provider<Ads>((ref) {
  final ads = AdMobAds(adFree: () => ref.read(settingsProvider).adFree);
  ref.onDispose(ads.dispose);
  return ads;
});

/// The only two places ads appear: after a finished match, and when the
/// player asks to watch one for a reward.
abstract interface class Ads {
  Future<void> start();

  /// Called when a player leaves a finished match.
  Future<void> afterMatch();

  /// Plays a rewarded ad. True only if the reward was earned.
  Future<bool> watchForReward();
}

/// Decides when a full-screen ad is allowed, so play never feels interrupted.
class AdPacing {
  AdPacing({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const everyMatches = 2;
  static const minGap = Duration(minutes: 3);

  final DateTime Function() _now;
  int _matches = 0;
  DateTime? _last;

  bool matchFinished() {
    _matches++;
    final last = _last;
    final rested = last == null || _now().difference(last) >= minGap;
    return _matches >= everyMatches && rested;
  }

  void shown() {
    _matches = 0;
    _last = _now();
  }
}

class AdMobAds implements Ads {
  AdMobAds({required this.adFree});

  final bool Function() adFree;
  final AdPacing _pacing = AdPacing();
  InterstitialAd? _full;
  RewardedAd? _rewarded;
  bool _started = false;
  bool _starting = false;
  bool _loadingFull = false;
  Completer<bool>? _rewardLoad;

  @override
  Future<void> start() async {
    if (_started || _starting) return;
    _starting = true;
    try {
      await _askConsentIfNeeded();
      if (!await ConsentInformation.instance.canRequestAds()) {
        final status = await ConsentInformation.instance.getConsentStatus();
        debugPrint('Ads: not allowed to start, consent is $status');
        return;
      }
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(maxAdContentRating: MaxAdContentRating.g),
      );
      await MobileAds.instance.initialize();
      _started = true;
      _loadFull();
      unawaited(_loadRewarded());
    } on Object catch (e) {
      debugPrint('Ads did not start: $e');
    } finally {
      _starting = false;
    }
  }

  /// Google's consent form; it only appears in countries that require it.
  Future<void> _askConsentIfNeeded() {
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) => finish()),
      (error) {
        debugPrint(
          'Ads: consent check failed, ${error.errorCode} ${error.message}',
        );
        finish();
      },
    );
    return done.future;
  }

  void _loadFull() {
    if (!_started || _loadingFull || _full != null || adFree()) return;
    _loadingFull = true;
    InterstitialAd.load(
      adUnitId: AdIds.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingFull = false;
          _full = ad;
        },
        onAdFailedToLoad: (_) => _loadingFull = false,
      ),
    );
  }

  Future<bool> _loadRewarded() {
    if (_rewarded != null) return Future.value(true);
    final running = _rewardLoad;
    if (running != null) return running.future;
    final load = _rewardLoad = Completer<bool>();
    void finish(RewardedAd? ad) {
      _rewarded = ad;
      _rewardLoad = null;
      if (!load.isCompleted) load.complete(ad != null);
    }

    RewardedAd.load(
      adUnitId: AdIds.rewarded,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: finish,
        onAdFailedToLoad: (error) {
          debugPrint(
            'Ads: rewarded did not load, ${error.code} ${error.message}',
          );
          finish(null);
        },
      ),
    );
    return load.future;
  }

  @override
  Future<void> afterMatch() async {
    if (adFree()) return;
    final due = _pacing.matchFinished();
    // Many matches start offline. Try again quietly, ready for a later match.
    if (!_started) unawaited(start());
    final ad = _full;
    if (!due || ad == null) {
      _loadFull();
      return;
    }
    _full = null;
    final closed = Completer<void>();
    void finish(Ad ad) {
      ad.dispose();
      if (!closed.isCompleted) closed.complete();
      _loadFull();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _pacing.shown(),
      onAdDismissedFullScreenContent: finish,
      onAdFailedToShowFullScreenContent: (ad, _) => finish(ad),
    );
    await ad.show();
    await closed.future;
  }

  @override
  Future<bool> watchForReward() async {
    // The phone may have been offline at launch, so try again now.
    if (!_started) await start();
    if (!_started) return false;
    final ready = await _loadRewarded().timeout(
      const Duration(seconds: 12),
      onTimeout: () => false,
    );
    final ad = _rewarded;
    if (!ready || ad == null) return false;
    _rewarded = null;
    var earned = false;
    final closed = Completer<bool>();
    void finish(Ad ad) {
      ad.dispose();
      if (!closed.isCompleted) closed.complete(earned);
      unawaited(_loadRewarded());
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: finish,
      onAdFailedToShowFullScreenContent: (ad, _) => finish(ad),
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    return closed.future;
  }

  void dispose() {
    _full?.dispose();
    _rewarded?.dispose();
  }
}
