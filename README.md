# Breakanoid

A two-mode Z80 program for Arkanoid World, older. Both choices run inside
the same machine with the stock MCU, graphics, sound and controls.

## Play

Double-click `Start-Mame.bat` in the project root or run it from Command Prompt.
You can also run the PowerShell script with the same options.

```powershell
.\Start-Mame.ps1
```

Wait for the hardware check and insert a credit (5 by default). Turn the
dial or move the mouse left for **Arkanoid**, right for **Breakanoid**.
Press 1 to start, or 2 with two credits for alternating players. Use the
normal fire button to serve. Escape exits WolfMAME.

Both program chips differ from the stock manifest. Expect two checksum
warnings from MAME. The machine's internal checks still run. To launch the
unmodified source-built game use `./Start-Mame.ps1 -Tree originals`.

Breakanoid opens with four rows of blue bricks, four empty rows, then
four rows of green. Each new band has four rows and the same four-row
gap. Bricks descend to within one empty row of the paddle. A brick takes
one hit and changes color and value as it moves down.

| Rows from the top | Color | Points |
| --- | --- | ---: |
| 1-4 | Blue | 70 |
| 5-8 | Orange | 50 |
| 9-12 | Green | 30 |
| 13-25 | Yellow | 10 |

The wall advances on a successful paddle return. Its first moves come at
returns 8, 12 and 16. From 20 it moves every other return, then every
return from 48. Each advance plays the enemy explosion sound.

Every ball starts slow. Hitting blue or orange switches it to fast for
the rest of that ball and can bring the next wall move forward. If you
miss both colors, the 30th paddle return switches the ball to fast while
keeping the usual wall schedule. Green and yellow only award points.

Hit the ceiling and the Vaus shrinks from 32 to 24 pixels for the rest of that
ball. The E pickup sound sweeps downward as the Vaus shrinks. All six
rebound angles remain available. Three lives per player, no power-ups, metal bricks, enemies, extra
lives or continues.

Every 10,000 points, the background dissolves through black while play
continues. The four Arkanoid patterns cycle from blue to green, blue maze,
red and back to blue at 40,000. Each player gets the pattern for their
own score on every serve.

## High scores

Arkanoid and Breakanoid have separate top-five tables. The high score at
the top of the screen follows the dial selection. Each qualifying player
enters initials with the dial and fire button. The attract cycle shows
Arkanoid's table followed by Breakanoid's.

Arkanoid starts with the factory scores. Breakanoid starts empty. Both
tables stay in RAM until the machine resets or the emulator exits.

## Rebuild

This machine is set up. A fresh Windows checkout needs Python 3.13,
`./tools/Setup.ps1` for sjasmplus 1.24.1, and local paths in project.json.
With your own 0.158 parent set at roms/arkanoid.7z, run
`python tools/bootstrap.py --support-only` once to prepare the local support
archive. Keep both input files untouched.

```powershell
./build.ps1 -Tree originals
./build.ps1 -SkipDeployment
python tools/test_game.py
./Start-Mame.ps1 -SmokeTest
```

Each local build places arkanoid.zip under its own src/<tree>/build
directory. Nothing is installed in MAME. Both source-only builds work with
-SkipPackaging, originals first. Rebuild locally before launching after a
source-only run. The verification report is invalidated at build start.

For reproducible analysis use `./tools/Initialize-Ghidra.ps1 -Tree originals`
and `./tools/Initialize-Ghidra.ps1 -Tree breakanoid`. These replace the
imported program. Preserve any manual work in the scripts beforehand.

- [Progressive rule evidence and adaptation](docs/PROGRESSIVE.md)
- [Tests and remaining risks](docs/VALIDATION.md)
- [Hardware map](src/originals/HARDWARE_MAP.md)
- [Game traces](src/originals/GAME_RULE_TRACES.md)
- [Variation source](src/breakanoid/asm/program.asm)
- [Arcade workflow](docs/ARCADE_WORKFLOW.md)
