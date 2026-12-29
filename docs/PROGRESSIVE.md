# Progressive rules

## Arcade reference

The local Super Breakout arcade Rev 04 parent was used to identify rules.
No Atari code, graphics, sound or ROM set is required for the build or game.
For the 6502 address map see the [MAME driver](https://github.com/mamedev/mame/blob/mame0256/src/mame/atari/sbrkout.cpp).
The following offsets refer to the local arcade program, not a console port.

| Arcade path | Observed rule |
| --- | --- |
| 3182 and 3198 | Mode 0 selects Progressive. Modes 1 and 2 take different paths. |
| 362F through 3659 | Reset width, wait for the serve switch at 082E during play and clear the return count. |
| 3699 through 36C2 | Clamp random X to 32 through 224. Mask a second draw with 38 hex, reject 20 hex and add A0 hex. This yields seven downward headings. Set Y to 128, flag 02 and speed 4. |
| 2F7A and 334C | Bit 1 skips brick tests. Paddle contact clears it before the advance test. |
| 32D7 through 32F5 | Increment per return. Overflow resumes at 128. Below speed 8, index 3365 by the return count divided by four, capped at index 3. Entries 5, 6, 6, 7 change serve speed 4 at returns 1, 4 and 12. There is no step at 8. |
| 3315 through 3364 | Below speed 8, the rebound depends on the contact point and return count. The angle steepens on return 4, goes wide on 8 and settles at a middle angle on 12. |
| 30EF through 314D | Both motion components use the speed byte. With no fast hit, measured travel per update stays near 3.5 pixels from return 12 through 64, including 28 and 30. Breakanoid's switch at 29 is a tuning choice. |
| 3369, 2C98 and 2CDD | A brick in the top eight rows sets speed 9. The row table flag begins at index 4, corresponding to arcade coordinates 23 through 30. |
| 3356 and 2E38 | A return at speed 8 or above raises the count to at least 28 before the advance test. A brick hit alone never moves the board. |
| 2E58 through 2E6D | Below seven, hold. Below 20, multiples of four. Below 48, even counts. From 48, every return. |
| 2E9D and 2EC3 | Bit 2 of the pre-increment advance phase gives four empty then four filled rows. The phase follows the player across turns. |
| 2F38 through 2F5D | Ceiling reflection shortens the bat for the ball. |

## Z80 implementation

The selector appears after credit on the existing title screen. The stock
Start buttons still choose player count. Mode, selection and dial tracking
use C700-C703. C704-C707 hold the return counter, boost, short paddle and
brick-contact latch. C708-C709 hold per-player phases and C70A holds a new row.
No new hardware, CPU or RAM bank is required.

FirstTurn gates the calls at 93FD and 949D so Classic and Speed Mode start the
Vaus sequence at A574. Breakanoid keeps both first-turn flags and the
normal board setup. At 0680, RoundPrompt uses sprite slots 0 and 1 for
GET and calls 28B5 for the original white READY in slots 9 through 11.
PlayerPrompt at 06A3 adds the player number in two-player games. The
original 30 and 50 frame waits keep servicing the MCU. The native sprite
clear at 06FA removes the prompt before the Vaus forms.

## Progressive serve

The call at 0725 enters ParkBall. In Classic and Speed Mode the ball
still rests at Y 228 on the Vaus, and 10E6 handles launch and timeout.
In Breakanoid the native hide routine clears the ball coordinates before
the sprite transfer. SpeedPolicy leaves the hold byte C448 set until fire
and branches to AwaitServe at 74AA. The World older parent uses bit 0
of C4C0 on either turn. While waiting, the game continues to poll the
dial, update the paddle and service the MCU.

AwaitServe mixes the Z80 refresh register into the idle angle byte C440
on each waiting frame. The fire edge triggers the normal launch sound.
DropBall at 7E1B uses the mixed byte for X with the arcade clamps and
sets Y to 128. It initializes the sprite and the previous collision
coordinates together. ServeAngle at 0538 samples the refresh register
again for a native heading from 13 through 20, rejecting 16 (straight
down). The random sequence depends on input timing. The game uses its
own Z80 movement and speed tables throughout.

RallyContact at 1745 skips both brick grids while InRally at C707 is
zero. Side walls, paddle contact and the ordinary drain are still active.
At 13C1 a real paddle contact calls ReturnPolicy, enables brick tests
and counts the first return. ServeSpeed clears InRally on the next ball.
The new routines use existing padding and task state. The wait and
incoming paths rejoin the normal frame at 0997 without a new task.

## White lettering

Both messages use palette zero and transparent sprite backgrounds. The
rotated hardware reads the right character of each pair first. During
local packaging, add_prompt_sprites checks that six pairs are blank in
all three graphics planes. It assembles the missing pairs in IC64 from
the supplied white font. The original READY and ON pairs remain in place.
The title loop at 32FE uses TitleTile to display the original empty space
at those twelve positions and the eight menu border tiles. Neither message writes playfield tiles.

## Wall and points

In the [reference video](https://www.youtube.com/watch?v=fd15kMbw0k8&t=30s)
the opening has two groups of four full rows with four clear rows between
them. Around 1:15 the color boundaries stay in place as the bricks descend.
Around 2:05 the lowest group has about one row of clearance above the bat.
Breakanoid uses the same spacing on Arkanoid's narrower vertical playfield.
Row 1 starts at Y=24, row 25 occupies Y=216 through 223, Y=224 through 231
stays clear and the paddle starts at Y=232.

The 13 columns use the native colored brick tiles. The upper 18 rows are
in the active player's native grid. LowerBase selects the remaining seven
rows at C710-C76A or C76B-C7C5. Only ordinary bricks with low bits 01
appear. There is no metal or capsule path for these bricks. The enemy task
retains its integrity check and sees a zero budget. Breakanoid and Speed Mode both suppress score bonuses and continues. ED83 counts live bricks plus one
to prevent an empty board from ending the round.

| Rows | Tile cell ID | Color | Score in tens | Displayed points |
| --- | --- | --- | ---: | ---: |
| 1-4 | 21 | Blue | 7 | 70 |
| 5-8 | 5 | Orange | 5 | 50 |
| 9-12 | 13 | Green | 3 | 30 |
| 13-25 | 29 | Yellow | 1 | 10 |

The opening fills rows 1-4 and 9-12. Each advance discards the bottom
row, carries holes down and inserts a new row. The first four incoming
rows are blank. The next four are blue. March recolors only survivors
entering rows 5, 9 and 13. ContactSpeed and LowHit use the current value
when a brick breaks. BrickAward at 87E4 adds two units of ten when
ShortBat is set. The small Vaus earns 90 for blue, 70 for orange, 50 for
green and 30 for yellow, including all seven rows of the lower grid.
LatchShrink calls ShowBonus once to copy BONUS +20 into sprite slots
4 through 8 at C48D-C4A0. The interrupt copies these to E810-E823 on
the same schedule as the paddle. The label stays visible during wall
moves and background changes. The native loss sequence clears the sprites
and ServeSpeed clears ShortBat for the new ball.

## Movement and rendering

Breakanoid uses Arkanoid movement and angles with two speeds. Every
serve starts slow (4). The first blue or orange hit or the 29th paddle
return, whichever comes first, switches the ball to fast (7) until loss.
Green and yellow hits leave speed unchanged. The next movement update
copies C462 into the ball's speed byte C43F.

Classic adds 2 to the ball's speed at 10CA for angles 6 through 10
modulo 16. Breakanoid enters MoveProgressive at 23A4 and FixedSpeed
at 41E2, preserving the stack frame and resuming at 10E6. This keeps
the native rebound angles without the extra speed on shallow shots.

ContactSpeed sets Boost on blue or orange. The ball speeds up on the
next movement update while the wall stays put until paddle contact.
NextReturn at 2A0F gives that contact a count of 29 if Boost is set
and C704 is below 29. Otherwise it increments C704, wrapping 255 to
128 to stay in the fastest part of the schedule.

AdvanceCounter at 41A8 uses the same path for a jump and a natural 29.
Both set speed 7 and call March once. Below 65, all other moves come
from the table at 41CC. The slow moves are 8, 12, 16, 20, 23 and 26.
After 29, five intervals of three returns end at 32, 35, 38, 41 and
44. Ten intervals of two end at 46 through 64 on even counts.
From 65 every paddle return moves the wall. A new serve clears both
Boost and C704. The player's wall phase survives the loss.

The first ceiling reflection moves each paddle anchor inward four pixels.
The two 16-pixel sprites overlap by eight pixels in the center, leaving
both end caps visible. The 24-pixel contact range still reaches all six
returns selected by the native thresholds at 140C. The next serve
restores the original width, initial speed and return count.

The first roof hit latches ShortBat and requests the same command 09
as the Classic E pickup at 0B71. At 5EF3, ShrinkSweep runs the original
driver at 627B and uses the remaining tick count in E893 to reverse
the period sequence on both AY tones. The first period runs from 05D0
to 0740 in steps of 10 hex. The second stays 10 hex higher. Both remain
at volume 15 for the same 24 ticks. Subsequent roof hits leave the
sound alone. Classic retains the original rising sweep.

ShiftLower transfers the last native row to the extension before March
shifts the top 18 rows. SlideTiles moves all 29 background rows together
across 26 tile columns. In the 25-row brick area, CopyWall shifts 24
tile pairs backwards in two passes of 24 LDD instructions. PaintTop
updates the incoming row and three color boundaries.

The four rows behind the Vaus use the same C70B offset as the bricks.
ScrollFloor moves the bottom three tile pairs down, skipping any spare
life icon at the destination. SlideTiles reconstructs the row just below
the bricks from the column base and (C70B + 1) modulo four. This keeps
the pattern continuous without copying a discarded brick. ShadeFloor
keeps the left wall shadow and confines shadows from the bottom bricks
to the row immediately below them.

LowDispatch uses the native edge mask and bounce handlers below the
original grid. RestoreLower repaints survivors after a player change
or a lost ball.

After the final column moves, AdvanceSound sends command 14h to the native queue
at 67AE. The enemy destruction path at 3C94 sends the same command after
scoring. The wall only requests the effect. The normal paddle sound and
the rest of the native sound driver remain active.

Some zero-filled spans used for new code are blank cells in Classic
levels. After the native map copy, RestoreGrid uses the round index
and StageRuns or LastRuns to clear those cells in RAM. RestoreParts and
RestoreHead handle a second empty span on rounds 1, 13, 19, 26, 29 and 30. Every
variation build verifies the resulting 33 maps against the original
assembly build.

## Background transitions

ScoreScene reads the active player's packed BCD score at C4D7 or C4DB.
The display is in tens, so the 10,000 digit is the high nibble of the
second byte. Add twice the 100,000 digit and take the result modulo four.
The next digit contributes a multiple of four. Round ED72 stays unchanged.
DrawScene uses the resulting descriptor at 5629 directly on each serve,
including after a lost ball or player change during a transition.

After ball and brick contact handling, the call at 0997 checks the wall
offset C70B against C6A9. A changed offset defers the next dissolve step
so the column copy has the frame to itself. Classic goes straight to
the usual paddle update at 0B34.

C6A7 holds the background index. C6A8 counts down from 64. For the first
32 ticks, C6B0-C6C9 supply black tiles 1C2 through 1C5. At the midpoint,
LoadScene replaces them with the target pattern's 26 column bases and
palette. The following 32 ticks reveal it. The erasure and incoming row
paths use the same pattern or black during each half.

The staggered offsets at Scatter advance by seven rows modulo 32 using
C6AA. Each column visits every logical row once per half. Dissolve
uses the same scrolling offset across all 29 visible rows. FadeTile
skips the bricks and life icons and preserves the shadow state when
changing the palette. The dial, ball, HUD and frame scheduler run as usual.

## Independent rankings

The native HUD compares scores at 274A and displays the best at 2640.
It uses three packed BCD bytes at C4DF-C4E1. The ranking code at A139
inserts into EF79-EF9B, five records of three BCD bytes, a round and
three initials. These values can differ while a game is in progress.

C680 identifies the mode using those native addresses. C681-C6A3 hold
the other mode's five records and C6A4-C6A6 hold its best. Power-on
clears RAM. InitRanks sets blank initials. SeedBest writes BCD 00 10 00
to the first Breakanoid record and its HUD best for 10,000 points before
calling the original factory table loader. SelectScores exchanges both blocks
when the menu choice changes, before the Start buttons are checked.
The active game keeps its bank through both players and initials entry.
Clearing Mode on return to attract leaves the bank identity intact.

FirstRanks and NextRanks cycle all three tables with the original credit
poll between frames. RankHead labels each table and initials prompt.
RankColumns shifts the Breakanoid scores three tiles toward the initials.
RankRounds and EntryScore skip the round numbers and the initials screen
omits the round footer. The record format stays the same in both banks.
Records last for the powered session. See [Speed Mode](SPEED_MODE.md) for the third bank and the shared map loader.
