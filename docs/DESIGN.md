# Desi Board Games: design (approved 22 Dec 2026)

**Why:** a low-cost app that earns from ads and points players to the other apps.
Order on the home page, set by the owner on 30 Dec 2026: Chess, Ludo, Snakes & Ladders,
Carrom, Business, Pachisi. Aadu Puli Attam was removed the same day.

**V1:** Chess (computer at three levels, either colour, or two people on one phone). Ludo,
Snakes & Ladders, Business and Pachisi (six cowries) for 2 to 4, any seat a computer.
Carrom for 2, against the computer or on one phone.
Autosave, undo, four boards, five languages.
**Later:** Pachisi in partner teams, online play (G8 in the plan).
**Never:** betting, chat, paid dice.

## Rules chosen
- **Chess:** all the usual rules. Draws end the match at once: stalemate, the same position
  three times, fifty moves each with no capture or pawn move, or too few pieces.
- **Board size:** boards fill the width of the screen, with thin frames. No back-row chess piece may
  cover a soldier. The numbers in `ChessView` and `BusinessView` come from the cameras in
  `tool/scene3d` (`c.html`, `b.html`): change both together.
- **Business:** 36 squares, 22 cities in 8 colours, play money only. Two cities of a colour are
  enough to build, as there is no trading yet. Start pays until round 20, so matches end.
  Quick match: 30 minutes, the richest wins. Later: auctions and trading.
  Two packs of 12 cards, as in the game on paper: luck (?) and treasure (chest). A visitor gets a
  rent bill before paying the owner; fines, taxes and bills go to the bank. A free pass opens the
  lock-up once. No tax square, as all 36 squares are used: income tax is a treasure card.
- **Rulebook:** `business_book_screen.dart`. It opens before every Business match, eight key points
  first and all the rules below; the match begins only with its Start button. A tick switches it
  off (`business.skipBook`). The same book opens from the setup page and from ? in the match.
- **Chess look:** a modern set since 30 December 2026: walnut and maple tiles (the owner
  prefers wood to blue), slim rounded frame with a brass line, smooth pieces with gold only on the
  crowns. All pieces are painted in one batch (`_Batch`) to keep moves smooth. Older versions:
  `tool/scene3d/chess3d_wood.js` (first set) and `chess3d_blue.js`
- **Ludo:** 6 to come out; 6, a capture or reaching home rolls again; three 6s lose
  the turn; stars are safe; exact number to finish. No blocks.

- **Pachisi:** six cowries (2-6, 10, 25). First piece enters on any throw, others on
  6, 10 or 25, which throw again, as does a capture. Twelve castles are safe and a
  rival cannot land there. Exact number to finish. Each player for themselves.
- **Carrom (30 December 2026):** three ways to play: Classic (white against black, queen),
  Points (first to 120: queen 50, white 20, black 10) and Disc pool. Slide the striker, pull
  back on the board, let go. Own coin in: strike again. The queen must be covered in the same
  or the next strike. Striker in the pocket: that strike's coins and one more come back.
  House rules: one board is a match; the last own coin before the queen comes back with one
  more, instead of losing the board. Physics is our own small Dart code
  (`carrom_physics.dart`), not forge2d, and calmer than a real board (top speed 340 cm/s,
  drag 88) because the owner found real speed too fast; the computer tries its strikes in the same physics
  and also plays off the cushions. Later: four players, matches to 25 points.

## Money
- Full-screen ad only after a match: never the first, at most every second match,
  and 3 minutes apart (`AdPacing`).
- Rewarded ad: opens a board, or gives 3 undos. Never affects the dice.
- `remove_ads`, one payment: no full-screen ads, all boards, unlimited undo.

## Approaches considered
1. Flutter widgets with custom drawing (chosen): board games need no game engine.
2. Flame: useful for arcade games such as G1, extra weight here.
3. One app per game: better store names, but three listings to maintain.

## Engineering
Riverpod and go_router, as in the other apps. Rules are plain Dart with tests.
Chess saves the list of moves, so undo and resume replay it. The computer uses
alpha-beta search off the main thread, 1.3 s at most on Hard. Its
board and pieces are pictures from tool/scene3d, moved by a painter.
