import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../l10n/l10n.dart';
import '../screens/boards_screen.dart';
import '../screens/business_book_screen.dart';
import '../screens/business_play_screen.dart';
import '../screens/business_setup_screen.dart';
import '../screens/carrom_play_screen.dart';
import '../screens/carrom_setup_screen.dart';
import '../screens/chess_play_screen.dart';
import '../screens/chess_setup_screen.dart';
import '../screens/home_screen.dart';
import '../screens/intro.dart';
import '../screens/language_screen.dart';
import '../screens/race_play_screen.dart';
import '../screens/race_setup_screen.dart';
import '../screens/rules_screen.dart';
import '../screens/settings_screen.dart';
import '../trial3d/speed_test_screen.dart';
import '../trial3d/trial.dart';
import '../widgets/board_theme.dart';
import 'game_kind.dart';
import 'settings.dart';
import 'store.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation:
        trial3d &&
            trialRun != '' &&
            ref.read(storeProvider).text('trial3d.run') != trialRun
        ? '/trial3d'
        : (ref.read(settingsProvider).language == null ? '/language' : '/'),
    routes: [
      if (trial3d)
        GoRoute(path: '/trial3d', builder: (_, _) => const SpeedTestScreen()),
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/language', builder: (_, _) => const LanguageScreen()),
      GoRoute(
        path: '/business',
        builder: (_, _) => const BusinessSetupScreen(),
      ),
      GoRoute(
        path: '/business/play',
        builder: (_, _) => const BusinessPlayScreen(),
      ),
      GoRoute(
        path: '/business/rules',
        builder: (_, _) => const BusinessBookScreen(),
      ),
      GoRoute(
        path: '/business/book',
        builder: (_, _) => const BusinessBookScreen(starts: true),
      ),
      GoRoute(path: '/carrom', builder: (_, _) => const CarromSetupScreen()),
      GoRoute(
        path: '/carrom/play',
        builder: (_, _) => const CarromPlayScreen(),
      ),
      GoRoute(path: '/chess', builder: (_, _) => const ChessSetupScreen()),
      GoRoute(path: '/chess/play', builder: (_, _) => const ChessPlayScreen()),
      for (final kind in const [
        GameKind.ludo,
        GameKind.pachisi,
        GameKind.snakes,
      ]) ...[
        GoRoute(
          path: '/${kind.name}',
          builder: (_, _) => RaceSetupScreen(kind: kind),
        ),
        GoRoute(
          path: '/${kind.name}/play',
          builder: (_, _) => RacePlayScreen(kind: kind),
        ),
      ],
      for (final kind in GameKind.values.where((k) => k != GameKind.business))
        GoRoute(
          path: '/${kind.name}/rules',
          builder: (_, _) => RulesScreen(kind: kind),
        ),
      GoRoute(path: '/boards', builder: (_, _) => const BoardsScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class DesiBoardGamesApp extends ConsumerWidget {
  const DesiBoardGamesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(settingsProvider.select((s) => s.language));
    final phone = WidgetsBinding.instance.platformDispatcher.locale;
    final code =
        chosen ??
        (languageNames.containsKey(phone.languageCode)
            ? phone.languageCode
            : 'en');
    final intro = ref.watch(introProvider);
    return MaterialApp.router(
      title: 'Desi Board Games',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(code),
      locale: Locale(code),
      supportedLocales: [for (final c in languageNames.keys) Locale(c)],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => Stack(
        fit: StackFit.expand,
        children: [
          child ?? const SizedBox.shrink(),
          if (intro) const IntroOverlay(),
        ],
      ),
    );
  }
}
