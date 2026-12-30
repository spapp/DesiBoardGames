#!/usr/bin/env python3
"""Adds this app's settings to the native projects made by `flutter create`.

Safe to run again: each change is made once. It stops with a clear message if
Flutter's template has changed so much that a change no longer fits.
"""
import os, re, sys

os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
NAME = 'Desi Board Games'
TEAM = 'P8APB44D6G'  # Same Apple team as NewsCafe and Utsav Calendar.
# Google's public TEST app ids. Replace both before the store release.
ADMOB_ANDROID = 'ca-app-pub-3940256099942544~3347511713'
ADMOB_IOS = 'ca-app-pub-3940256099942544~1458002511'

def edit(path, done, change):
    text = open(path, encoding='utf-8').read()
    if done in text:
        return print('  already set:', path)
    new = change(text)
    if done not in new:
        sys.exit(f'!! Could not update {path}: the template looks different.')
    open(path, 'w', encoding='utf-8').write(new)
    print('  updated:', path)

def gradle(t):
    t = t.replace('versionName = flutter.versionName\n', 'versionName = flutter.versionName\n        resValue("string", "app_name", "%s")\n' % NAME, 1)
    return t.replace('    buildTypes {\n', '''    buildFeatures {
        resValues = true
    }

    buildTypes {
        // `flutter run` installs a separate "Dev" app next to the release one.
        debug {
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "%s Dev")
        }
''' % NAME, 1)

def manifest(t):
    t = re.sub(r'android:label="[^"]*"', 'android:label="@string/app_name"', t, count=1)
    t = t.replace('    <application', '''    <!-- Only for ads and the one purchase; every game works offline. -->
    <uses-permission android:name="android.permission.INTERNET"/>
    <application''', 1)
    return t.replace('    </application>', '''        <!-- AdMob app id (Google's test id until release). -->
        <meta-data
            android:name="com.google.android.gms.ads.APPLICATION_ID"
            android:value="%s"/>
    </application>''' % ADMOB_ANDROID, 1)

def plist(t):
    t = re.sub(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*', r'\1$(APP_DISPLAY_NAME)', t, count=1)
    return t.replace('<dict>', '''<dict>
	<key>GADApplicationIdentifier</key>
	<string>%s</string>
	<key>SKAdNetworkItems</key>
	<array>
		<dict>
			<key>SKAdNetworkIdentifier</key>
			<string>cstr6suwn9.skadnetwork</string>
		</dict>
	</array>
	<key>ITSAppUsesNonExemptEncryption</key>
	<false/>''' % ADMOB_IOS, 1)

def xcode(t):
    def block(m):
        body, name = m.group(0), m.group(2)
        if 'INFOPLIST_FILE = Runner/Info.plist;' not in body:
            return body
        dev = name == 'Debug'
        body = re.sub(r'\n\t*DEVELOPMENT_TEAM = [^;]*;', '', body)
        if dev:
            body = re.sub(r'(PRODUCT_BUNDLE_IDENTIFIER = "?[\w.]+)("?;)', r'\1.dev\2', body)
        return body.replace('buildSettings = {\n', 'buildSettings = {\n\t\t\t\tAPP_DISPLAY_NAME = "%s";\n\t\t\t\tDEVELOPMENT_TEAM = %s;\n' % (NAME + (' Dev' if dev else ''), TEAM), 1)
    return re.sub(r'isa = XCBuildConfiguration;(.*?)name = (\w+);', block, t, flags=re.S)

edit('android/app/build.gradle.kts', 'resValue("string", "app_name"', gradle)
edit('android/app/src/main/AndroidManifest.xml', 'com.google.android.gms.ads.APPLICATION_ID', manifest)
edit('ios/Runner/Info.plist', 'GADApplicationIdentifier', plist)
# Flutter's 3D drawing is off by default. Only the 3D trial uses it.
edit('android/app/src/main/AndroidManifest.xml', 'EnableFlutterGPU',
     lambda t: t.replace('    </application>', '''        <!-- Lets flutter_scene draw in 3D. -->
        <meta-data
            android:name="io.flutter.embedding.android.EnableFlutterGPU"
            android:value="true"/>
    </application>''', 1))
edit('ios/Runner/Info.plist', 'FLTEnableFlutterGPU',
     lambda t: t.replace('<dict>', '<dict>\n\t<key>FLTEnableFlutterGPU</key>\n\t<true/>', 1))
edit('ios/Runner.xcodeproj/project.pbxproj', 'APP_DISPLAY_NAME', xcode)
