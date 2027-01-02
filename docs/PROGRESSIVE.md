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

CreditPrompt at 92EE keeps the best and credit displays. ShowMenu clears
rows 2 through 29. ModeLabels sets bit 5 of the board latch shadow at
C47B. The regular interrupt writes the latch to D008. The second graphics
bank has 189 menu tiles. The frame columns use 802-810 and the heading
uses 811-81E. Sixty icon tiles and 100 name tiles use vacant pairs
in banks E and F. Four 12 by 6 cards sit above a 22 by 4 Breakanoid
card. Blank rows separate the frames, heading and text. Card selects
palette 18h for color or 17h for grey. ResetClocks calls RestoreBank
before stock initialization so the game regains control of the
graphics bank on Start.

C700 enables the marching wall only for panel 4. C701 remembers the
panel index through game over. PanelBank translates the five cards
to record banks 0, 2, 3, 4 and 1.
The card labels, graphics and descriptions use the panel index directly. Only a paid start exits the selector, so the last
mode played becomes the default until reset. C702 samples the dial for
12 frames on entry or a change. Then MenuInput accepts a signed movement
of at least 16 counts including wrap. C703 must sample both Start inputs
released before a new press can reach the native credit check.
ResetTip borrows C6B0-C6B3 for the source and destination pointers.
RevealTip writes one character per menu poll from left to right.
A 01 byte moves the cursor to row 26 from row 24. A 00 terminator
leaves the complete description on screen. Changing selection clears
the old text and restarts the new description. Start is available
during the reveal.

C704 holds rank. C706 and C707 hold the short paddle and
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

GET READY uses palette zero and transparent sprite backgrounds.
The rotated hardware reads the right character of each pair first.
During local packaging, add_prompt_sprites checks that two pairs are
blank in all three graphics planes. It assembles GE and T with a space
in IC64 from the supplied white font. READY uses the native sprites.
The title loop at 32FE keeps the reserved positions blank. MaskVariety
at 33BD also hides 32 formerly empty logo tiles now used by VARIETY.
Packaging checks that the cells are empty in all three input planes and
that their IDs match the rows scanned by the mask. At 332B the World
title path calls DrawVariety to draw the two 16-tile strips below the
logo and returns with DE pointing to the centered TAITO COW credit.
The World selector at BFFF must be 33 for this layout.

At 063C, ReadyStats calls the native lives routine at 2270, then
initializes the Breakanoid display before the music starts. ResetStats
clears the rank, short paddle flag, freeze and extra return credit. ServeSpeed still sets
the speed and starts a new rally after the prompt.

| Bottom columns | Display |
| --- | --- |
| 0-4 | One Vaus and the spare count (ED71 minus one) |
| 5-7 | Compact RANK or a snowflake and the protected returns remaining |
| 8 | Scrolling floor between the label and the meter |
| 9-16 | Rank bar with 52 steps and an ice blue fill during Freeze |
| 17 | Scrolling floor between meter and countdown |
| 18-20 | White arrow and two white digits |
| 21-25 | BONUS brick and total extra points per brick up to +90 |

DropDisplay uses the same floor palette for the arrow and both digits.
The arrow stays white throughout the countdown. HitsLeft supplies the
number, including the effect of multiball or Freeze.

DrawStats at BE52 uses the eight entries at MeterSteps (54E0).
Each entry gives the first rank, maximum graphic index, active palette
and low byte of a tile list. The eight spans cover 4, 8, 8, 8, 6, 6, 5
and 7 ranks. The four speeds use green, yellow, orange and red. Short ticks
mark the speed steps at 5, 29 and 46. The first speed change also
reduces the normal drop interval from five returns to four. Within a
speed band the fill switches from pen 3 to pen 4 at ranks 13, 31 and
51 for intervals of three, two and one. Each vertical slice is flat.
IceSpan shows F and R together at 26. RankSpan is plain. Some bank 7
graphics share tile numbers with the background graphics. IsFloor and
ScrollFloor check bit 2 of the attribute to protect the meter during
wipes and wall movement.
C6AD caches the rank with bit 7 set during Freeze.
InitialMeter invalidates this cache on a board redraw. StatusLabel
uses columns 5 through 7 for the protected count until it reaches zero.
ScrollFloor and PaintBackground leave these tiles in place. The floor
above the spare count at E63D sets the palette for the white digits and label during a wipe.
HitsLeft at BF49 reads the candidate from NextReturn, scans the same
thresholds as AdvanceCounter, and takes the larger of the natural wait
and the unspent multiball interval. During Freeze it returns C70C directly.

