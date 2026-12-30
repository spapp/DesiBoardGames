import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/board_theme.dart';
import 'store.dart';

@immutable
class Settings {
  const Settings({
    required this.language,
    required this.sound,
    required this.vibration,
    required this.board,
    required this.unlockedBoards,
    required this.adFree,
  });

  /// Null until the player has chosen one.
  final String? language;
  final bool sound;
  final bool vibration;
  final BoardLook board;
  final Set<BoardLook> unlockedBoards;
  final bool adFree;

  bool canUse(BoardLook look) =>
      look == BoardLook.stone || adFree || unlockedBoards.contains(look);
}

final settingsProvider = NotifierProvider<SettingsController, Settings>(
  SettingsController.new,
);

class SettingsController extends Notifier<Settings> {
  Store get _store => ref.read(storeProvider);

  @override
  Settings build() => _read();

  Settings _read() {
    final unlocked = {
      for (final look in BoardLook.values)
        if (_store.list('boards').contains(look.name)) look,
    };
    final saved = _store.text('board');
    return Settings(
      language: _store.text('language'),
      sound: _store.flag('sound', orElse: true),
      vibration: _store.flag('vibration', orElse: true),
      board: BoardLook.values.firstWhere(
        (b) => b.name == saved,
        orElse: () => BoardLook.stone,
      ),
      unlockedBoards: unlocked,
      adFree: _store.flag('adFree'),
    );
  }

  Future<void> _save(Future<void> change) async {
    await change;
    if (ref.mounted) state = _read();
  }

  Future<void> setLanguage(String code) =>
      _save(_store.setText('language', code));
  Future<void> setSound(bool on) => _save(_store.setFlag('sound', on));
  Future<void> setVibration(bool on) => _save(_store.setFlag('vibration', on));
  Future<void> setBoard(BoardLook look) =>
      _save(_store.setText('board', look.name));
  Future<void> setAdFree() => _save(_store.setFlag('adFree', true));

  Future<void> unlock(BoardLook look) async {
    await _store.setList('boards', [
      for (final b in {...state.unlockedBoards, look}) b.name,
    ]);
    await setBoard(look);
  }
}
