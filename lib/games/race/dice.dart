import 'dart:math';

abstract interface class Dice {
  int roll();
}

/// The dice every Ludo player uses, person or computer. Nothing in the game,
/// ads or purchases can change it.
class FairDice implements Dice {
  final Random _random = Random.secure();

  @override
  int roll() => 1 + _random.nextInt(6);
}

/// Six cowrie shells, each as likely to land mouth up as mouth down.
class Cowries implements Dice {
  static const shells = 6;

  final Random _random = Random.secure();

  @override
  int roll() {
    var up = 0;
    for (var i = 0; i < shells; i++) {
      if (_random.nextBool()) up++;
    }
    return value(up);
  }

  /// None up is 25 and one up is 10; otherwise count the mouths.
  static int value(int up) => switch (up) {
    0 => 25,
    1 => 10,
    _ => up,
  };

  /// How many mouths are up for a value.
  static int mouthsUp(int value) => switch (value) {
    25 => 0,
    10 => 1,
    _ => value,
  };
}
