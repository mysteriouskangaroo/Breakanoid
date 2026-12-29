# Breakanoid

A three-mode Z80 program for Arkanoid World, older. All three run inside
the same machine with the stock MCU, sound and controls.

## Play

Double-click `Start-Mame.bat` in the project root or run it from Command Prompt.
You can also run the PowerShell script with the same options.

```powershell
.\Start-Mame.ps1
```

Wait for the hardware check and insert a credit (5 by default). Turn the
dial or move the mouse right to step from **Arkanoid** to **Breakanoid**
to **Speed Mode**. Turn left to go back. A yellow box marks your choice.
Press 1 to start, or 2 with two credits for alternating players. Use the
normal fire button to serve. Both players use the selected mode.
Escape exits WolfMAME.

The local build assembles six white sprite pairs from the supplied font
and adds eight menu border tiles.
Expect checksum warnings from MAME for IC17, IC16 and the IC64 graphics
chip. The machine's internal checks still run. To launch the
unmodified source-built game use `./Start-Mame.ps1 -Tree originals`.

## Speed Mode

Play the original 33 rounds with **TOTAL** for the run and **LAP** for
the current round. Both clocks are separate for each player. Timing
starts on launch, including an automatic serve. The clock pauses between
rounds and lives, and while the other player plays. A catch during a rally
keeps the clocks running. Losing a life preserves the current lap.

Each round contributes at most **10:00.00**. At the cap you can keep
playing. Both clocks hold until you clear the round. The next round
starts at zero on the lap clock and keeps your running total.

Each round clear gives one extra life for the next round. Drops repeat
**Extend, Catch (sticky), Disruption (triple ball)**. Each player has a
separate drop sequence. Missing a pill still advances the sequence.
There are no score-based extra lives and **no continues**, regardless of
the cabinet setting.

After the last life, each unfinished round counts as ten minutes. This
replaces the partial time for the current round. If you lose on round 31,
your final time is the first 30 rounds plus 30 minutes. Clearing round 33
earns **ALL** with no penalty.

## Breakanoid

Breakanoid goes straight to **GET READY** on the playfield. In a two-player
game the active player number appears underneath.

Move the Vaus freely while you wait. **Press fire to serve.** The ball
appears halfway down the field at a random horizontal position and heads
toward you at an angle. It passes through bricks until you return it.
That first bounce counts as return one. A miss costs a life. Breakanoid
waits for fire on every life. Arkanoid and Speed Mode keep their original
paddle serves and automatic launch.

The opening wall has four rows of blue bricks, four empty rows, then
four rows of green. Each new band has four rows and the same four-row
gap. Bricks descend to within one empty row of the paddle. A brick takes
one hit and changes color and value as it moves down.

| Rows from the top | Color | Full Vaus | Small Vaus |
| --- | --- | ---: | ---: |
| 1-4 | Blue | 70 | 90 |
| 5-8 | Orange | 50 | 70 |
| 9-12 | Green | 30 | 50 |
| 13-25 | Yellow | 10 | 30 |

Every ball starts slow with the counter at zero. Each paddle return adds
one. Orange and blue bricks speed up the ball immediately. If the counter
is below 29, the next return counts as 29 and moves the wall down once.
Without a fast brick, the ball speeds up on return 29. Green and yellow
leave the speed alone. Later fast hits never restart the sequence.

| Ball | Wall drops at these counts |
| --- | --- |
| Slow, every fourth return after 8 | 8, 12, 16, 20 |
| Slow, every third return | 23, 26 |
| First fast drop | 29 |
| Fast, every third return | 32, 35, 38, 41, 44 |
| Fast, every second return | 46, 48, 50, 52, 54, 56, 58, 60, 62, 64 |
| Fast, every return | 65 onward |

Each advance plays the enemy explosion sound.

Hit the ceiling and the Vaus shrinks from 32 to 24 pixels for the rest of that
ball. The E pickup sound sweeps downward as the Vaus shrinks. **BONUS +20**
appears opposite the lives and every brick pays 20 extra points until you
lose the ball. All six rebound angles remain available.

Three lives per player, no power-ups, metal bricks, enemies, extra lives
or continues.

Every 10,000 points, the background dissolves through black while play
continues. The four Arkanoid patterns cycle from blue to green, blue maze,
red and back to blue at 40,000. Each player gets the pattern for their
own score on every serve.

## High scores

Each mode has its own top five. The best score or time follows the dial
selection. Qualifying players enter initials with the dial and fire button.
The attract cycle shows all three tables.

Arkanoid starts with the factory scores. Breakanoid starts at **10,000**
and omits rounds. Speed Mode starts empty and ranks the lowest total
time first in **mmm:ss.cc**, with the round reached or **ALL**.
Records stay in RAM until the machine resets or the emulator exits.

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

- [Speed Mode implementation](docs/SPEED_MODE.md)
- [Progressive rule evidence and adaptation](docs/PROGRESSIVE.md)
- [Tests and remaining risks](docs/VALIDATION.md)
- [Hardware map](src/originals/HARDWARE_MAP.md)
- [Game traces](src/originals/GAME_RULE_TRACES.md)
- [Variation source](src/breakanoid/asm/program.asm)
- [Arcade workflow](docs/ARCADE_WORKFLOW.md)
