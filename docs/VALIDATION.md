# Local verification

WolfMAME 0.256, Arkanoid World older. The local builds used Python 3.13.2
and SjASMPlus 1.24.1. Ghidra 12.2 imported the source-built 48 KiB CPU view
for each tree. Remaining unidentified ranges are explicit data. See
src/breakanoid/BASELINE.json for the original source and archive identity.

## Build and package

Both source-only builds and both local builds passed. The local variation changes
the two program sockets IC17 and IC16 and six blank pairs plus eight blank border tiles in graphics
socket IC64. The hidden IC16 tail, other graphics planes, MCU and PROMs
are unchanged. WolfMAME reports three checksum differences against the
stock manifest. The original support archive remains unchanged.

WolfMAME screenshots show a yellow outline around the current menu
choice, white GET READY and BONUS +20 sprites, the active player's
timer and the Speed Mode records with round numbers or ALL.

The variation assembles twice. The first pass computes additive compensation
for each modified 4 KiB page, avoiding additional FF bytes. The final pass
requires all twelve sums, the MCU sum and FF count (0B and 57 modulo 256),
duplicate code comparisons, vector entries, approved change spans and chip
sizes to agree. The build verifies each ZIP member and checks the package
identity after boot. Generated reports are under each tree's build directory.

Tested variation ZIP SHA-256
`fd3a515c2ce9a05ebb2fd11dbd0ea781ffaa0527f4d300745a0a142fd0c4165f`.

## Local emulator results

All 21 scenarios passed on the same package. See
src/breakanoid/build/game-tests.json for the binding to the archive and
test scripts. The smoke, field, wide and alternating-player cases use inputs.
The 17 seeded cases below deliberately change RAM inside the test session.

| Test | Coverage |
| --- | --- |
| race | Checked three menu outlines, paddle serve, launch and fractional timing, four emitted pills in E C D E order, no score bonus, round transition, life award, final loss on round 2 with 320 minutes added to the completed round and return to attract with continues enabled in the DIP shadow |
| relay | Seeded 099:59.99 and P1 pill position, checked rollover, ordinary losses, separate lap and total clocks, pill state and resumption after P2 |
| times | Two last-life drains on rounds 1 and 31, 330 and 30 minutes added to completed rounds, fastest first after both players entered initials, restored all three bests from the menu |
| lap | Seeded the second lap at 09:59.99 and checked a two-centisecond tick, 10:00.00 cap, preservation of the first round fraction, live game state, round 3 reset and relaunch |
| finish | Seeded a round 32 clear and signalled the boss defeat through ECFD after manual launch. Checked the clock through the native ending, unpenalized time and ALL on the table |
| smoke | Attract, credit, stock paddle serve, 78 bricks including silver, first hit and score |
| serve | Waited beyond normal launch, varied the timing of 48 fire presses by rearming the hold and hiding the sprite between samples. Saw 35 horizontal positions and all seven headings. The last ball crossed two seeded rows in the upper and lower grids without contact, scored after its first return and reset on loss. |
| field | Dial selection, white GET READY sprites over intact tiles, 104 ordinary bricks, four-row spacing, all four scoring colors, 24 advances from counter 29 through 72 with 24 enemy sound commands queued and accepted by the driver, all 325 screen cells versus RAM on every advance, removed bricks, incoming bands, speeds, no active capsules or enemies |
| doubles | Two credits, GET READY with player numbers on both first turns, manual serves for both players, first player board restoration |
| lives | Seeded DIP shadow with five lives and continue enabled. Breakanoid exhausted three, returned to attract and started Classic with five lives and silver restored |
| speed | Repeated incoming paddle contacts without a brick. Checked every drop and hold through 67, speed 4 through 28, speed 7 from 29, five drops three returns apart, ten drops two apart, every return from 65 and a seeded 255 to 128 counter wrap |
| wide | Dial-controlled rally through ten shallow-angle updates at speed 7. Verified the ball speed on each flight frame, including the return that used to raise it to 9 |
| roof | Opened a path to the ceiling and seeded an upward ball and score above the bonus threshold. Checked both paddle anchors after ceiling contact, 90 points for the first blue while short, speed 7 after early and repeated blue hits, no extra life and full size restored after loss |
| bonus | Seeded approaches to all four colors and an extended yellow row. Checked both award scales, the roof-triggered BONUS +20 label through a 10,000-point transition and reset for player two |
| sweep | Seeded the E pickup in Classic and checked both tone periods, mixer, levels and cutoff at the AY ports over the 24-step sweep |
| shrink | Seeded two roof hits, checked the same 24 AY steps in reverse order and confirmed one sound request |
| angles | Seeded a ceiling hit, then swept all 24 contact positions and the two adjacent misses. Observed all six native rebound directions |
| ranks | Seeded last-ball scores of 12,340 in Breakanoid and 56,780 in Classic, entered AAA and BAA with cabinet controls, checked the initial 10,000, both five-place records, HUD values, rounds in Classic and no rounds in Breakanoid during initials and attract, and repeated dial changes |
| fade | Seeded the score 10 points below each threshold through 200,000. Real brick hits crossed each threshold. Verified 32 steps per half, complete blackout of the background, pattern IDs and colors, bricks, life icons and pauses on wall advances |
| colors | Drained during player one's dissolve. Verified player two got the opening pattern, moved to red and returned control to player one with green restored |
| boundary | Hit orange at count 28, checked immediate speed 7, then a single advance at 29 on paddle contact. Seeded both bottom corners and a drain. The next serve preserved both bricks and the wall phase and reset speed and boost |

A separate idle check waited over two minutes without fire in Breakanoid.
At frame 8,400 all 104 bricks and three lives remained and the sprite was
hidden. A fire press launched the ball at Y 128 on the next frame.
The two source-only rebuilds matched the full CPU images in the local
build directories. The variation Ghidra import applied 183 anchors.

A separate local endurance check held the ball in play for 35,650
active frames without writing either timer. Every frame matched the
expected elapsed hundredths through the ten-minute cap and both displays
held at the limit. This check used scripted ball positions.

The build checks the Classic restoration table against all 33 source-built
maps. A separate local Z80 simulator check also executed 9715 through the call at 9739
for each round at both player addresses and compared all 234 cells and the returned round index.
The field test checked all 325 grid positions against both tile halves at
each advance, including the frame of the move. It also checked the tile
pattern across the last brick row and all four paddle rows in each of
the 26 columns, including life icons, the wall shadow and brick shading.
The fade test checks the same scrolling offset through all four patterns,
including when the wall moves during a dissolve. The field test compared the score with
the sum of destroyed bricks by color at every return.

The field test monitors C435 reads in the idle loop at 03C5. Each
completed polling iteration takes 29 cycles. The test requires at least
100 polls per measured play frame, roughly 2.9% of the frame, and records
the minimum in game-tests.json. The measured minimum was 181 polls. It also checks C462 and the ball's
movement byte on the following update. These measurements cover one
emulated trajectory.

## Limits

No interactive play, listening review, service diagnostics, full Classic
campaign, exhaustive computed table reads, worst-case task stack or
real-board timing measurements have been completed. Reclaimed zero-filled
spans and RAM at C680-C6AA, C6B0-C6FB, C700-C70B and C710-C7C5 need further
ownership and timing review for physical hardware. This is an isolated emulator candidate. Do not burn or deploy
based on the scripted results alone.
