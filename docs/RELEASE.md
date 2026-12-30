# Before the store release

1. **Languages:** have a native speaker read Hindi, Tamil, Telugu and Kannada in
   `lib/l10n/words.dart`. They were drafted by AI.
2. **AdMob:** the app now uses Google's test ads, which earn nothing. Create the app in
   AdMob, then:
   - put the app ids in `AndroidManifest.xml` and `ios/Runner/Info.plist`
   - put the ad unit ids in `dart_defines/prod.json`: `AD_ANDROID_INTERSTITIAL`,
     `AD_ANDROID_REWARDED`, `AD_IOS_INTERSTITIAL`, `AD_IOS_REWARDED`
   - add Google's full SKAdNetwork list to `Info.plist`
3. **Age group:** choose 13+ in Play Console unless you want the Families rules, which
   limit the ads you may use. Ads are already limited to the "G" rating.
4. **Purchase:** create a one-time product with id `remove_ads` in both stores.
5. **Signing:** create an upload key and `android/key.properties` (never commit them),
   and use them for `release` in `android/app/build.gradle.kts`.
6. **Privacy:** put `docs/PRIVACY.md` on a public page and link it in both stores. Fill in
   the data safety forms for AdMob.
