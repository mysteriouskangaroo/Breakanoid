# Speed Mode

## Selection and player state

The title loop polls MenuInput at 9333. The first nonzero dial delta
moves one position. Continuous motion repeats after a short delay.
Highlight outlines the selection using eight originally blank IC64 tiles.
MenuTile suppresses those slots when drawing the logo. The original start
inputs still select player count.

Choice at C701 selects the record bank and is shared for the game.
SelectRules maps both Arkanoid and Speed Mode to Mode 0, retaining native
stage initialization, enemies, collision, rebound angles, acceleration
and first-turn story. ResetClocks at the 9373 call site initializes Race
and both clocks once. The native player bit ED6F.1 selects the clock.

| RAM | Use |
| --- | --- |
| C6B0-C6B4 | Player 1 current lap |
| C6B5-C6B9 | Player 1 total at the start of this round |
| C6BA-C6BE | Player 2 current lap |
| C6BF-C6C3 | Player 2 total at the start of this round |
| C6CA | Race enabled until EndSession |
| C6CB | Timing active on the current serve |
| C6CC-C6D1 | Player 1 time, remainder and pill index |
| C6D2-C6D7 | Player 2 time, remainder and pill index |
| C6D8-C6FA | Five parked seven-byte records |
| C6FB | Menu dial repeat delay |

Speed Mode reuses the inactive Breakanoid background workspace. ResetClocks
clears these slots and both player clocks at game start. Record storage
starts at C6D8 and stays outside the clear range.

## Timing

RaceFrame at the 099A call site runs the original three-slot drain
detector before arming on C448 reaching zero. Catching the ball later
leaves the latch set. StepTimer checks EF62 and the remaining bricks
ED83, or the boss flag ECFD on round 33. This second check covers the
MCU returning from the frame loop before the movement path on a clear.

FrameUI calls DisplayHUD at 23C5. A frame spans 384 by 264 pixel clocks
at 6 MHz, exactly 1056/625 centisecond. TickClock adds one centisecond
and carries the remaining 431 units forward, including across serves.
The two-byte big-endian field stores minutes times 64 plus seconds.
A byte holds centiseconds and a little-endian word holds the remainder.
Only the total clock has a sixth byte for the next pill index.

DisplayHUD puts TOTAL and LAP on opposite sides of the active player
number. TickPair advances both counters while the lap is below 10:00.00.
On the crossing frame, RestoreStart retrieves the exact prior total and
AddTen adds 0280 hex to its packed time. This limits the contribution to
exactly 600 seconds even when the last tick crosses by a fraction of a
centisecond. The cap leaves the native game running. Losing a life or
switching players preserves the lap. RoundLife calls NewLap on advance
to save the total with its fractional carry and zero the active lap.

## Game rules

RoundLife at 954B adds one to ED71 on the transition to another board.
The normal life display draws up to five spare icons. All earned lives
are kept in the counter. LifePolicy skips score-based bonuses. At 9B74
ContinueGate forces the existing return at 9B79 even with continues
enabled in the DIP settings.

Native score arithmetic remains internal because the drop gate at 5916
uses the active player's low score byte. The HUD and rankings use only
time. At 598C ChoosePill substitutes IDs 2, 3 and 6 in order after the
stock eligibility checks. EmitPill at 52AC advances the cursor when the
game sets the in-flight bit. Skipped drops preserve the cursor. A missed
pickup counts as an emission.

## Records

The original results routine stores a one-based round or FF for ALL.
RankResult at A12B restores the total at the start of the failed round,
then adds ten minutes for each unfinished round. With zero-based ED72 the
count is 33 minus ED72. This charges the current round only once and gives
a maximum result of 330:00.00. ALL keeps the timed finish.

Complementing the packed time and centiseconds makes faster times sort
first in the game's descending three-byte comparison at A139. Zero keys
are empty. The native round byte and three initials stay in each row.
SelectBanks parks the five time records separately and restores the
appropriate score table on leaving Speed Mode. The two score banks
retain their own HUD best values.

## Stage storage

Twelve layouts use a compact representation to make room within the
existing sockets. The 33 little-endian pointers at 0FE0 select a packed
stream or zero for native loading. At 9715 ExpandGrid writes 234 cells
into the current player's grid before the original silver conversion and
the blank-span restoration at 9739. The original MCU pointer remains
in use on boards with a zero directory entry.

Values 00 through 1E and FF represent individual cells. Tags 83 through
FE specify a copy length in the low seven bits followed by the backward
distance. Forward copies may overlap. A 7F terminates each stream.
The build decodes the assembled streams and verifies every restored
layout against the canonical assembly output. See [local verification](VALIDATION.md).
