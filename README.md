# Breakanoid

A three-mode Z80 program for Arkanoid World, older. All three run inside
the same machine with the stock MCU, sound and controls.

## Play

Double-click `Start-Mame.bat` in the project root or run it from Command Prompt.
You can also run the PowerShell script with the same options.

```powershell
.\Start-Mame.ps1
```

Insert a credit (5 by default) after the hardware check. The selected
game has a full-color illustration and a yellow name. The other two
panels are grey. After reset the first choice is **Arkanoid**. Later
credits open on the last game you started. Turn the dial deliberately
to select **Arkanoid**, **Speed Mode** or **Breakanoid**. A short
description appears from left to right below the panels and stays
visible until you change games.

Release Start if held, then press 1 for one player or 2 with two credits
for alternating players. Both players use the selected mode. Use the
normal fire button to serve. Escape exits WolfMAME.

The local build adds two white sprite pairs, 83 menu tiles,
HUD graphics and two sets of rotating pill graphics. Expect checksum warnings from MAME for IC17,
IC16 and the three graphics chips IC64, IC63 and IC62.
The machine's internal checks still run. To launch the
unmodified source-built game use `./Start-Mame.ps1 -Tree originals`.

## Speed Mode

Play the original 33 rounds with **TOTAL** for the run and **LAP** for
the current round. Both clocks are separate for each player. Timing
starts on launch, including an automatic serve. The clock pauses between
rounds and lives, and while the other player plays. A catch during a rally
keeps the clocks running. Losing a life preserves the current lap.

Losing the last ball in play adds **10 seconds** to the lap and total.
The white **10S PENALTY FOR DEATH** notice appears during the explosion
and clears before the next turn. The lap stops at **03:00.00**, even if
the penalty would take it higher.

At the limit both clocks hold. On rounds 1 through 32, move the Vaus
through the open hatch on the right to advance. If a death takes you to
the limit, the hatch opens on your next serve. Round 33 ends with the
boss explosion and **ALL**, including when the penalty reaches the limit
on your last life.

Each round clear gives one extra life for the next round. There are no
score-based extra lives and **no continues**, regardless of cabinet settings.

**NEXT** appears at the bottom right from the serve until the ball is lost or the board clears. The boss has no pills or preview. When no pill is falling,
breaking any brick releases it, including the final hit on a grey brick.
Laser breaks count too. Gold bricks do not break. Each player keeps their
own place in the cycle across rounds and lives. The cycle advances on
release, even if the player misses the pill.

| Order | Pill | Effect |
| --- | --- | --- |
| 1 | E, Extend | Widens the Vaus. |
| 2 | C, Catch | Holds returning balls on the Vaus until release or timeout. |
| 3 | D, Disruption | Restores one or two balls to three. With three balls, the next drop skips to L. |
| 4 | L, Laser | Activates the laser and adds ten paired volleys to your balance. |

The red **L** and four digits beside **NEXT** show the volleys you
have left, even with a different power active. A new life or round keeps
your balance. Collect another L to fire again. For example, saving nine
volleys gives you 19 on the next pickup. At zero the counter disappears
and the Vaus returns to normal.

E, C and L replace the active paddle power and keep all live balls.
With D next and three balls in play, NEXT shows L. Losing a ball before
breaking the next brick puts D back in the preview.

After the last life, each unfinished round counts as three minutes. The
failed lap displays **03:00.00** and counts once in the total. If you lose on round 31,
your final time is the first 30 rounds plus nine minutes. Clearing round 33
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
gap. Bricks stop three empty rows (24 pixels) above the paddle. A brick takes
one hit and changes color and value as it moves down.

| Rows from the top | Color | Full Vaus | Small Vaus |
| --- | --- | ---: | ---: |
| 1-4 | Blue | 70 | 90 |
| 5-8 | Orange | 50 | 70 |
| 9-12 | Green | 30 | 50 |
| 13-23 | Yellow | 10 | 30 |

Every serve starts at rank zero. With one ball, each paddle return
adds one rank up to **52**. Rank alone sets the speed of every ball.
Brick colors affect scoring and pill drops only.

| Rank | Ball speed | Meter |
| --- | --- | --- |
| 0-4 | 5 | Green |
| 5-28 | 6 | Yellow, F at 26 |
| 29-45 | 7 | Orange, R at 41 |
| 46-52 | 8 | Red |

The three fixed ticks mark speed increases. F and R mark pill unlocks.

