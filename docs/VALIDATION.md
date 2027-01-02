# Local verification

WolfMAME 0.256, Arkanoid World older. The local builds used Python 3.13.2
and SjASMPlus 1.24.1. Ghidra 12.2 imported the source-built 48 KiB CPU view
for each tree. Remaining unidentified ranges are explicit data. See
src/breakanoid/BASELINE.json for the original source and archive identity.

## Build and package

The local variation build passed. The variation changes
IC17 and IC16, two blank lettering pairs in IC64, 83 menu tiles in the second graphics bank,
plus 26 counter and spacer tiles, six RANK tiles, 44 meter tiles, three BONUS tiles and
two laser symbols, seven white penalty sprite pairs, 16 floor-matched NEXT tiles and sixteen rotating pill pairs
across the three graphics chips. The hidden IC16 tail,
MCU and PROMs are unchanged. WolfMAME reports five checksum differences
against the stock manifest. The original support archive remains unchanged.

A separate seeded run exercised NEXT on all four floor palettes and returned to the first pattern on round five.
WolfMAME screenshots show the selected illustration in color and both
other panels in grey, white GET READY sprites with the full bottom row, the red L and four digits, the active player's
timer and the Speed Mode records with round numbers or ALL.

All sixteen R and F frames matched the original D silhouette in a local
pixel mask check. The D graphics remained byte-identical in all planes.
The race and pills tests checked the same D base pair and palette.

The variation assembles twice. The first pass computes additive compensation
for each modified 4 KiB page, avoiding additional FF bytes. The final pass
requires all twelve sums, the MCU sum and FF count (0B and 57 modulo 256),
duplicate code comparisons, vector entries, approved change spans and chip
sizes to agree. The build verifies each ZIP member and checks the package
identity after boot. Generated reports are under each tree's build directory.

Tested variation ZIP SHA-256
`fd39baaff78428ba4d6f66cc6ba57f4a22f5d399da69c2f75b3f298875fbd677`.

## Local emulator results

All 31 scenarios passed on the same package. See
src/breakanoid/build/game-tests.json for the binding to the archive and
test scripts. The smoke, menu, field and wide cases use cabinet inputs.
Other scenarios seed RAM inside the emulator to target specific game states.

