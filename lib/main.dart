import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/store.dart';
import 'services/ads.dart';
import 'services/purchases.dart';
import 'widgets/scene_art.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  final prefs = await SharedPreferences.getInstance();
  // Ready before the launch screen goes, so the opening takes over unseen.
  await loadPicture(SceneFiles.mark);
  final container = ProviderContainer(
    overrides: [storeProvider.overrideWithValue(Store(prefs))],
  );
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const DesiBoardGamesApp(),
    ),
  );
  // The games never wait for these; both may fail offline.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(container.read(shopProvider.notifier).start());
    unawaited(container.read(adsProvider).start());
    // So the next table is there before the first swipe.
    SceneFiles.all.forEach(loadPicture);
  });
}
