# Chrono Trigger 3-Player Mod — Reverse-Engineering Notes

Hard-won knowledge about the base game's internals, gathered while modding. Read this
before diving into the engine so you don't re-derive what's already here. Addresses are
SNES bus addresses unless noted. CT+ = Chrono Trigger Plus (CTSE 3.0, 6 MB ExHiROM);
"plain" = US CT + MSU-1 (4 MB HiROM). The same engine/hooks serve both; only the free-bank
bases differ (see `src/ct3p.asm` `!CB/!DB*/!RAMB/!FSLBL`).

---

## Build & test harness

- **Build:** `bash tools/build.sh` → `out/c_both.sfc` (CT+), `out/b_both.sfc` (plain), patches in `dist/`.
  Success line: `changed bytes N - built 3 Player, FMV, 3 Player + FMV`.
- **Test (Mesen headless):** `T=<sec> bash tools/run.sh lua/<plan>.lua out/c_both.sfc`.
  - `lua/plib.lua`: `P` (plan list), `wait(n)`, `tap(btn,n[,port])`, `hold`, `snap(name)`→`out/<name>.png`,
    `load(name)` = loadstate `out/<name>.mss`, `save`, `dump`, `plan(P)`, `ONFRAME`, `FRAME`.
  - `emu.read(addr, M)` with `M = emu.memType.snesMemory` reads the live CPU bus (maps ROM+WRAM).
  - `emu.addMemoryCallback(fn, emu.callbackType.write, lo, hi)` — catch writers; `emu.getState()["cpu.pc"/"cpu.k"/...]`.
  - **Gotcha:** inline code in a plan file runs at PARSE time (garbage WRAM). Read memory only
    inside a `P[#P+1]=function() ... end` frame callback.
  - **Menu navigation in the harness is flaky** — the mod's floating command box eats up/down on
    the main page. To inspect the status sub-page: `tap("x")` → join pads (`tap("select",8,1)` /
    `...,2`) → `tap("a")` (enters status, drops the command box) → `tap("down")` moves the cursor.
    You can also **poke the highlight directly**: `emu.write(0x7E0412, slot, M)` — but the game only
    *rebuilds* the menu HDMA on real input, so a poke alone won't re-render.
- **Thor (RetroArch / bsnes core):** screenshots in `/sdcard/RetroArch/screenshots/` ("CT+ 3P-YYMMDD-HHMMSS.png");
  states in `/sdcard/RetroArch/states/bsnes/` — **bsnes RZIP format, NOT Mesen-loadable.** adb:
  `/c/Users/Deck/AppData/Local/Android/Sdk/platform-tools/adb.exe`, device `cac60c55`, `MSYS_NO_PATHCONV=1`
  for remote paths. **Always back up Thor saves before installing. Never auto-kill emulators.**

---

## The box / panel systems (mod UI)

- **Battle command boxes:** three 10-col × 6-row boxes at `!BOXBUF + slot*20` (`!BOXBUF = !RAMB+$100`).
  Drawn by `draw_cmds` (menu.asm 1455) + `draw_stats` (1553). `!RAMB = $7EF700` (CT+) / `$7F5C00` (plain).
  - **Text lives on tile rows 1,3,5; rows 0,2,4 are "squeezed away by the game"** (menu.asm 1255) — this is
    the **battle** box squash (separate from the menu squash below).
  - Frame swapped via `frame_src`→`frame_solid` (continuous frame, dividers at cols 10/20); panel via `panel_src`.
- **`draw_stats` (menu.asm 1553):** per character — HP cur (`$7E5E30`, 3 digits → `!BOXBUF+$140/142/144`),
  MP cur (`$7E5E34` → `+$14E/150/152`), max HP `$7E5E32`, ATB gauge from `$7E99DD`/`$7E9F22`.
  White pal `$29`, grey `$2D`. **(As of this writing: no HP/MP *totals*, gauge still drawn in-box — both pending.)**
- **Paused/start-menu panel:** `pz_show`/`pz_dma` (ctlports.asm ~739/776) — uploads panel to VRAM `$7820`, keeps
  the game's frame (the 3-box gaps). Continuous-bar fix = also push `frame_solid` here (pending).

---

## Window position & the two "squash" mechanisms (the big ones)