| Test | Coverage |
| --- | --- |
| menu | Held Start through coin-up, dial wrap, 15-count bump, deliberate 16-count step, settling time, all three illustrated panels, bank switching, stationary text checked character by character across both lines, mode changes, two credits and a fresh 2P Start. Lives, ranks and times check the remembered choices across games. |
| race | Checked all three panel selections, no preview during the opening story or after game over, NEXT on the first two floors, exact floor restoration at the transition, paddle serve, launch and fractional timing, E C D followed by L as the first pill of round two, no score bonus, round transition, life award, final loss on round 2 with 96 minutes added to the completed round and return to attract with continues enabled in the DIP shadow |
| speedpills | Seeded breaks and catches with enemies held out of the shot lanes. Checked gold and partial silver exclusions, final silver emission, one falling pill, ten paired volleys, floor restoration on expiry, nine shots retained on power change and 19 after the next L, a laser-triggered drop, simultaneous sticky catches, E C L during multiball, NEXT, D skip and refill from two to three |
| relay | Seeded 099:59.99 and P1 pill position, checked rollover, ten-second penalties for both players, separate clocks, pill previews and P1 balance of 0142 on return |
| times | Two last-life drains on rounds 1 and 31, both failed laps showing 03:00.00, 99 and 9 minutes added to completed rounds, fastest first after both players entered initials, restored all three bests from the menu |
| lap | Seeded the second lap at 02:59.99 and checked a two-centisecond tick, 03:00.00 cap, preservation of the first round fraction, dial movement through the open hatch, round 3 reset and relaunch |
| penalty | Drained at 02:55. Checked the suppressed early trigger, white notice, capped time and open hatch on the next serve |
| bosslimit | Reached 03:00 during round 33. Checked the boss defeat flag, paused ending and ALL |
| bossloss | Verified a last-life drain early in round 33 sets LAP to 03:00.00, charges one round and keeps the round number instead of ALL |
| bosscost | Lost the final life at 02:55 in round 33. Checked the notice, capped time, ending and ALL |
| finish | Seeded a round 32 clear and signalled the boss defeat through ECFD after manual launch. Checked that the boss and ending have no preview, the clock through the native ending, unpenalized time and ALL on the table |
| smoke | Attract, credit, stock paddle serve, 78 bricks including silver, first hit and score |
| serve | Waited beyond normal launch, varied the timing of 96 fire presses by rearming the hold and hiding the sprite between samples. Saw 56 horizontal positions and all seven headings. The last ball crossed two seeded rows in the upper and lower grids without contact, scored after its first return and reset on loss. |
| pills | Counted two complete 20-brick intervals. Triple changed 2 to 5 and preserved 5 and 10. Checked the actual drop on returns 5 and 10. Verified yellow in both grids, a deferred release on green, immediate orange-red release on break 20 and a paused count during flight. Checked native rotation timing across all eight frames, shadows, no short paddle text with three balls and a pill active, D trajectories, R and F during multiball, no D with two or three balls, laser and gold sound requests, 600 idle frames without consuming Freeze, three simultaneous contacts, a second pickup resetting both counts to ten and a drop on thaw, rank cap, D alone at 25, a held drop during multiball until F unlocks at 26 and the R cutoff at 40 and 41 with one and two balls |
| multi | Ten sets of three simultaneous contacts produced six moves and six sounds. Verified five returns with three balls, four with two from rank 5, higher and lower balances across losses, simultaneous drains, all interval boundaries, ten protected returns at rank 28, speed changes at 29 and 46 across three balls, an interrupted wait and fastest drops with two balls then one |
| clear | Broke the last brick in each grid, including with a short Vaus. Checked three life awards and 1UP requests, cumulative +10 through +30, next-life persistence, combined +40 and +50 while short, uninterrupted rank and countdown and no award for scrolling or loss. Confirmed all 104 bricks and every gap on the next return, rank 52 to 26, 46 to 23 and 25 to 12 on three simultaneous frozen contacts |
| corner | Cleared both blue corner stacks, checked ceiling shading and the first brick shadow before and after removal, checked both tiles after each hit, the neighboring column, the score and all four holes after a wall drop |
| field | Dial selection, white GET READY sprites over intact tiles, 104 ordinary bricks, four-row spacing, all four scoring colors, 27 advances with 27 enemy sound commands queued and accepted by the driver, all 299 screen cells versus RAM on every advance, removed bricks, incoming bands, speeds, no Classic power-ups or enemies |
| doubles | Two credits, GET READY with lives, rank, countdown and player numbers on both first turns, manual serves for both players, first player board restoration and seeded +40 and +20 bonuses on their respective turns |
| lives | Seeded DIP shadow with five lives and continue enabled. Breakanoid showed one Vaus and spare counts 2, 1 and 0 with a gap before RANK, exhausted three lives, returned to attract and started Classic with five lives and silver restored |
| speed | Repeated incoming paddle contacts without a brick. Checked the countdown and meter through 80 returns, speed 5 through rank 4, speed 6 at 5, speed 7 at 29, R at 41 and speed 8 at 46, the fixed drop sequence, white arrow, both floor gaps and repeated drops while rank stayed at 52 |
| wide | Dial-controlled rally through ten shallow-angle updates at speed 7. Verified the ball speed on each flight frame, including the return that used to raise it to 9 |
| roof | Opened a path to the ceiling and seeded an upward ball and score above the bonus threshold. Checked both paddle anchors after ceiling contact, 90 points for the first blue while short, a +20 BONUS brick, unchanged speed 5 after early and repeated blue hits, no extra life and full size restored after loss |
| bonus | Seeded approaches to all four colors and an extended yellow row. Checked both award scales, no short Vaus banner through 10,000 points, unchanged floor and reset for player two |
| sweep | Seeded the E pickup in Classic and checked both tone periods, mixer, levels and cutoff at the AY ports over the 24-step sweep |
| shrink | Seeded two roof hits, checked the same 24 AY steps in reverse order and confirmed one sound request |
| angles | Seeded a ceiling hit, then swept all 24 contact positions and the two adjacent misses. Observed all six native rebound directions |
| ranks | Seeded last-ball scores of 12,340 in Breakanoid and 56,780 in Classic, entered AAA and BAA with cabinet controls, checked the initial 10,000, both five-place records, HUD values, rounds in Classic and no rounds in Breakanoid during initials and attract, and repeated dial changes |
| fade | Ten clears, three return-triggered pattern changes, pauses near the ball and permanent red. Verified +80 with a small Vaus capped at +90, the actual blue brick award, the same limit after the ninth and tenth clears, ten spare lives earned and ten 1UP requests |
| colors | Drained before the refill return. Verified player two got the opening pattern and player one resumed with green and 104 bricks |
| boundary | Hit orange at rank 3, checked unchanged speed 5, no drop at 4 and a single advance at speed 6 at rank 5. Seeded a drain and checked cleanup confined to row 23, preservation of row 22, the other board and the phase, and the reset of rank and speed |

