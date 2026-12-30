import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/settings.dart';
import '../l10n/l10n.dart';
import '../widgets/board_theme.dart';
import '../widgets/common.dart';
import '../widgets/scene_art.dart';
import 'intro.dart';

/// First thing a new player sees, and later opened from Settings.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(settingsProvider.select((s) => s.language));
    final current = Localizations.localeOf(context).languageCode;
    final fromSettings = context.canPop();
    final page = Scaffold(
      backgroundColor: fromSettings ? null : Colors.transparent,
      appBar: fromSettings ? AppBar(title: Text(context.words.language)) : null,
      body: PageBody(
        bottom: fromSettings
            ? null
            : FilledButton(
                onPressed: () async {
                  final settings = ref.read(settingsProvider.notifier);
                  if (chosen == null) await settings.setLanguage(current);
                  if (context.mounted) context.go('/');
                },
                child: Text(context.words.goOn),
              ),
        children: [
          if (!fromSettings) ...[
            const SizedBox(height: 28),
            const Center(
              child: Image(
                image: AssetImage(SceneFiles.mark),
                width: 230,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: GoldText(
                  context.words.appName,
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
          for (final MapEntry(key: code, value: name) in languageNames.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: code == current ? Hue.turmeric : Hue.slateUp,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () =>
                      ref.read(settingsProvider.notifier).setLanguage(code),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: code == current
                                      ? Hue.night
                                      : Hue.chalk,
                                ),
                          ),
                        ),
                        if (code == current)
                          const Icon(Icons.check_rounded, color: Hue.night),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (fromSettings) return page;
    return SceneClock(
      builder: (context, time) => Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(painter: RoomAir(air: () => warmAir)),
          ),
          RepaintBoundary(
            child: CustomPaint(painter: Sparks(time: time)),
          ),
          page,
        ],
      ),
    );
  }
}
