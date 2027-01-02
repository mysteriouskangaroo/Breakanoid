# Tournament boards

## Layout import

The owner supplied arkatour.zip and authorized a read-only import of the brick
layouts. The optional tools/bootstrap_tournament.py reads the 32 big-endian
pointers in the MCU directory at 0311, then reads the 234 cells of each
board in that order. Round 28 crosses the socket boundary at 8000. The
import writes only the verified grids to the ignored roms/tournament.bin.
It will not overwrite that file. No Tournament program, graphics or audio
are needed to assemble the variation.

The assembly contains all 32 packed layouts. The existing decoder accepts
literal cells and backward copies. Compression preserves silver, gold,
colors and capsule eligibility. A 64-byte directory at 18BF addresses
1,959 bytes of streams split across 18FF and B668. The build independently
decodes the streams and checks the 7,488 cells against the digest recorded
at import. It also checks the 33 original layouts against the canonical
source build. PickLayouts selects the Tournament directory for record banks
3 and 4 through round 32. Round 33 always runs the host game's DOH task.

## Space and rendering

The CPU still sees 0000-BFFF. The code at 18BF was an unreferenced
palette writer for a memory layout with writable colors at 8000. This
board maps ROM there and uses PROM colors. The new directory, grids and
selection code occupy the writer and its lookup planes. The preceding
startup messages and all integrity checks remain in place.

The ending previously encoded 233 tile writes in fifteen lists. ArtNext
uses a one-byte index for a source offset and destination pair. The
high destination bit selects the palette. Index 2C represents the
second destination for source offset 53. The build checks the expanded
operations against the same lists from the canonical source. AdvanceArt
also replaces 80 consecutive five-byte animation records with a template
at B23B. The working copy in C70A-C70E steps byte 2 from 59 through A8
with the same dwell. The marching wall never runs in this scene.

## Mode and record storage

| Card | C701 | C680 | Boards | Record |
| --- | --- | --- | --- | --- |
| Arkanoid | 0 | 0 | Classic | Score and round |
| Speed Arkanoid | 1 | 2 | Classic | Time and round |
| Tournament Arkanoid | 2 | 3 | Tournament | Score and round |
| Speed Tournament Arkanoid | 3 | 4 | Tournament | Time and round |
| Super Breakanoid Progressive | 4 | 1 | Marching wall | Score |

The two timed panels set Race and use the same timers, penalties, pill
sequence, Sticky behavior and hatch rules. The active five rows always
occupy EF79-EF9B. Switches involving a Tournament bank pass through Classic
without yielding. The tournament score table and best use C751-C776,
starting from a separate copy of the factory scores. P2's lower Breakanoid
grid moves to C777-C7B7. C7B8-C7DA parks the second timed table.
Records last for the powered session. The startup stack begins at C7FE,
so future changes must check its low point as well as the task stacks.