### Battle menu window = per-scanline HDMA (CRACKED)
- The battle menu window is painted by **per-scanline HDMA tables in WRAM**, built at battle start by a bulk
  init and rebuilt on a flip. Count byte: **bit7 = repeat, low7 = line count.**
  - **DMA0 `$2107`** (BG1 tilemap base) table `7EC867`: `[80→$BC85][80→$BC85][48→$BE9B *window*][4→$BC85]`.
    Window base value `$78` = VRAM `$7800`; panel content uploads to `$7820`.
  - **DMA1 `$210D/E`** (BG1 scroll) table `7EC894` — **the content-position lever**; window entry `30→$BEA3`.
  - **DMA3 `$2111/2`** (BG2 scroll), **DMA5 `$2130`** (color math), **DMA6 `$2105`** (BG mode) each also carry a
    window entry. **A clean top-lock must move ALL of these together**, which is why reordering DMA0 alone
    rendered garbage. Count tables are templated in ROM (`$CE:F9xx`, selector table `$CE:F5CA`); the per-line
    **scroll data is computed at runtime** from the window-Y. So the single safe lever is the **window-Y value**
    (consumed at battle start + on flip) — force it and the game rebuilds everything consistently. *(Top-lock
    not finished — needs catching one real top-flip to pin the window-Y RAM var; harness never flips in the
    sample state, Thor states won't load.)*
- **Battle-box squash** (rows 0,2,4) is the same class of effect: the battle window's scroll table half-heights
  alternate rows. Decoded: 48 window scanlines → content rows 20–26, with rows 22/24/26 getting only 4 scanlines.

### Field X-menu status panels = menu smooth-scroll vscroll (CRACKED)
This is the **"2nd player MP squash"** the owner reported — a *different* mechanism from the battle box.
- Left status panels at **`$7E2EC6 + slot*$180`** (6 rows, 64 B/row). 4 content lines: Name/tag, HP, MP, gauge.
- The squash is a **pure display effect** — the WRAM panel buffer is static (0 writes idle or on navigation).
  It's the game re-uploading + a **per-scanline BG1 vscroll HDMA** (`$210E`) that **compresses alternate rows**.
  Decoded table (highlighted-lower state): rows 11/13/15 and 19/21/23 get only **5 scanlines** (half height) →
  the 2nd/3rd panels' MP lands on a squeezed row.
- **State-triggered, not inherent:** with the *top* panel highlighted (`$7E0412=0`) there is **no** compression —
  all panels full height. The squeeze only engages when a lower panel is highlighted. So it's the menu's native
  **smooth-scroll squeeze**, built at **`C2:F373`** (an `MVN $7E,$FF`) that copies a per-scroll-position template
  from ROM **`$FF:B7F0`+** (the active one for the 2nd-panel state is **`$FF:B808`**: `58 FF FF 0C 03 00 0C 07 00 …`,
  the increasing +4 vscroll steps are the compression) into the live HDMA table at `7E9100`.
- **Fix approach:** flatten the template to constant vscroll (`FF FF`) so rows render 8 scanlines each. Minimal
  4-byte experiment: `org $FFB80B : db $70,$FF,$FF,$00` (→ `58 FF FF | 70 FF FF | 00` = 200 lines at −1, full height).
  *Risk:* these templates may be shared by other scrolling menus, and it only covers one scroll position —
  verify on the Thor. Safer long-term lever would be the scroll-offset var the builder reads (`$5F/$60/$63/$65` ZP).

---

## The player-tag system (far.asm) — FIXED bug recorded here

- **`draw_tags` (far.asm 232)**, called every frame from the menu handler (far.asm 122) while on the main page
  (`$7E0411==0`). Replaces each panel's "LV n" text (`$7E2EC6+12`, 6 tiles) with a `Pn`/`FOL`/`IDL` tag, keeping a
  per-slot backup (`!TAGB`) to restore "LV n". `$7E0412` = highlighted slot. `tag_copy` modes: 0 backup, 1 FOL,
  2 IDL, 3 restore, 4 "P"+controller.
- **Bug (fixed):** the highlighted panel is re-uploaded by the game; a tag in its top row made that upload drop the
  MP line, and on scroll the slot↔char mapping desynced so the 3rd char's "LV" showed a wrong `Pn`.
  **Fix:** in `draw_tags`, if the slot == `$7E0412` (highlighted), route to `.ready` (keep it vanilla "LV n").
  This fixed the tag corruption. (It did **not** fix the MP squash — that's the vscroll mechanism above, not the tag.)

---

## Useful RAM / addresses

| Addr | Meaning |
|---|---|
| `$7E0411` | menu page (0 = main) |
| `$7E0412` | highlighted character slot (menu cursor) |
| `$7E2EC6 + slot*$180` | field status panel tilemap buffer (name +12, HP, MP, gauge) |
| `$7E2980,x` | slot occupancy (bit7 set = empty) |
| `$7E2C23 + char*6` | character name first letter (used to verify panel↔char) |
| `$7E5E30 / 5E32 / 5E34 (+id*$80)` | cur HP / max HP / cur MP |
| `$7E99DD,x / $7E9F22,x` | ATB gauge countdown / max |
| `$7EC867 / 7EC894 / 7EC8EE` | battle window HDMA tables (DMA0 $2107 / DMA1 scroll / DMA3) |
| `7E9100` | live menu BG1-vscroll HDMA table (the smooth-scroll squeeze) |
| `$FF:B7F0+` (e.g. `$FF:B808`) | ROM per-scroll-position vscroll templates; copied by `C2:F373` |
| `$CE:F9xx` / `$CE:F5CA` | battle window count-table templates / selector table |

## Reading the Thor's live RAM (bsnes save states)

Thor states are RetroArch RZIP-wrapped bsnes states — not Mesen-loadable, but the WRAM is readable:
1. `adb pull "/sdcard/RetroArch/states/bsnes/CT+ 3P.stateN"`.
2. Decompress: the file is `#RZIPv` + header; scan for `78 9c` zlib streams and `zlib.decompress` each,
   concatenating (3 streams, ~290 KB total for this game).
3. Find the WRAM base in the blob by anchoring on **`PPSIG = $5A` at `$7F1EC7`** (plus sanity: `PPORT` bytes < 8,
   `ROLE` bytes < 4). WRAM offset of a `$7Fxxxx` addr = `0x10000 + (addr & 0xFFFF)`; a `$7Exxxx` addr = `addr & 0xFFFF`.
This let me read the exact controller-mapping state at the moment of a bug instead of guessing. Hugely useful.

## Controller claim system (the `PPORT`/`ROLE`/`PCHAR` model) — dual-control bug FIXED

Three layers: **seat** (party position 0-2) → `!ROLE[seat]` = **pad** (logical player 0-2) → `!PPORT[pad]` =
**physical port** (0 = `$4218`, 1 = `$421A`, 2 = `$421E`, 3 = `!P4RAW`, 4 = `!P5RAW`). `!PCHAR[pad]` = character.
`claims_update` (far.asm 590) rebuilds `ROLE`/`PCHAR` after each claim; claims go through `assign` (ctlports.asm 264)
→ `claim_at_l` (far.asm). Default with 1 player: `PPORT=[0,1,2]`, `PJOIN=01`.

- **Bug (one controller drove two characters):** the Odin/RetroArch mapped one Bluetooth pad onto **two ports**
  (confirmed from a live state: Lucca on port 3, Marle on port 1, both the same device, `PJOIN=07`). The claim code
  processes each port's Select edge independently, so one press = two claims → two adjacent characters.
- **Fix (ctlports.asm `dedup_sel`, hooked in `sel_edges`):** before processing claims, drop any Select-edge port
  whose *full* `port_raw` input equals a lower-numbered Select port's — same physical device claims once. Only runs
  while Select is held, so normal play is untouched. The real root is still the Odin binding one pad to two ports
  (worth fixing in RetroArch port config too).

## Open / pending (as of 2026-11-22)

- Battle top-lock: needs the window-Y RAM var (catch one real top-flip).
- X-menu 2nd-player MP squash: STILL UNFIXED (Nov 22). Flattening the shared vscroll template `$FF:B80B` removed the static squash but BROKE the character-list scroll (same template is cycled during smooth-scroll; the `$00` terminator truncated the table mid-scroll = game-breaking glitch). REVERTED. A safe fix must hook the copy at C2:F373 to flatten the LIVE 7E9100 table only in the status-panel REST state, never the ROM template.
- Pending features: neutral floating ATB bars under each character; HP/MP cur/total in the box; start-menu
  continuous bar (push `frame_solid` in `pz_dma`); field X-menu color-0 tint (preview-proven).
