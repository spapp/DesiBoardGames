import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/settings.dart';

enum Sound {
  place,
  step,
  capture,
  dice,
  home,
  win,
  lose,

  // Carrom: the finger on the striker, wood on wood, the frame, the net.
  strike,
  clack,
  cushion,
  pocket,
}

final feelProvider = Provider<Feel>((ref) {
  final feel = PhoneFeel(() => ref.read(settingsProvider));
  ref.onDispose(feel.dispose);
  return feel;
});

/// Sound and vibration.
abstract interface class Feel {
  /// [volume] from 0 to 1 is for sounds that can be soft or hard.
  void play(Sound sound, {double volume = 1});
}

class PhoneFeel implements Feel {
  PhoneFeel(this._settings);

  final Settings Function() _settings;
  final Map<Sound, AudioPlayer> _players = {};
  bool _ready = false;

  @override
  void play(Sound sound, {double volume = 1}) {
    final settings = _settings();
    if (settings.vibration) {
      switch (sound) {
        case Sound.capture || Sound.win || Sound.lose || Sound.pocket:
          HapticFeedback.mediumImpact();
        case Sound.place || Sound.dice || Sound.home || Sound.strike:
          HapticFeedback.lightImpact();
        case Sound.step || Sound.clack || Sound.cushion:
          break;
      }
    }
    if (settings.sound) unawaited(_sound(sound, volume));
  }

  Future<void> _sound(Sound sound, double volume) async {
    try {
      if (!_ready) {
        _ready = true;
        // Play alongside the player's music; iPhones follow the mute switch.
        await AudioPlayer.global.setAudioContext(
          AudioContext(
            android: const AudioContextAndroid(
              usageType: AndroidUsageType.game,
              contentType: AndroidContentType.sonification,
              audioFocus: AndroidAudioFocus.none,
            ),
            iOS: AudioContextIOS(
              category: AVAudioSessionCategory.ambient,
              options: const {},
            ),
          ),
        );
      }
      var player = _players[sound];
      if (player == null) {
        player = _players[sound] = AudioPlayer();
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setSource(AssetSource('sounds/${sound.name}.wav'));
      } else {
        await player.stop();
      }
      await player.setVolume(0.7 * volume);
      await player.resume();
    } on Object catch (e) {
      debugPrint('Sound failed: $e');
    }
  }

  void dispose() {
    for (final p in _players.values) {
      unawaited(p.dispose());
    }
  }
}