| Wall movement | Rank at the drop |
| --- | --- |
| First drop | 5 |
| Every fourth return | 9, 13 |
| Every third return | 16, 19, 22, 25, 28, 31 |
| Every second return | 33, 35, 37, 39, 41, 43, 45, 47, 49, 51 |
| Every return | 52 (maximum) |

Triple gives you five returns until the next drop. Each paddle contact
counts, even when several balls bounce on the same frame.

| Rank | One ball | Two balls | Three balls |
| --- | ---: | ---: | ---: |
| 0-4 | 5 | 5 | 5 |
| 5-12 | 4 | 4 | 5 |
| 13-30 | 3 | 4 | 5 |
| 31-50 | 2 | 4 | 5 |
| 51-52 | 1 | 4 | 5 |

Losing a ball caps the current countdown at the new maximum. At rank 42,
losing the third ball with five left changes the count to four. With
three left it stays at three. Losing the second ball caps it at two.
Freeze takes priority until its tenth return. Each drop plays the enemy
explosion sound.

All pills use the original eight-frame rotation, size and fall speed.
Break **20 bricks** to earn a pill. Every color counts, including yellow.
If the 20th brick is yellow, the next blue, orange-red or green brick
releases the pill. Further yellow hits hold that one pill in reserve.
The count pauses while a pill falls. After a catch, a miss or a new
serve, the next pill takes 20 more breaks. Before rank 26, only Triple
can drop. If several balls are in play, the earned pill waits for an
eligible break after you return to one ball or reach rank 26.

| Pill | Effect |
| --- | --- |
| Red R | Drops only at rank **41 or higher**. Reduces rank by 10. At maximum this takes you from rank 52 to 42 and from speed 8 to 7. Plays the laser sound. |
| Blue F | Available from rank **26**. Resets both the snowflake and drop counters to **10**. Rank stays frozen through the tenth return, when the wall moves. Plays the gold brick sound. |
| Cyan D | Splits one ball into three. During multiball, F can drop from rank 26 and R joins it at rank 41. |

The bottom row appears with **GET READY**. The Vaus icon shows spare lives. It starts at **2** and shows **0** on
the last ball. Read the leading edge of the meter for ball speed.
The green, yellow, orange and red bands show the four speeds. The first
speed increase also shortens the normal wall interval from five to four
returns. A deeper shade marks the next interval changes at ranks 13,
31 and 51, when the wall starts moving every three, two and one returns
respectively. The white arrow and digits show the actual returns left
until the next drop, including multiball and Freeze.

During Freeze the meter turns ice blue and a snowflake replaces
**RANK**. Catching another F at 03 puts both counters back at 10.
The final frozen return moves the wall and keeps your rank. With one
ball at rank 42, for example, the next return reaches 43 and moves the
wall again.

Breaking the last brick earns **one extra life**, plays the 1UP sound
and adds **10 points per brick** for that player up to **+90**.
The **BONUS** brick shows the combined bonus, including up to 20 extra
points for a small Vaus. The total can never exceed **+90**. With +80
earned, the small Vaus adds 10. With +90 earned, either paddle gets
the same bonus. Further clears still earn a life.

On the **next paddle return**, the original
104 bricks come back and your rank is halved, rounded down. Even the maximum
rank of 52 drops to 26. The new rank sets speed 5 or 6. That return
replaces the usual rank increase and wall drop. A last brick lost to a
wall drop or a miss gives no bonus or refill.

Hit the ceiling and the Vaus shrinks from 32 to 24 pixels for the rest of that
life. The E pickup sound sweeps downward as the Vaus shrinks. Both bonuses leave the
bottom row visible. All six rebound angles remain available.

Each player starts with three lives. Only all-clears earn extra lives.
There are no metal bricks, enemies or continues. Losing the last ball of a life clears only
occupied cells in row 23. Everything higher stays in place. If the last
row is empty, the board stays unchanged.

Each player starts on blue. On the paddle return after an all-clear,
the next background appears from the top down. The first clear brings
green, the second the blue maze and the third red. Red stays for the
rest of that player's game. The change pauses near any ball and while
the wall moves. If the last ball misses before the return, the new
pattern and opening wall appear on that player's next serve.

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
directory. These commands leave installation separate. After the full suite
passes, the local project workflow replaces the installed variation ZIP
without a backup and verifies the installed copy. Both source-only builds work with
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
