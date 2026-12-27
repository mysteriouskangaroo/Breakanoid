# Local verification

WolfMAME 0.256, Arkanoid World older. The local builds used Python 3.13.2
and SjASMPlus 1.24.1. Ghidra 12.2 imported the source-built 48 KiB CPU view
for each tree. Remaining unidentified ranges are explicit data. See
src/breakanoid/BASELINE.json for the original source and archive identity.

## Build and package

Both source-only builds and both local builds passed. The two 32768-byte
program sockets IC17 and IC16 change. The hidden IC16 tail, MCU, graphics,
PROMs and support data are unchanged. WolfMAME warns about the two CPU
checksums against the stock driver. No emulator changes or ROM replacements
are needed. Both launcher smoke runs passed.

The variation assembles twice. The first pass computes additive compensation
for each modified 4 KiB page, avoiding additional FF bytes. The final pass
requires all twelve sums, the MCU sum and FF count (0B and 57 modulo 256),
duplicate code comparisons, vector entries, approved change spans and chip
sizes to agree. The build verifies each ZIP member and checks the package
identity after boot. Generated reports are under each tree's build directory.

Tested variation ZIP SHA-256
`a4eeaa2a49df9dbb2bbe34f67c03143f86ebc58ce6a7967802d8dd5125e3da27`.

## Local emulator results

All ten scenarios passed on the same package. See
src/breakanoid/build/game-tests.json for the binding to the archive and
test scripts. The smoke, field and alternating-player cases use inputs.
The seven seeded cases below deliberately change RAM inside the test session.

| Test | Coverage |
| --- | --- |
| smoke | Attract, credit, stock start, 78 bricks including silver, first hit and score |
| field | Dial selection, 104 ordinary bricks, four-row spacing and all four score tiers, 24 advances through return 54 with 24 enemy sound commands queued and accepted by the driver, all 325 screen cells versus RAM on every advance, removed bricks, incoming bands, speeds, no active capsules or enemies |
| doubles | Two credits, two-player start, player switch and first player board restoration |
| lives | Seeded DIP shadow with five lives and continue enabled. Breakanoid exhausted three, returned to attract and started Classic with five lives and silver restored |
| roof | Opened a path to the ceiling and seeded an upward ball and score above the bonus threshold. Checked both paddle anchors after ceiling contact, boosted speed after high contact, no extra life and full size restored after loss |
| sweep | Seeded the E pickup in Classic and checked both tone periods, mixer, levels and cutoff at the AY ports over the 24-step sweep |
| shrink | Seeded two roof hits, checked the same 24 AY steps in reverse order and confirmed one sound request |
| angles | Seeded a ceiling hit, then swept all 24 contact positions and the two adjacent misses. Observed all six native rebound directions |
| ranks | Seeded last-ball scores of 12,340 in Breakanoid and 56,780 in Classic, entered AAA and BAA with cabinet controls, checked both five-place records, HUD values, attract captions and repeated dial changes |
| boundary | Seeded a boosted return, verified promotion to 28 and one advance, then seeded both bottom corners and a drain. The next serve preserved both bricks and the wall phase and reset speed and boost |

The build checks the Classic restoration table against all 33 source-built
maps. A separate local Z80 simulator check also executed the call at 9739
for each round and compared all 234 cells and the returned round index.
The field test checked all 325 grid positions against both tile halves at
each advance, including the frame of the move. It compared the score with
the sum of destroyed bricks by color at every return.

## Limits

No interactive play, listening review, service diagnostics, full Classic
campaign, exhaustive computed table reads, worst-case task stack or
real-board timing measurements have been completed. Reclaimed zero-filled
spans and RAM at C680-C6A6, C700-C70B and C710-C7C5 need further
ownership and timing review for physical hardware. This is an isolated emulator candidate. Do not burn or deploy
based on the scripted results alone.
