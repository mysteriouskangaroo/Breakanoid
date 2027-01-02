# Speed Mode

## Selection and player state

The title loop polls MenuInput at 9333. The panel order is Arkanoid,
Speed Arkanoid, Tournament Arkanoid, Speed Tournament Arkanoid and
Breakanoid. A deliberate turn of at least 16 dial counts
changes the selection after the dial settles. Each change restarts
the description and requires a fresh Start press. Both players use
the chosen mode. Later credits remember it until reset.

Choice at C701 holds the panel index. The two timed modes use panels 1 and 3,
with record banks 2 and 4. ResetClocks sets Race for those two panels.
SelectRules maps all four Arkanoid panels to Mode 0, retaining native
stage initialization, enemies, collision, rebound angles, acceleration
and first-turn story. ResetClocks at the 9373 call site initializes Race
and both clocks once. The native player bit ED6F.1 selects the clock.

| RAM | Use |
| --- | --- |
| C6B0-C6B4 | Player 1 current lap |
| C6B5-C6B9 | Player 1 total at the start of this round |
| C6BA-C6BE | Player 2 current lap |
| C6BF-C6C3 | Player 2 total at the start of this round |
| C6C4 | Nonzero when the displayed laser balance allows firing |
| C6C5 | Previous paddle anchor for held balls |
| C6C6-C6C9 | Offscreen shadow record when slot 2 is busy |
| C6CA | Race enabled until EndSession |
| C6CB | Timing active on the current serve |
| C6CC-C6D1 | Player 1 time, remainder and pill index |
| C6D2-C6D7 | Player 2 time, remainder and pill index |
| C6D8-C6FA | Five parked seven-byte records |
| C6FB | Menu dial repeat delay |
| C6FC-C6FF | Packed decimal volleys. Low bytes for P1 and P2 followed by their high bytes |
| C708 | LaunchCount, surviving balls pending the next launch |
| C709 | NextPower, equipped paddle type pending the next serve |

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
number. TickPair stops both clocks at exactly 03:00.00. CapLap restores
the split with its exact fractional carry and AddThree adds 00C0 hex
to the packed time. RoundLife calls NewLap to save the total and zero
the next lap. AutoHatch at the 081F call site disables the original
5,400-frame trigger only in Speed Mode. OpenHatch sets C4CE to enable
the native right exit or calls the final hit at 8D4E on round 33.

The explosion at 0F3C calls DeathNotice once per lost life. DeathCost
adds ten seconds to the active lap and total, handling rollover at 60
seconds. At 02:50.00 or later the same cap calculation applies. White
sprite pairs 3E6-3EC occupy slots 9-15 during the explosion. The normal
turn cleanup clears them before READY. CheckHatch reopens the exit on
a capped replacement serve.

If the penalty reaches the limit on round 33, task 3 has already stopped
at 0F01. LossBurst lets the explosion finish, then FinalBurst clears
the sprites and continues the boss ending at 8A3D on task 4. This skips
the instruction that would stop task 4 and awards ALL before the usual
loss or player switch, even on the last life.

## Game rules

RoundLife at 954B adds one to ED71 on the transition to another board.
ClearReward requests sound 10 hex (1UP) once and stores the equipped
type from C659, even when another pill is falling. SaveBalls counts the
live slots. The hatch path at 0D48 captures that count before slot cleanup.
A later count of zero leaves this saved value intact.

These two pending bytes belong to a single uninterrupted round transition.
RestorePower consumes NextPower at the serve. EquipPower restores C463
and C658-C659 without running a pickup or adding laser ammo. For DOH
(ED72 = 32) it discards both pending values and equips the normal Vaus.
There is no ammo display or laser access in that round.

One ball stays parked until the serve. LaunchExtras consumes LaunchCount
when Timing starts and splits into two or three distinct headings if needed.
A death does not stage a new transition.

The normal life display draws up to five spare icons. All earned lives
are kept in the counter. LifePolicy skips score-based bonuses. At 9B74
ContinueGate forces the existing return at 9B79 even with continues
enabled in the DIP settings.

## Pill order and preview

