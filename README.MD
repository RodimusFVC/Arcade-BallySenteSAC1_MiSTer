<p align="center">
  <img src="Useful Information/ChickenShift.png" width="260">
  <img src="Useful Information/GimmeABreak.png" width="260">
  <img src="Useful Information/GoalieGhost.png" width="260">
  <img src="Useful Information/GrudgeMatch.png" width="260">
  <img src="Useful Information/HatTrick.png" width="260">
  <img src="Useful Information/MiniGolf.png" width="260">
  <img src="Useful Information/NameThatTune.png" width="260">
  <img src="Useful Information/NightStocker.png" width="260">
  <img src="Useful Information/OffTheWall.png" width="260">
  <img src="Useful Information/RescueRaider.png" width="260">
  <img src="Useful Information/SenteDiagnosticCartridge.png" width="260">
  <img src="Useful Information/ShrikeAvenger.png" width="260">
  <img src="Useful Information/SnacksNJaxon.png" width="260">
  <img src="Useful Information/SnakePit.png" width="260">
  <img src="Useful Information/Spiker.png" width="260">
  <img src="Useful Information/Stocker.png" width="260">
  <img src="Useful Information/Stompin.png" width="260">
  <img src="Useful Information/StreetFootball.png" width="260">
  <img src="Useful Information/TeamHatTrick.png" width="260">
  <img src="Useful Information/Toggle.png" width="260">
  <img src="Useful Information/TrivialPursuitAllStarSportsEdition.png" width="260">
  <img src="Useful Information/TrivialPursuitBabyBoomerEdition.png" width="260">
  <img src="Useful Information/TrivialPursuitGenusIIEdition.png" width="260">
  <img src="Useful Information/TrivialPursuitThinkTankGenusEdition.png" width="260">
  <img src="Useful Information/TrivialPursuitVolumenIIISpanishMaibesaLicense.png" width="260">
  <img src="Useful Information/TrivialPursuitYoungPlayersEdition.png" width="260">
</p>

<h1 align="center">Bally/Sente SAC-1 FPGA Core</h1>

<p align="center">
  Arcade hardware implementation for MiSTer FPGA
</p>

---

## Overview

FPGA implementation of the **Bally/Sente SAC-1** (Sente Arcade Computer, 1984–1987): the cartridge-based system behind
Chicken Shift, Snake Pit, Mini Golf, Stocker, Snacks'n Jaxson, the Trivial Pursuit editions and the later Bally Midway
titles Grudge Match and Rescue Raider. A 6809E CPU board with a 4bpp framebuffer and 40 sprites, and the Sente 6VB sound
board: a Z80 driving six CEM3394 analog synthesizer voices and an MM5837 noise source. Shrike Avenger adds its 68000
co-processor board. One core runs them all; the `.mra` you launch selects the game and its cartridge hardware.

This core targets MiSTer FPGA and aims for accurate gameplay behavior, video timing, and sound reproduction.

---

## Core Information

| Field        | Value |
|--------------|--------|
| Core Name    | BallySenteSAC1 |
| Developer    | Bally/Sente, Bally Midway |
| Players      | 1–4, depending on the game |

## Games

26 games, plus 14 other versions in `_alternatives`:

| Game | Year | Genre | MAME set | Other versions (`_alternatives`) |
|------|------|-------|----------|----------------------------------|
| Chicken Shift | 1984 | Puzzle | `cshift` | – |
| Gimme A Break | 1985 | Sports | `gimeabrk` | – |
| Goalie Ghost | 1984 | Sports | `gghost` | – |
| Grudge Match | 1987 | Fighting | `grudge` | Grudge Match (V00.80, Prototype), Grudge Match (V00.90, Italy, Location Test) |
| Hat Trick | 1984 | Sports | `hattrick` | – |
| Mini Golf | 1985 | Sports | `minigolf` | Mini Golf (10/8/85), Mini Golf (11/25/85), Mini Golf (Cocktail, 10/18/85) |
| Name That Tune | 1986 | Quiz | `nametune` | Name That Tune (Bally, 3/23/86) |
| Night Stocker | 1986 | Sports | `nstocker` | Night Stocker (8/27/86) |
| Off The Wall | 1984 | Ball & Paddle | `otwalls` | – |
| Rescue Raider | 1987 | Shooter | `rescraid` | Rescue Raider (Stand-Alone) |
| Sente Diagnostic Cartridge | 1984 | Utility | `sentetst` | – |
| Shrike Avenger | 1986 | Shooter | `shrike` | – |
| Snacks'n Jaxson | 1984 | Maze | `snakjack` | – |
| Snake Pit | 1984 | Maze | `snakepit` | Snake Pit (9/14/84) |
| Spiker | 1986 | Sports | `spiker` | Spiker (5/5/86), Spiker (Earliest) |
| Stocker | 1984 | Sports | `stocker` | – |
| Stompin' | 1986 | Maze | `stompin` | Stompin' (Prototype) |
| Street Football | 1986 | Sports | `sfootbal` | – |
| Team Hat Trick | 1985 | Sports | `teamht` | – |
| Toggle | 1985 | Puzzle | `toggle` | – |
| Trivial Pursuit (All Star Sports Edition) | 1984 | Quiz | `triviasp` | – |
| Trivial Pursuit (Baby Boomer Edition) | 1984 | Quiz | `triviabb` | – |
| Trivial Pursuit (Genus II Edition) | 1984 | Quiz | `triviag2` | – |
| Trivial Pursuit (Think Tank - Genus Edition) | 1984 | Quiz | `triviag1` | Trivial Pursuit (Think Tank - Genus Edition) (12/14/84) |
| Trivial Pursuit (Volumen III, Spanish, Maibesa License) | 1987 | Quiz | `triviaes` | Trivial Pursuit (Volumen II, Spanish, Maibesa License) |
| Trivial Pursuit (Young Players Edition) | 1984 | Quiz | `triviayp` | – |