## Wall and points

In the [reference video](https://www.youtube.com/watch?v=fd15kMbw0k8&t=30s)
the opening has two groups of four full rows with four clear rows between
them. Around 1:15 the color boundaries stay in place as the bricks descend.
Around 2:05 the lowest group has about one row of clearance above the bat.
Breakanoid keeps the same spacing between bands and allows more room
above the Vaus. Row 1 starts at Y=24. Row 23 occupies Y=200 through 207.
The next 24 pixels stay clear of bricks before the paddle at Y=232.
Falling capsules still reach the native pickup window.

The 13 columns use the native colored brick tiles. The upper 18 rows are
in the active player's native grid. LowerBase selects the remaining five
rows at C710-C750 or C777-C7B7. Only ordinary bricks with low bits 01
appear. Breakanoid uses its own capsule rules and has no metal bricks. The enemy task
retains its integrity check and sees a zero budget. Breakanoid and Speed Mode both suppress score-based extra lives and continues. ED83 counts live bricks plus one
to prevent an empty board from ending the round.

| Rows | Tile cell ID | Color | Score in tens | Displayed points |
| --- | --- | --- | ---: | ---: |
| 1-4 | 21 | Blue | 7 | 70 |
| 5-8 | 5 | Orange | 5 | 50 |
| 9-12 | 13 | Green | 3 | 30 |
| 13-23 | 29 | Yellow | 1 | 10 |

The opening fills rows 1-4 and 9-12. Each advance discards the bottom
row, carries holes down and inserts a new row. The first four incoming
rows are blank. The next four are blue. March recolors only survivors
entering rows 5, 9 and 13. ContactSpeed and LowHit use the current value
when a brick breaks. BrickAward at 87E4 adds the permanent bonus in
units of ten. BrickExtra at 5D10 includes one more unit for
ShortBat and limits the total to nine before BrickAward adds the base. Before any
clears the small Vaus earns 80 for blue, 60 for orange, 40 for
green and 20 for yellow, including all five rows of the lower grid.
LatchShrink requests the shrink sound on the first ceiling contact.
The HUD stays visible and ServeSpeed resets ShortBat on the next life.

## Pills, all clear and loss

OfferDrop runs on actual brick breaks in both grids. NewRally starts
PillLeft at C6AC at 15 for each life. ChooseDrop at 1F87 skips breaks
while a pill is in flight. Otherwise every color counts down to zero.
The break reaching zero releases a pill if it is blue, orange-red or
green. Yellow holds the counter at zero until the next eligible break.
Release resets the count to 15. Multiple balls share one count.

Below rank 26, award D only with a single ball and InRally at 1.
SoloDrain at B385 checks the active flags before and after DetectDrain.
A transition from two or three balls to one sets C707 to 2. Brick
collisions and the count toward 15 continue. PillPool holds a ready pill
at zero without using a seed. StartRally at B3B1 preserves the hold on
ordinary returns and all-clear refills. Only a committed wall drop in
FinishReturns calls SoloMarch at B3BB, restoring C707 to 1. This includes
a drop on thaw. A fresh serve clears C707 and resets the interval.

Rank 26 opens the full pool immediately, even with a held pill.
RollType at 674E runs on release. It advances the seed at C6AA
with (5 * seed + 83) modulo 256, using bits 2 through 5. Outcomes
12 through 15 reroll immediately. PillPool at 760C divides the twelve accepted
values evenly among the types available at release.

| Rank | One ball | Two balls | Three balls |
| --- | --- | --- | --- |
| 0-25 | D after any wait ends | Hold | Hold |
| 26-52 | R, F or D | R, F or D | R or F |

A released pill keeps its type if a board refill lowers rank before pickup.

DropFrame uses C489 and
C48D for shadow and pill so the three ball sprites stay independent.
SpawnDrop enters the native constructor at 52E7. D uses the original
pairs 1A0-1A7 with palette 15h. R and F use 3F0-3F7 and 3F8-3FF in
the FF padding at the end of the normal bank. Packaging reads the back
of the L capsule to retain its shape and highlights, then wraps the
letters around that shell. R uses the red L palette and F the blue S palette.

All three use the original 5329 rotation, fall, miss and catch tests.
The initial hold is ten frames. Subsequent frames last seven updates
except frame five, which lasts fifteen. At 5387 CaughtDrop dispatches
by the saved base pair C663, independent of the visible rotation.
D checks the live count again on pickup. RefillBalls at 9D26 promotes a
survivor when needed and splits one ball at 0A19 or adds only the
missing third at 9E14. A full set of three rejects a redundant D.
Classic and Speed Mode resume the normal pickup at 538A.

R takes seven from the current rank, floored at zero. SetRank immediately selects the
corresponding ball speed. It requests laser command 06. F requests gold hit 16h and
sets C70C to six even on repeat pickups. CountReturn spends one per
paddle contact before rank or multiball credit can advance. The sixth
contact branches to ForceDrop, queues one row and reloads C6AB. Rank
stays unchanged through that contact. Time between contacts has no
effect. A new serve resets the counter. On a single ball the next
normal threshold can be just one return away. At rank 42 the forced
drop at thaw and the scheduled drop at 43 come on consecutive returns.

The final brick scores at the existing rate. With ED83 at two including
the reserve, ClearedCount calls EarnLife. AddStock at 200B returns the
new permanent bonus. Values 30h and 60h add one life to ED71 and request
10h. At 90h the third and subsequent clears request 1Eh instead.
The bonus survives drains, so spending a life never reopens either award.
The temporary short-paddle bonus does not affect this decision.
C6FC and C6FD hold the per-player packed values.
The high bytes at C6FE and C6FF stay zero in Breakanoid. ResetStock clears
both balances at game start. Speed Mode uses ChangeStock independently
for its four-digit laser balance.

EffectGate at 22FC replaces the three-byte command limit at 65FE.
IDs below 1Eh use the original table. Only Breakanoid accepts 1Eh.
The native priority check at 6638 accepts ClearVoice at 252F over a
wall sound. The two-tone ping runs for 22 ticks with a decaying overtone.
The native driver handles mixing and cutoff.

LatchShrink forces a HUD refresh on the first ceiling hit. BrickBonus
calls the same BrickExtra routine as scoring. The label and two digits
always fit, even at +90 with the short paddle.

The active player's refill state at C6AE or C6AF waits
for a paddle return. Scrolling and drain cleanup never arm a refill.

BoardReturn at 7E75 changes the waiting state from 1 to 2 on the next
paddle contact. This takes priority over Freeze and suppresses normal
advancement for all contacts that frame. After the ball updates, RefillCheck
at 8FF0 discards any pending drop, halves rank with an unsigned right shift,
and resets the multiball wait and the active player's row phase. SetRank
selects speed 5 below 5 and speed 6 at ranks 5 through 26. PlainBricks rebuilds the opening grids,
ED83 becomes 105, and RepaintBands draws the new bricks and shadows.
NextScene starts a background change if the target has advanced.
The small Vaus, pill progress and freeze timer stay in play.

If the last ball drains before the refill return, RallyDrain clears
that player's pending flag, resets the phase and calls PlainBricks.
The next serve paints the earned pattern. Otherwise it clears cells in the
active player's row 23 and adjusts ED83. Rows 1 through 22,
the player's phase and the other player's board survive that cleanup.

After the explosion at 0EE4, LossBurst checks for a remaining life before
the player swap. LowOccupied rejects any survivor in the lower grid.
LossDepth checks every cell from row 12 through 18 before each step.
The first survivor anywhere in that span ends the penalty, including
a single yellow below an empty row 12. Otherwise March advances the
usual four-blank, four-filled sequence with its sound. The task yields
for 12 frames and checks again. No step can move a brick into yellow.
The lower grid needs only the initial check since no step can reach it.
A pending all-clear has already restored all 13
columns at row 12. Classic returns after the explosion and Speed Mode
retains its FinalCost path.

The selector's PlayerHint owns the Start instructions. The old flashing
prompt has no writer arming C4D2. FrameUI still calls 24F5 and takes its
original inactive return at 24FD. A second return at 24FE keeps the
interrupt out of task code in the retired prompt, strings and color
cycle through 259D. Speed Mode also uses this space for pill handling,
round rewards, the launch split and the pending ball count preview.

## Movement and rendering

Breakanoid uses Arkanoid movement and angles with four speeds.
SetRank at 50A6 updates both C704 and C462 for each committed return,
rank reduction and refill. Ranks 0-4 use speed 5, 5-28 use speed 6,
29-45 use speed 7 and 46-52 use speed 8. The next movement update copies
C462 into each live ball record, starting at C43F. ContactSpeed at 4E00
selects only a score for each brick color.

Classic adds 2 to the ball's speed at 10CA for angles 6 through 10
modulo 16. Breakanoid enters MoveProgressive at 23A4 and FixedSpeed
at 41E2, preserving the stack frame and resuming at 10E6. This keeps
the native rebound angles without the extra speed on shallow shots.

NextReturn at 2A0F reads
the paddle rank and proposes one step up to a maximum of 52.
AdvanceCounter at 41A8 and HitsLeft share the thresholds at 41CE.
The wall moves at 5, 9 and 13, then every three ranks through 31,
every two through 51 and every return at 52.

The first speed change coincides with the first wall drop at rank 5.
Rank 29 falls between drops at 28 and 31. Rank 46 falls between 45
and 47. The shared SetRank path handles all three cases. An R at rank
52 takes the player to rank 45 and speed 7. A refill halves the current
rank, so the maximum becomes 26 and speed 6.

C6AB stores the remaining multiball protection. TakePill sets it to
five on a split. AdvanceCounter spends one per unfrozen contact down
to zero and holds the next threshold until the wait expires. QueueMarch
commits the new rank before RefillWait sets the next interval. Three
balls get five returns. Two get five below rank 5 and four thereafter.
A single ball starts each new interval with zero additional protection.

After DetectDrain updates all three slots, DropCost caps C6AB at the
maximum for the survivors. IntervalStarts uses 5, 13, 31 and 51 for
the single-ball steps from five to one. Two balls use only the first
step. This preserves any shorter countdown and covers two misses on
one frame. HitsLeft takes the larger of the wait and the distance to
the next threshold, so the display and the wall agree.

A running Freeze still owns the next drop. At maximum
rank, NextReturn clears carry so both AdvanceCounter and HitsLeft can
skip the table scan even on frames with three simultaneous contacts.
FinishReturns handles C70F after ball movement, before the background
update. A fresh serve resets the rank, speed and extra contacts.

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

CeilingShade marks both halves of a freshly exposed top-row hole as
shaded. FirstShadow handles cell 13, where the native neighbor scan
carries a borrow across its second lookup and misses cell zero.
It samples the tile directly above the exposed right half.

The stock foreground erase check at 5AB7 excludes E0C6. That address
holds the right tile of the top-right brick. The first call at 59E9
now uses EraseBounds to include E0C6 for Breakanoid. This prevents a
surviving half tile from descending with the wall. The shadow pass and
the other two modes keep their original bounds.

ShiftLower transfers the last native row to the extension before March
shifts the top 18 rows. SlideTiles moves all 29 background rows together
across 26 tile columns. In the 23-row brick area, CopyWall shifts 22
tile pairs backwards in two passes of 22 LDD instructions. PaintTop
updates the incoming row and three color boundaries. When a gap enters
it clears the previous ceiling shadow on exposed tiles below the gap,
preserving the left border. LowHit tests each tile diagonally up and
left of the exposed brick halves to restore only their actual shadows.

The six rows below the wall use the same C70B offset as the bricks.
ScrollFloor and ShadeFloor move the bottom five tile pairs down, preserving the Vaus,
spare count, RANK label, meter and counter tiles at the destination. SlideTiles reconstructs the row just below
the bricks from the column base and (C70B - 1) modulo four. This keeps
the pattern continuous without copying a discarded brick. ShadeFloor
keeps the left wall shadow and confines shadows from the bottom bricks
to the row immediately below them.

LowDispatch uses the native edge mask and bounce handlers below the
original grid. On a simultaneous horizontal and vertical crossing,
LowCorner probes the row crossed in the old column and the column
crossed in the old row. CheckFace routes each independently at Y=168.
Only if both faces are empty does it try the diagonal. A ball leaving
row 23 can still touch that row's side on the same update. At Y=216
and below on screen, neither sample can touch the wall. LowDispatch
uses the original position-save tail directly in that area. RestoreLower
repaints survivors after a player change or a lost ball.

A downward miss at 583F calls YellowFoot at B932. The rotated sprite
covers five pixels across and four down. Its bottom edge has pixels at
X+1 through X+3. The native test at the sprite origin can miss the left
edge of a brick for the entire flight. When the bottom edge is in a
yellow row (Y+3 from 120 through 207), CheckFace tries X+3, Y+3 once.
A hit uses the same grid, scoring, erase and vertical bounce at 5776.
A normal face or corner hit bypasses the retry, so there is no second
award. Upward flight and the other modes keep their original result.
The first incoming Breakanoid serve still skips brick tests.

After the final column moves, AdvanceSound sends command 14h to the native queue
at 67AE. The enemy destruction path at 3C94 sends the same command after
scoring. The wall only requests the effect. The normal paddle sound and
the rest of the native sound driver remain active.

ExpandGrid restores all 33 packed maps before play. Each variation
build checks every expanded cell against the canonical source build.

## Background transitions

ClearScene converts the active player's permanent packed bonus into a
pattern. Zero selects blue, 30 selects green, 60 selects the blue maze
and 90 selects red. The permanent bonus stays at 90 after three clears.
DrawScene selects the descriptor on serve. A final brick starts the
wait for a refill. The next paddle return starts the transition through
NextScene at 6855. Red has no further transitions.

After contact handling, the call at 0997 compares C70B with C6A9.
A wall move defers the next row update. Classic and Speed Mode go
straight to the usual paddle update at 0B34.

LoadScene writes the new scene into C6A7 and the 26 column bases into
C6B0-C6C9. Incoming rows and newly exposed holes use that scene. The
rest of the field changes from top to bottom in 15 updates. C6A8 counts
remaining tile rows from 29 to zero. WipeStep at 871E paints two rows
per update, finishing with the HUD row alone. The ball sprites stay in
front and have no effect on the sweep. Balls caught between the new
bands remain active. PaintRow applies the current scroll offset to all
26 columns. PaintBackground preserves the shadow state and skips
surviving bricks, the lives display, label, meter tiles and countdown digits.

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

FirstRanks and NextRanks cycle all five tables with the original credit
poll between frames. RankHead labels each table and initials prompt.
The fifth card and both ranking screens use SUPER BREAKANOID on the
first line and PROGRESSIVE on the second. ProgressRank draws the two
strings at rows 4 and 6 during initials or 14 and 16 in attract mode.
RankColumns shifts the Breakanoid scores three tiles toward the initials.
RankRounds and EntryScore skip the round numbers and the initials screen
omits the round footer. The record format stays the same in both banks.
Records last for the powered session. See [Speed Mode](SPEED_MODE.md) for the timing rules and [Tournament](TOURNAMENT.md) for the bank layout and shared map loader.
