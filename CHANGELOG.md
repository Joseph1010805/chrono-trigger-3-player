# Changelog

## 1.2.1

- **Fixed: rearranging the party with the X-menu's Exchange could strand a
  character as "Idle" and leave them unchangeable** (and could pin the wrong
  status on the wrong character). Each character's Ready / Follow / Idle now
  stays with the player and is rebuilt from who controls whom, so it can't
  drift no matter how you reorder the party. A save already stuck this way
  heals itself the next time you open the X menu.

## 1.2.0

Battle control and multiplayer clean-up.

- **Each controller drives only its own character's command box.** Before, a
  player holding two characters could move both command menus at once with a
  single input. Now a controller commands one character at a time, and crossing
  into another box follows the same ownership rules as the overworld — so an
  input never fans out to two characters.
- **A player's second / idle character follows the party leader** like the
  original game, instead of being driven onto the same tile as the leader
  ("walking inside" them).
- **HP is shown in green and MP in white** in the battle command boxes, so the
  two numbers no longer blur together from one character's box to the next.
- **Hard three-player limit — no more phantom "P4" / "P5".** A controller that
  joins, or reconnects on a higher multitap port, now takes over an existing
  player's character (still shown as P1–P3) instead of creating a fourth or
  fifth player. Fixed in both the X-menu tags and the in-battle pause panel.
- A disconnected or never-claimed character falls to the leader's player instead
  of being stranded on a controller nobody is holding.

## 1.1.1

- 3 Player and FMV patches for both the original **Chrono Trigger (USA)** and
  **Chrono Trigger Plus**, all with MSU-1 support.
- Wide per-character battle command boxes with private Tech / Item lists,
  MP-cost / quantity, and hold-**X** descriptions.
- Colour-coded battle target pointers (P1 white, P2 light blue, P3 red).
- Per-character world-map idle poses; any controller can drive the title and
  file-select screens.