---

## Controls

Default MiSTer gamepad mapping:

| Games | D-Pad / Left Stick | Right Stick | A | B | X | Y | Select | Start | Right Shoulder | Left Shoulder |
|-------|--------------------|-------------|---|---|---|---|--------|-------|----------------|---------------|
| Chicken Shift | Move (8-way) | – | Fire | Button 2 | – | – | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Hat Trick, Team Hat Trick, Toggle | Move (8-way) | – | Fire | – | – | – | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Gimme A Break, Mini Golf, Snacks'n Jaxson, Spiker | Trackball | – | Fire | – | – | – | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Goalie Ghost | Trackball | – | Fire | Button 2 | – | – | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Grudge Match, Stocker | Dial | – | Fire | – | – | – | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Night Stocker | Gun crosshair | – | Fire | – | – | – | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Shrike Avenger | Analog stick | – | Button 1 | Button 2 | Button 3 | Button 4 | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Street Football | Analog stick | – | Fire | – | – | – | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Stompin' | Stomp pad (8 directions) | – | Fire | – | – | – | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Name That Tune | – | – | Red | Yellow | Green | Blue | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Trivial Pursuit (all editions) | – | – | Green | Red | – | – | Insert Coin | 1 Player Start | 2 Player Start | Pause |
| Rescue Raider | Move (8-way) | Aim | Aim Right | Aim Down | Aim Up | Aim Left | Insert Coin | 1 Player Start | Fire | Pause |
| Snake Pit, Sente Diagnostic Cartridge | Move (trackball) | Whip (joystick) | Whip Right | Whip Down | Whip Up | Whip Left | Insert Coin | 1 Player Start | Fire | Pause |
| Off The Wall | Joystick (8-way) | Dial | Dial Right | – | – | Dial Left | Insert Coin | 1 Player Start | 2 Player Start | Pause |

Analog controls: a trackball or dial also follows the mouse (player 1) and a spinner; player 2 uses the second pad's left
stick. Night Stocker's crosshair follows the mouse, the left stick or the D-pad of pad 1; its dial is player 2's. Stompin's
eight pad buttons are the D-pad's eight directions or the numeric keypad. Shrike Avenger's fifth button has no default
key (assign it in the MiSTer menu).

---

## Features

- Arcade-accurate CPU timing: 6809E main CPU, Z80 sound CPU, 68000 on Shrike Avenger
- Sente 6VB sound board: six CEM3394 analog synthesizer voices and the MM5837 noise source, modeled in the core
- 40 sets on one core: the plain SAC-1 cartridges and the Team Hat Trick, Grudge Match, Night Stocker / Street Football /
  Stompin' / Name That Tune, Spiker, Shrike Avenger and Rescue Raider hardware
- NVRAM saving: the games' NOVRAM (high scores, bookkeeping, settings) is saved by the MiSTer NVRAM support
- Trackball, dial, analog stick and light-gun games playable with the mouse, analog sticks or a spinner
- Artwork versions of the `.mra` files in `_artwork`
- Flip Screen option: the whole picture turned 180° in the core (HDMI and analog)
- MiSTer-compatible .mra provided
- Verified ROM definitions with checksums

---

## ROM Requirements

ROM files are **not included**.

To use this arcade core, you must provide legally obtained ROM files.

To simplify setup:

- `.mra` files are provided in the **Releases** section.
- The `.mra` specifies all required ROM files along with checksums.
- The ROM `.zip` filename corresponds to the naming convention used by the MAME project.
- Every game also needs MAME's `sente6vb.zip` (the Sente 6VB sound board ROM) in the same folder.

For setup instructions and environment configuration, refer to:

MiSTer Arcade ROM guide:  
https://github.com/MiSTer-devel/Main_MiSTer/wiki/Arcade-Roms

---

## Installation

1. Copy the core `.rbf` file to your MiSTer `/_Arcade/cores` folder.
2. Copy the `.mra` files to your MiSTer `/_Arcade` folder, including the `_alternatives` folder (other versions of
   the games).
3. Place the appropriate ROM `.zip` files, and `sente6vb.zip`, in your `/games/mame` directory.
4. Launch the core from the MiSTer Arcade menu.

---

## Legal Notice

This project contains **no copyrighted game data**.

Users are responsible for obtaining and using ROM files in accordance with applicable laws.

Do not request ROM files in issues or discussions.

---

## Credits

FPGA core development: RodimusFVC  
Original arcade games © Bally/Sente, Bally Midway
