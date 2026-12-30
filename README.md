# Desi Board Games

Chess, Ludo, Snakes & Ladders, Carrom, Business and Pachisi, offline, in English, Hindi, Tamil,
Telugu and Kannada. Flutter, Android first, iPhone ready. App M6 in the plan.

How it works, end to end: https://claude.ai/artifact/ALHmVdSwbnfC26awNrqgrP (private)

![The six games on the home page](docs/screens/games.jpg)

| Game | Screens |
|---|---|
| Chess | ![Chess](docs/screens/chess.jpg) |
| Ludo, Snakes & Ladders, Pachisi | ![Race games](docs/screens/race.jpg) |
| Carrom | ![Carrom](docs/screens/carrom.jpg) |
| Business | ![Business](docs/screens/business.jpg) |

## Run it
- **Everything at once:** double-click `verify.command`. The first run creates the
  native projects, then it checks, tests, builds and installs on connected phones.
- **While coding:** `flutter run` installs a separate "Desi Board Games Dev" app.

- **iPhone installs:** put your own device id in `.backup/iphone_id` (not in Git).

There is no backend: every game runs on the phone. Ads use Google's test ids.

## Where things are
| Folder | What |
|---|---|
| `lib/games/` | Rules and computer players (plain Dart), and the running game |
| `lib/screens`, `lib/widgets` | Screens, boards, pieces, themes |
| `lib/services` | Ads, purchase, sound |
| `lib/l10n/words.dart` | Every word in every language |
| `tool/make_art.py` | Draws the icons and makes the sounds |
| `tool/native_setup.py` | Adds our settings to the Android and iOS projects |
| `docs/` | Design, release steps, privacy text |