A separate idle check waited over two minutes without fire in Breakanoid.
At frame 8,400 all 104 bricks and three lives remained and the sprite was
hidden. A fire press launched the ball at Y 128 on the next frame.
The variation Ghidra import applied 317 anchors. Start-Mame.ps1
also passed its isolated smoke test.

A local endurance check held the ball in play for 10,800 active frames
using scripted positions without writing either timer. Both clocks
matched the expected hundredths each frame and the gate opened at the
cap. Both displays held at three minutes.

The build checked all 33 packed maps against the canonical source build.
A local Z80 simulator also executed the variation loader at 9715 through
973C for both players on each round. All 234 cells matched the expected
expansion and silver conversion. Additional Z80 checks covered every
spare count from 0 to 254, every four-digit ammo balance for credit and
every positive balance for spending. All 80 combinations of four
colors, both paddle sizes and 0 through 9 clears passed at AddScore.
Each player retained a maximum of +90 through 255 simulated all-clear
increments without changing the other player's award.

The field test checked all 299 grid positions against both tile halves at
each advance, including the frame of the move. A survivor reached row 23, leaving a 24-pixel gap above the paddle. The test checked the tile
pattern across the last brick row and all six rows below the wall in each of
the 26 columns, including spare count, Vaus icon, RANK label, counter glyphs, the wall shadow and brick shading.
The multiball test checks the full meter and countdown as the number of balls changes.
At rank 42 with one ball it also verified a single thaw drop, no queued
movement over 30 idle frames and another drop on the return to rank 43.
The packaged graphics check covered all 44 meter tiles and all 52
fill steps. Each vertical slice used a single fill shade apart from
the tick and letter marks. Hue and shade changes matched the speed
and normal drop thresholds.
During the preceding countdown update a separate WolfMAME run checked the visible count and the actual wall
move in 954 cases. It covered all 53 ranks, one to three surviving balls
and zero to five unspent returns. Each case seeded three balls and sent
the required number past the drain, then bounced one ball at a time until
the drop. The count, drop contact and resulting rank agreed in every case.
A separate run checked that all four colors
left speed and rank unchanged at every rank from 0 through 52. The pills
test checks the meter after a reduction from 52 to 42, the snowflake
during protected returns and the RANK label upon expiry. Additional
Z80 checks covered 1,749 Freeze pickups across 53 ranks, one to three
balls and all 11 starting balances. All 17,490 returns preserved rank
and the tenth queued a drop each time. Pattern selection passed through
999 clears. The field test compared the lighting at every exposed tile
to the expected border or diagonal brick shadow on changes to the brick
count or wall phase. The field test compared the score with
the sum of destroyed bricks by color at every return.

The field test monitors C435 reads in the idle loop at 03C5. Each
completed polling iteration takes 29 cycles. The test requires at least
100 polls per measured play frame, roughly 2.9% of the frame, and records
the minimum in game-tests.json. The field minimum was 613 polls. The simultaneous three-ball test recorded a minimum of 117 polls during the ten groups of hits. It also checks C462 and the ball's
movement byte on the following update. These measurements cover the scripted trajectories.

A local Z80 check ran ChooseDrop with all 256 seeds, six representative
rows, one to three balls, both pill states and 0, 1, 2 or 20 breaks left.
At ranks 25, 26, 40 and 41, all 147,456 cases gave the expected countdown, seed, release decision
and pill type. This check stopped at the constructor. WolfMAME exercised
the actual drop and catch. The pool also passed all 1,908 rank, ball
count and accepted roll combinations. The bonus display passed 60
checks covering both paddle sizes, three floor font palettes and all
multiples of ten from zero to 90 before the small Vaus bonus.

The installed MAME copy matched the tested archive before and after
repeating menu, corner, pills, fade, colors, clear, speed, field, multi, speedpills and smoke against that copy.

## Limits

No interactive play, listening review, service diagnostics, full Classic
campaign, exhaustive computed table reads, worst-case task stack or
real-board timing measurements have been completed. Reclaimed zero-filled
spans and RAM at C680-C6FF, C700-C70F and C710-C750 and C76B-C7AB need further
ownership and timing review for physical hardware. Scripted emulator results alone do not establish readiness for a physical board.