The active clock's sixth byte is a zero-based index into E, C, D, L.
NextPill at 04FC reads this byte without changing it. If the index selects
D with three balls, the effective index is L. PreviewCount uses the pending
launch count while parked and the actual flags at C46B-C46D after release.
StartPreview at 5DDC runs at the serve for rounds 1 through 32. It saves
the fifteen tile pairs in columns 11-25 to C710-C72D, shared with the
inactive Breakanoid lower grid.
The first attribute doubles as the visible flag. The four NEXT letters
at E27E use the native font over the matching tiles of the current floor.
PreviewFrame updates the face-up pill at E13E and E0FE only in play.
HidePreview restores all fifteen pairs at a loss or clear. The timer
interrupt cannot draw a preview during the story or credits.

DrawAmmo at 4E71 draws a red L in columns 11-12, a multiplication
symbol in column 13 and four decimal digits in columns 14-17. FloorInk
samples column 18. Columns 0-9 remain available for spare lives.
A positive balance remains visible with any paddle power. At zero,
HideAmmo restores seven floor tiles. No sprite slots are consumed.

Rechecking the effective index every frame lets the preview
return to D after a drain. Only EmitRacePill advances the saved cursor,
using the emitted index plus one modulo four. NewLap, the three-minute
cap and ResetPowers leave both players' indices alone.

ColorGate at 5916 routes Speed Mode to the ordinary destruction path
regardless of the color's eligibility bit, score or multiball state.
BrokenCell at 5994 also receives the final silver hit. Gold and partial
silver hits have already returned. A ball or laser break with C658 bit 7
clear starts the normal capsule at 52A4 immediately. The bit blocks
further drops until a catch or miss. The E2 door trigger is excluded.
Classic keeps its original eligibility and effect dispatch.

The Speed Mode pill uses slot 9 to leave the three ball records intact.
The shadow goes in slot 2 when free. While a paddle power or transition
uses that space, the shadow is kept outside the sprite list. The pill
continues its normal rotation, fall and catch tests. PickupPolicy at
7FBF lets E, C or L change C463 while preserving active multiball flags.
For D, CheckTriple calls the capsule cleanup at 53EB before the native
power replacement path can release held balls or change the Vaus.
It then refills the live slots, leaving the equipped power and ammo intact.
HeldOffset follows the previous paddle position for each caught ball.
Native motion processes slots 3, 2, 1. The first held ball used to consume
the fire edge at 1130. ReleaseSticky now stores that edge and clears
C448, C454 and C460 together when Race is active and C659 is Catch.
It leaves the headings, live flags and running timer alone. A timeout
bypasses that call, so each hold can expire independently.
RefillBalls uses the native split with one survivor. With two, AddThird
copies one ball into the empty slot with a neighboring heading.

LaserService waits until Timing is set so the launch button cannot
fire the carried laser while the ball is parked. LaserGate blocks new
volleys when the supply runs out. CountShot
runs at 519B after an accepted fire input. Both beams belong to one
volley. Dry presses and the second collision probe cost nothing. After
the last volley, LaserService waits for both shot slots to finish and
restores the normal paddle without cancelling any falling pill.

ReadStock selects the current player's two packed decimal bytes via
ED6F bit 1. Each L credits ten volleys up to 9999. ChangeStock spends one
by adding 9999 and discarding carry. ResetPowers only clears the display
cache. ResetStock clears both balances once per game. Each new ordinary
serve restores the saved amount regardless of the active power.

## Records

The original results routine stores a one-based round or FF for ALL.
At A12B, RankResult leaves ALL times untouched. On a loss, FailedLap
sets the active LAP to 03:00.00 and restores the saved split plus those
three minutes. RankResult then adds three minutes for each later round
(32 minus zero-based ED72). A failure on round 33 adds no later rounds
and cannot trigger ALL. The maximum total is 099:00.00.

Complementing the packed time and centiseconds makes faster times sort
first in the game's descending three-byte comparison at A139. Zero keys
are empty. The native round byte and three initials stay in each row.
SelectBanks parks the five time records separately and restores the
appropriate score table on leaving Speed Mode. The three score banks
retain their own HUD best values.

## Stage storage

Both campaigns use the compact representation. See [Tournament](TOURNAMENT.md) for the alternate layouts. The 33 little-endian
pointers at 0FE0 select a packed stream. The loader at 9715 uses
ExpandGrid to write 234 cells into the active player's grid before
the native silver conversion.

Values 00 through 1E and FF represent individual cells. Tags 83 through
FE specify a copy length in the low seven bits followed by the backward
distance. Forward copies may overlap. A 7F terminates each stream.
The build decodes the assembled streams and verifies every restored
layout against the canonical assembly output. See [local verification](VALIDATION.md).
