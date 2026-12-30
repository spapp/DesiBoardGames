import 'package:flutter/foundation.dart';

/// Ad units. These are Google's public TEST units: they show sample ads and
/// earn nothing. Before the store release, put the real AdMob unit ids in
/// dart_defines/prod.json, and the real AdMob app id in AndroidManifest.xml and
/// ios/Runner/Info.plist. Never tap your own live ads.
abstract final class AdIds {
  static const _androidFull = String.fromEnvironment(
    'AD_ANDROID_INTERSTITIAL',
    defaultValue: 'ca-app-pub-3940256099942544/1033173712',
  );
  static const _iosFull = String.fromEnvironment(
    'AD_IOS_INTERSTITIAL',
    defaultValue: 'ca-app-pub-3940256099942544/4411468910',
  );
  static const _androidRewarded = String.fromEnvironment(
    'AD_ANDROID_REWARDED',
    defaultValue: 'ca-app-pub-3940256099942544/5224354917',
  );
  static const _iosRewarded = String.fromEnvironment(
    'AD_IOS_REWARDED',
    defaultValue: 'ca-app-pub-3940256099942544/1712485313',
  );

  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
  static String get interstitial => _ios ? _iosFull : _androidFull;
  static String get rewarded => _ios ? _iosRewarded : _androidRewarded;
}
