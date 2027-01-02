; Five modes. All original tasks, IM1, MCU protocol and ROM tests remain.
; Race is separate from Mode, the progressive rules flag. The timers
; store big-endian minute*64+second, centiseconds, fractional carry
; in units of 1/625 centisecond, and the player's next pill index.
; Speed Mode shares the unused end of the progressive column table.
Stock       equ $c6fc      ; player low bytes then high bytes, packed decimal
Shots       equ $c6c4      ; nonzero if the current player has ammunition
PreviousBat equ $c6c5
SpareShadow equ $c6c6       ; off-screen record when the Vaus uses slot 2
Race        equ $c6ca
Timing      equ $c6cb
Clock1      equ $c6cc
Clock2      equ $c6d2
TimeRows    equ $c6d8       ; five parked records through C6FA
DialDelay   equ $c6fb
Texture     equ $c70b
Blue        equ 21
Orange      equ 5
Green       equ 13
Yellow      equ 29
SlowSpeed   equ 5
MidSpeed    equ 6
MidCount    equ 5
FastSpeed   equ 7
TopSpeed    equ 8
TopCount    equ 46         ; rank alone determines the speed of every live ball
    assert TopSpeed == FastSpeed+1
FastCount   equ 29
SupportMin  equ 26         ; F and R unlock together, below halfway only D can fall
RankCut     equ 7          ; a pickup at 52 brings speed 8 back to 7
MultiLimit  equ 5          ; three balls, two get one less unless rank requires five
FreezeLimit equ 6          ; reset both counters, including during multiball
MaxRank     equ 52
WallRows    equ 23         ; three empty 8-pixel rows before the Vaus
StartDepth  equ 12         ; lower edge of the second opening band
LowCells    equ (WallRows-18)*13
LastLowRow  equ LowCells-13
ScoreBank   equ $c680       ; EF79 owner. Only score modes swap C4DF-C4E1.
OtherRanks  equ $c681       ; five 7-byte records then 3 HUD bytes through C6A6
Scene       equ $c6a7
WipeLeft    equ $c6a8
LastScroll  equ $c6a9
ColumnBase  equ $c6b0       ; 26 top tile IDs through C6C9
; Speed Mode uses the inactive progressive background workspace.
; Each player has five lap bytes then five bytes saved at round start.
Lap1        equ ColumnBase
Lap2        equ Lap1+10
LapDisplay  equ $e2c2       ; x=144, second line
TotalDisplay equ $e6c2      ; x=16, second line
Mode        equ $c700
Choice      equ $c701      ; panel index: 0 Classic, 1 Speed, 2 Tournament, 3 timed Tournament, 4 Breakanoid
TourTimes   equ $c7b8      ; parked timed Tournament top five through C7DA
TourRanks   equ $c751      ; 35 record bytes, three HUD bytes
PrevDial    equ $c702
LastStart   equ $c703      ; low two active-low Start bits
; ColumnBase is idle while the credit loop owns the screen.
TipPos      equ ColumnBase
TipDest     equ ColumnBase+2
DialStep    equ 16
Returns     equ $c704
ShortBat    equ $c706
InRally     equ $c707       ; 0 serving, 1 rally, 2 rally waiting for a wall drop
Phase1      equ $c708
Phase2      equ $c709
; In Speed Mode these slots bridge the same player's successful transition.
; ChooseLives clears both before the first serve of a new game.
LaunchCount equ Phase1
NextPower   equ Phase2
NewRow      equ $c70a
DropSeed    equ $c6aa      ; selects the pill type only
PillLeft    equ $c6ac      ; zero holds one release for a non-yellow brick
ClearP1     equ $c6ae      ; 0 playing, 1 awaiting a return, 2 refill this frame
ClearP2     equ $c6af
LastMeter   equ $c6ad      ; painted rank with bit 7 set during Freeze
PillInterval equ 15
ExtraHits   equ $c6ab      ; unspent multiball wait, including after a loss
FreezeHits  equ $c70c      ; returns until thaw and forced drop
PendingRows equ $c70f
PillShadow  equ $c489
Pill        equ $c48d
PreviewBase equ $c710       ; 15 saved tile pairs in Speed only, zero when hidden
; Arkanoid World. Keep the physical IC16 tail even though the CPU cannot map it.
    org 0

; IM1 startup and destructive RAM test before the stack is used.
Reset:
    di
    im 1
    nop
    nop
    jp PowerOn
    push hl
    ld h,$c0
    ld l,a
    ld (hl),$00
    pop hl
    ret
    push hl
    ld h,$c0
    ld l,a
    ld (hl),$01
    pop hl
    ret
    push bc
    push de
    push hl
    jp YieldTask
    db $00,$00 ; 001e
    push bc
    push de
    push hl
    ld a,$01
    jp YieldTask
    ld hl,$c000
    ld b,$0a
    jp $010b
    ld l,a
    ld h,$c0
    ld (hl),$01
    jp $00d8

; Feed watchdog, refresh I/O and dispatch tasks unless nested.
FrameIRQ:
    ld ($d010),a
    push af
    ld a,($c3e0)
    and a
    jr z,$0081
    call SampleControls
    call FrameUI
    call $0222
    call $02d6
    call $6792
    ld hl,$c3e0
    ld (hl),$00
    ei
    call RunTasks
    di
    ld ($c427),sp
    ld hl,($c427)
    ld de,$c000
    sbc hl,de
    ld a,h
    cp $08
    jp nc,$24ab
    ld a,$01
    ld ($c3e0),a
    pop af
    pop hl
    push hl
    push af
    ld de,$c000
    sbc hl,de
    jp nc,$24b0
    pop af
    ei
    ret
    ld ($c423),sp
    ld sp,$c421
    push bc
    push de
    push hl
    push ix
    push iy
    call $0222
    call $02d6
    call $6792
    call SampleControls
    pop iy
    pop ix
    pop hl
    pop de
    pop bc
    ld sp,($c423)
    pop af
    ei
    ret

; C000-C009 hold ten countdowns with saved stack pointers at C00A.
RunTasks:
    ld hl,$c000
    ld a,(hl)
    and a
    jr z,$00d1
    dec (hl)
    jr nz,$00d1
    ld ($c3de),hl
    sla l
    ld a,$0a
    add a,l
    ld l,a
    ld ($c421),sp
    ld e,(hl)
    inc hl
    ld d,(hl)
    ex de,hl
    ld sp,hl
    pop iy
    pop ix
    pop hl
    pop de
    pop bc
    exx
    pop hl
    pop de
    pop bc
    ret
    inc l
    ld a,l
    cp $0a
    jr nz,$00ac
    ret
    ld e,$00
    srl a
    rr e
    rra
    rr e
    rra
    rr e
    ld d,a
    push hl
    ld hl,$c02c
    add hl,de
    ex de,hl
    pop hl
    sla l
    ld c,l
    ld a,$0a
    add a,l
    ld l,a
    ld (hl),e
    inc hl
    ld (hl),d
    ld a,$10
    add a,e
    ld e,a
    jr nc,$00fd
    inc d
    ld hl,$0330
    ld b,$00
    add hl,bc
    ld c,(hl)
    inc hl
    ld b,(hl)
    ex de,hl
    ld (hl),c
    inc hl
    ld (hl),b
    ret
    ld (hl),$00
    inc hl
    djnz $010b
    ret

; Save both register banks before switching stacks.
YieldTask:
    exx
    push bc
    push de
    push hl
    push ix
    push iy
    ld hl,($c3de)
    ld (hl),a
    sla l
    ld a,$0a
    add a,l
    ld l,a
    ld ($c425),sp
    ld de,($c425)
    ld (hl),e
    inc hl
    ld (hl),d
    ld sp,($c421)
    ld hl,($c3de)
    jr $00d1
    db $ff
    assert $ == $0138
; Timing is armed only by the first released ball. A catch during play
; leaves it armed. Test all three slots via the stock last-ball detector.
RaceFrame:
    call RallyDrain
    ld a,(Race)
    or a
    ret z
    call PreviewFrame
    jr z,StopClock
    ld a,(Timing)
    or a
    ret nz
    ld a,($c448)
    or a
    ret nz
    inc a
    jp LaunchExtras
    nop
StopClock:
    jp HidePreview
    defs 2,$ff
PlayerClock:
    ld hl,Clock1
    ld a,($ed6f)
    bit 1,a
    ret z
    ld hl,Clock2
    ret
; Award a spare at the single successful transition into the next map.
RoundLife:
    ld a,(Race)
    or a
    jr z,.round
    call ClearReward
    call NewLap
    ld hl,$ed71
    inc (hl)
.round:
    ld a,($ed72)
    ret
SelectRules:
    jp IsProgressive
    defs $0182-$,0
EndSession:
    ld a,(Race)
    or a
    call nz,CleanHUD
    xor a
    ld (Race),a
    ld (Timing),a
    jp $95bf
LifePolicy:
    ld a,(Race)
    or a
    ret nz
    jp CheckBonus
ContinueGate:
    ld a,(Race)
    or a
    ret nz
    jp ContinuePolicy
PlayerLap:
    ld hl,Lap1
    ld a,($ed6f)
    bit 1,a
    ret z
    ld hl,Lap2
    ret

InitialMeter:
    dec a                  ; invalidate the cached rank after a redraw
    ld (LastMeter),a
    jp DrawStats
FinalCost:
    call LapLimit
    ret c
    jp BossCost
    assert $ <= $01be
    if $ < $01be
        defs $01be-$,0
    endif
; Round 2 in the native tile order. ExpandGrid decodes the copy spans.
Packed02:
    db $00,$99,$01,$01,$8d,$0d,$05,$8d,$0d,$0a,$8c,$1a,$09,$0d,$8d,$0d
    db $11,$8d,$0d,$16,$88,$4e,$06,$83,$1a,$15,$19,$88,$4e,$85,$0d,$1e
    db $88,$41,$0e,$83,$1a,$1d,$01,$88,$4e,$85,$0d,$05,$88,$1a,$16,$84
    db $0d,$09,$8a,$1a,$85,$70,$03,$8b,$01,$12,$00,$a6,$01,$7f
    assert $ == $01fc
; A selects the live bank. The original HUD, comparison, initials entry
; and two-player paths always use the native addresses. Exchanges happen
; in the menu and attract task only, with no yield in the middle.
SelectScores:
    ld hl,ScoreBank
    cp (hl)
    ret z
    ld (hl),a
    ld de,OtherRanks
.exchange:
    ld hl,$ef79
    ld b,5*7
    call .swap
    ld hl,$c4df
    ld b,3
    call .swap
    jp $2640
.swap:
    ld c,(hl)
    ld a,(de)
    ld (hl),a
    ld a,c
    ld (de),a
    inc hl
    inc de
    djnz .swap
    ret
    assert $ <= $0222
    if $ < $0222
        defs $0222-$,0
    endif
    assert $ == $0222
    db $cd,$2c,$02,$cd,$51,$02,$cd,$96,$02,$c9,$dd,$21,$2b,$c4 ; 0222
    db $3a,$0c,$d0,$cb,$67,$cd,$41,$02,$dd,$21,$2d,$c4,$3a,$0c,$d0,$cb ; 0230
    db $6f,$3e,$ff,$20,$08,$af,$dd,$be,$00,$c8,$dd,$34,$01,$dd,$77,$00 ; 0240
    db $c9,$dd,$21,$2b,$c4,$3a,$c1,$c4,$07,$07,$07,$cd,$68,$02,$dd,$21 ; 0250
    db $2d,$c4,$3a,$c1,$c4,$07,$07,$07,$e6,$06,$16,$00,$5f,$21,$20,$03 ; 0260
    db $3a,$ff,$bf,$fe,$76,$28,$03,$21,$28,$03,$19,$dd,$7e,$01,$96,$d8 ; 0270
    db $dd,$77,$01,$3e,$ef,$cd,$ae,$67,$3e,$05,$cd,$ae,$67,$23,$3a,$32 ; 0280
    db $c4,$86,$32,$32,$c4,$c9,$3a,$31,$c4,$a7,$20,$0b,$3a,$32,$c4,$fe ; 0290
    db $09,$30,$04,$cd,$2c,$20,$c9,$cd,$38,$20,$c9,$3a,$32,$c4,$fe,$09 ; 02a0
    db $d0,$dd,$21,$2f,$c4,$3a,$0c,$d0,$cb,$57,$cd,$41,$02,$dd,$7e,$01 ; 02b0
    db $a7,$c8,$21,$32,$c4,$86,$77,$dd,$36,$01,$00,$3e,$ef,$cd,$ae,$67 ; 02c0
    db $3e,$05,$cd,$ae,$67,$c9,$3a,$31,$c4,$a7,$c0,$cd,$ab,$02,$3a,$0c ; 02d0
    db $d0,$cb,$5f,$28,$05,$af,$32,$31,$c4,$c9,$f3,$cd,$bf,$95,$3e,$0e ; 02e0
    db $32,$ff,$c7,$cd,$38,$20,$cd,$17,$21,$cd,$d0,$21,$3e,$ff,$32,$31 ; 02f0
    db $c4,$11,$1b,$03,$21,$60,$e4,$af,$cd,$f1,$21,$11,$00,$00,$06,$03 ; 0300
    db $32,$10,$d0,$1b,$7b,$b2,$20,$f8,$10,$f6,$c7,$04,$54,$49,$4c,$54 ; 0310
    db $01,$02,$01,$01,$01,$02,$01,$01,$01,$06,$02,$01,$01,$02,$01,$01 ; 0320
    db $92,$91,$f7,$30,$00,$00,$23,$36,$b5,$05,$82,$80,$ea,$4e,$e2,$76 ; 0330

; Send 0000-BFFE inclusive to the MCU. Require 55 then zero.
StreamProgram:
    ld a,($d00c)
    bit 6,a
    jr z,StreamProgram
    xor a
    ld ($d018),a
    ld ($d010),a
    ld hl,$0000
    ld a,($d00c)
    bit 6,a
    jr z,$0351
    ld a,(hl)
    ld ($d018),a
    ld ($d010),a
    ld a,($d00c)
    bit 6,a
    jr z,$035f
    inc hl
    ld a,l
    cp $ff
    jr nz,$0351
    call $0490
    ld a,h
    cp $bf
    jr nz,$0351
    ld a,($d00c)
    bit 7,a
    jr nz,$0374
    call $2117
    ld a,($d018)
    cp $55
    jr nz,$0398
    ld a,($d00c)
    bit 7,a
    jr nz,$0385
    call $21d0
    ld a,($d018)
    ld ($ed8a),a
    and a
    jr z,$03bb
    db $32,$35,$c4,$af,$21,$20,$e5,$11 ; 0398
    db $aa,$03,$cd,$d2,$03,$32,$10,$d0,$18,$fb,$10,$42,$41,$44,$20,$48 ; 03a0
    db $41,$52,$44,$57,$41,$52,$45,$20,$20,$20,$20
    ld a,$00
    rst $30    ; start task A
    call $0459
    call $202c
    ei
    ld a,($c435)
    and a
    jr z,$03c5
    db $18,$fd,$cd,$92,$67 ; 03cb
    db $18,$f3,$c5,$f5,$f5,$1a,$47,$0e,$ff,$f1,$07,$07,$07,$13,$eb,$12 ; 03d0
    db $13,$ed,$a0,$1b,$cd,$0d,$21,$10,$f6,$f1,$c1,$c9,$21,$00,$00,$3a ; 03e0
    db $0c,$d0,$cb,$77,$28,$f9,$7e,$32,$18,$d0,$32,$10,$d0,$3a,$0c,$d0 ; 03f0
    db $cb,$77,$28,$f9,$23,$7d,$fe,$ff,$20,$e5,$cd,$90,$04,$7c,$fe,$bf ; 0400
    db $20,$dd,$3a,$0c,$d0,$cb,$7f,$20,$f9,$cd,$17,$21,$3a,$18,$d0,$fe ; 0410
    db $55,$20,$13,$3a,$0c,$d0,$cb,$7f,$20,$f9,$cd,$d0,$21,$3a,$18,$d0 ; 0420
    db $32,$8a,$ed,$a7,$28,$23,$32,$35,$c4,$af,$21,$20,$e5,$11,$aa,$03 ; 0430
    db $cd,$d2,$03,$32,$10,$d0,$18,$fb,$10,$42,$41,$44,$20,$48,$41,$52 ; 0440
    db $44,$57,$41,$52,$45,$20,$20,$20,$20
    push hl
    push de
    push bc
    ld a,e
    push hl
    ld a,d
    ld d,a
    add a,h
    ld h,l
    ld l,e
    ld e,a
    jr nc,$0467
    inc d
    pop bc
    add hl,bc
    inc de
    ld hl,$034e
    ld de,$03ec
    ld bc,$006d
    ld a,(de)
    cpi
    jr nz,$047f
    inc de
    ld a,b
    or c
    jr nz,$0473
    jr $048c
    ld a,r
    ld ($c432),a
    ld ($c433),a
    ld ($c434),a
    ld i,a
    pop bc
    pop de
    pop hl
    ret
    push hl
    ld a,h
    srl a
    srl a
    srl a
    and $1e
    ld hl,$04b3
    call $2050
    ld a,(hl)
    ld ($e32b),a
    xor a
    ld ($e32a),a
    inc hl
    ld a,(hl)
    ld ($e2eb),a
    xor a
    ld ($e2ea),a
    pop hl
    ret
    db $31,$31,$31,$30,$20,$39,$20,$38,$20,$37,$20,$36,$20 ; 04b3
    db $35,$20,$34,$20,$33,$20,$32,$20,$31,$20,$30,$00 ; 04c0
    assert $ == $04cc
; The stock drawing pass counts bricks. Keep a one-cell reserve for
; the MCU round-clear test, including when a ball erases the last brick.
PaintRound:
    call DrawScene
    ld a,(Mode)
    or a
    ret z
    ld hl,$ed83
    inc (hl)
    jp RestoreLower
ServeSpeed:
    ld ($c462),a
    ld a,(Mode)
    or a
    ret z
    xor a
    ld (Returns),a
    ld (ShortBat),a
    ld (InRally),a
    ld (Texture),a
    jp NewRally
    assert $ <= $04fa
    if $ < $04fa
        defs $04fa-$,0
    endif
    dw SUM0
    assert $ == $04fc
; Preview and emission share this read-only selector. HL returns the
; player's cursor, C the effective index, A the native pickup ID.
NextPill:
    call PlayerClock
    ld a,l
    add a,5
    ld l,a
    ld c,(hl)
    ld a,c
    cp 2
    jr nz,.lookup
    push hl
    call PreviewCount
    pop hl
    cp 3
    jr c,.lookup
    inc c
.lookup:
    push hl
    ld hl,PillOrder
    ld a,c
    call $2050
    ld a,(hl)
    pop hl
    ret
PillOrder:
    db 2,3,6,1            ; Extend, Catch, Disruption, Laser

; Ordinary cells normally test bit 1. Speed Mode goes directly to
; the destruction path shared with the final hit on a silver cell.
ColorGate:
    ld a,(Race)
    or a
    jp nz,$5994
    bit 1,(hl)
    jp z,$5994
    jp $591a

ResetStock:
    ld hl,Stock
    jp $546b
    assert $ <= $0538
    if $ < $0538
        defs $0538-$,0
    endif
; The arcade serve spans seven headings in 1/32-turn increments.
; R advances five fetches on a retry, so straight down cannot loop.
ServeAngle:
    ld a,r
    and 7
    cp 3
    jr z,ServeAngle
    add a,13
    ld (ix+3),a
    xor a
    ld (ix+6),a            ; clear paddle latch and motion fraction
    ld (ix+11),a           ; release for the next normal movement tick
    jp $0997
    assert $ <= $054f
    if $ < $054f
        defs $054f-$,0
    endif
; Round 4 in the native tile order. ExpandGrid decodes the copy spans.
Packed04:
    db $00,$b4,$01,$05,$09,$0d,$03,$15,$00,$1e,$01,$06,$09,$0d,$00,$00
    db $84,$0c,$19,$00,$01,$05,$0a,$0d,$03,$00,$00,$0d,$03,$16,$19,$1d
    db $85,$20,$16,$00,$00,$83,$18,$1d,$01,$87,$20,$00,$84,$0c,$05,$00
    db $0d,$84,$14,$00,$00,$84,$0c,$09,$87,$20,$83,$48,$05,$83,$48,$15
    db $1a,$84,$20,$00,$01,$84,$5c,$85,$20,$0a,$84,$68,$0e,$83,$68,$83
    db $38,$85,$68,$84,$5c,$87,$20,$86,$48,$86,$88,$86,$68,$02,$00,$0a
    db $0e,$97,$68,$87,$20,$7f
    assert $ == $05b5

; Verify page 2 before setting up the current board.
ServeTask:
    rst $20    ; yield one frame
    xor a
    ld ($c436),a
    ld hl,$2000
    ld bc,$1000
    ld a,($c436)
    add a,(hl)
    ld ($c436),a
    inc hl
    dec bc
    ld a,b
    or c
    jr nz,$05c0
    ld a,($c436)
    ld hl,$3546
    cp (hl)
    jr z,$05de
    ld ($ee75),a
    ld ($c66c),a
    im 2
    xor a
    ld ($c474),a
    ld ($c4c4),a
    ld hl,$c4fe
    ld b,$09
    ld (hl),a
    inc hl
    djnz $05ea
    ld a,$01
    ld ($c4d5),a
    call ResetPowers
    call $212f
    ld hl,$c463
    ld de,$c464
    ld bc,$000a
    ld (hl),$00
    ldir
    ld a,($ed72)
    cp $20
    ld ($ed83),a
    jr z,$063f
    rst $20    ; yield one frame
    ld hl,$0683
    ld de,$076e
    ld b,$20
    ld a,(de)
    cp (hl)
    jr nz,$0623
    inc hl
    inc de
    djnz $0619
    jr $062b
    ld a,$ee
    call $67ae
    ld ($c4ce),a
    ld a,($c47b)
    res 6,a
    ld ($c47b),a
    ld a,($ed72)
    and $03

; Draw the background and populate ED83 from the active brick grid.
PaintBoard:
    assert $ == $0638
    call PaintRound
    assert $ == $063b
    rst $20    ; yield one frame
    call ReadyStats
    call $214e
    ld a,$48
    ld ($c439),a
    ld ix,$c46b
    ld (ix+$00),$01
    ld (ix+$01),$00
    ld (ix+$02),$00
    ld ix,$c43d
    ld (ix+$03),$04
    ld (ix+$04),$01
    ld (ix+$10),$01
    ld (ix+$1c),$01
    ld a,($ed72)
    cp $20
    jr z,$06c6
    ld a,($ef66)
    and a
    jr nz,$06c6
    call $21d0
    ld a,$0b
    call $67ae
    call RoundPrompt
    ld b,$1e
    ld h,$d0
    ld l,$0c
    bit 6,(hl)
    jr z,$0689
    ld a,($c4c7)
    inc a
    ld ($c4c7),a
    push hl
    ld hl,$7e98
    call $2050
    ld a,(hl)
    pop hl
    ld ($d018),a
    rst $20    ; yield one frame
    djnz $0689
    call PlayerPrompt
    ld b,$32
    ld h,$d0
    ld l,$0c
    bit 6,(hl)
    jr z,$06ac
    ld a,($c4c7)
    inc a
    ld ($c4c7),a
    push hl
    ld hl,$7e98
    call $2050
    ld a,(hl)
    pop hl
    ld ($d018),a
    rst $20    ; yield one frame
    djnz $06ac
    ld de,$1986
    ld a,$80
    ld ($c43a),a
    ld b,a
    ld a,($c4c7)
    inc a
    ld ($c4c7),a
    push hl
    ld hl,$7e98
    call $2050
    ld a,b
    add a,(hl)
    pop hl
    ld hl,$d00d
    dec hl
    bit 6,(hl)
    jr z,$06e4
    ld ($d018),a
    bit 6,(hl)
    jr z,$06eb
    ld hl,$b692
    ld a,($d00c)
    bit 7,a
    jr nz,$06f2
    add hl,de
    call $21d0
    ld a,(hl)

; MCU supplies initial ball speed. A new serve rebuilds both paddle halves.
SetServeSpeed:
    assert $ == $06fe
    call ServeSpeed
    assert $ == $0701
    ld ($c471),hl
    ld a,$03
    rst $30    ; start task A
    ld a,$06
    rst $30    ; start task A
    call $0e4a
    rst $20    ; yield one frame
    ld a,($ef66)
    and a
    jr z,$0717
    call $292b
    ld hl,$0e48
    ld de,$c4a7
    ld bc,$0002
    ldir
    ld hl,$c4a5
    assert $ == $0725
    call StartPreview
    ld a,($c43a)
    nop
    assert $ == $072c
    ld ($c461),a
    xor a
    ld ($ef63),a
    ld ($c470),a
    ld ($c473),a
    ld ($c47a),a
    ld a,$78
    ld ($c448),a
    rst $20    ; yield one frame
    ld a,$ff
    ld ($c4c4),a
    rst $20    ; yield one frame
    ld a,($ef66)
    and a
    jr nz,$0754
    ld a,($c47c)
    ld ($c461),a
    call UpdatePaddle
    ld a,($c43a)
    sub (ix+$08)
    ld hl,$0000
    ld ($c478),hl
    ld ($c476),hl
    ld ($c665),hl
    ld ($c667),hl
    jr BallFrame
    db $06,$1e ; 076e
    db $26,$d0,$2e,$0c,$cb,$76,$28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5 ; 0770
    db $21,$98,$7e,$cd,$50,$20,$7e,$e1,$32,$18,$d0,$e7,$10,$e6 ; 0780

; MCU 92 command consumes ED83 to detect round clear.
BallFrame:
    ld a,($ed8a)
    ld h,a
    ld a,($ee75)
    or h
    jr nz,$0795
    ld a,($c4c4)
    ld ($c475),a
    xor a
    ld ($c4c4),a
    ld a,($c4c7)
    inc a
    ld ($c4c7),a
    push hl
    ld hl,$7e98
    call $2050
    ld a,$92
    add a,(hl)
    pop hl
    ld hl,$d00d
    dec hl
    bit 6,(hl)
    jr z,$07b8
    ld ($d018),a
    bit 6,(hl)
    jr z,$07bf
    ld a,($ed83)
    ld ($d018),a
    ld hl,($ed74)
    inc hl
    ld ($ed74),hl
    ld a,($ef64)
    ld hl,($ed74)
    ld de,$0700
    sbc hl,de
    jr c,$07fe
    jr nz,$07e2
    inc a
    jr $07fe
    ld hl,($ed74)
    ld de,$0e00
    sbc hl,de
    jr c,$07fe
    jr nz,$07f1
    inc a
    jr $07fe
    ld hl,($ed74)
    ld de,$1500
    sbc hl,de
    jr c,$07fe
    jr nz,$07fe
    inc a
    cp $03
    jr c,$0804
    ld a,$03
    ld ($ef64),a
    ld a,($d00c)
    bit 7,a
    jr nz,$0807
    ld hl,($c478)
    inc hl
    ld ($c478),hl
    ld de,$1518
    and a
    sbc hl,de
    jr nz,$0822
    ld a,$01
    call AutoHatch
    ld hl,($c471)
    ld a,(hl)
    and a
    jr nz,$083a
    ld ($ef62),a
    ld a,$03
    rst $08
    ld a,$06
    rst $08
    ld a,$00
    rst $10
    xor a
    rst $18    ; suspend for A frames
    ld a,$03
    rst $18    ; suspend for A frames
    ld a,($ef62)
    and a
    jr z,$0856
    ld a,$ff
    ld ($c4c4),a
    call LossBurst
    ld a,($ed86)
    ld ($c4c4),a
    ld a,$00
    rst $10
    xor a
    rst $18    ; suspend for A frames
    ld a,$03
    rst $18    ; suspend for A frames
    ld a,($c475)
    ld ($c4c4),a
    ld hl,$c46a
    ld a,(hl)
    dec hl
    cp (hl)
    call nz,$09bf
    cp $02
    jr nz,$0879
    ld hl,$c46c
    ld a,(hl)
    inc hl
    or (hl)
    jr nz,$0879
    ld a,$00
    ld ($c469),a
    ld ($c46a),a
    ld a,($c437)
    inc a
    ld ($c437),a
    cp $0c
    call z,$0e16
    call DropFrame
    ld a,($c46d)
    and a
    jr z,$08a5
    ld ix,$c455
    ld a,($c462)
    ld (ix+$02),a
    ld hl,$c4ad
    call ExtraMotion
    ld iy,$c4ad
    call $56c0
    ld a,($c46c)
    and a
    jr z,$08c4
    ld ix,$c449
    ld a,($c462)
    ld (ix+$02),a
    ld hl,$c4a9
    call ExtraMotion
    ld iy,$c4a9
    call $56c0
    jr $08f0
    ld a,($c46d)
    and a
    jr z,$08f0
    ld hl,$c4ad
    ld de,$c4a9
    ld bc,$0004
    ldir
    ld hl,$c4ad
    call $0b2f
    ld hl,$c455
    ld de,$c449
    ld bc,$000c
    ldir
    ld a,($c46d)
    ld ($c46c),a
    xor a
    ld ($c46d),a
    ld a,($c46b)
    and a
    jr z,$096b
    ld ix,$c43d
    ld a,($c462)
    ld (ix+$02),a

; Stock contact count EF63 may advance speed and adjust angle.
ChooseSpeed:
    assert $ == $0900
    jp SpeedPolicy
    assert $ == $0903
    ld hl,$094c
    call $2050
    ld a,($ef63)
    cp (hl)
    jr c,$095c
    ld a,(ix+$03)
    cp $08
    jr c,$091a
    cp $18
    jr c,$095c
    xor a
    ld ($ef63),a
    ld a,($c462)
    cp $0e
    jr nc,$0929
    inc a
    ld ($c462),a
    ld a,(ix+$03)
    and $07
    bit 2,a
    jr z,$0935
    dec a
    jr $0936
    inc a
    ld b,a
    ld a,(ix+$03)
    and $18
    or b
    ld (ix+$03),a
    jr $095c
    db $09,$47,$41,$4d,$45,$20,$4f,$56,$45,$52,$00,$19,$19,$23 ; 0942
    db $23,$2d,$3c,$50,$78,$8c,$a0,$b4,$c8,$dc,$f0,$ff
    ld hl,$c4a5
    call $10ca
    ld iy,$c4a5
    call $56c0
    jr $0997
    ld a,($c46c)
    and a
    jr z,$0997
    ld hl,$c4a9
    ld de,$c4a5
    ld bc,$0004
    ldir
    ld hl,$c449
    ld de,$c43d
    ld bc,$000c
    ldir
    ld hl,$c4a9
    call $0b2f
    ld a,($c46c)
    ld ($c46b),a
    xor a
    ld ($c46c),a
    assert $ == $0997
    call WipeFrame
    call RaceFrame
    call TrackPaddle
    rst $20    ; yield one frame
    jp BallFrame
    ld hl,($ed88)
    ld b,$ea
    ld a,($c66a)
    cp (hl)
    jr nz,$09b4
    inc hl
    djnz $09ac
    and a
    ret
    dec a
    cp (hl)
    jr nz,$09bd
    ld a,($c66c)
    jr $09af
    scf
    ret
    db $fe ; 09bf
    db $02,$c8,$f5,$3a,$69,$c4,$32,$6a,$c4,$fe,$02,$28,$4c,$fe,$01,$28 ; 09c0
    db $1f,$3e,$01,$32,$41,$c4,$21,$48,$0e,$11,$a7,$c4,$ed,$a0,$ed,$a0 ; 09d0
    db $21,$a9,$c4,$11,$aa,$c4,$01,$07,$00,$36,$00,$ed,$b0,$c3,$68,$0a ; 09e0
    db $3e,$02,$32,$41,$c4,$21,$a5,$c4,$11,$a9,$c4,$7e,$c6,$08,$12,$23 ; 09f0
    db $13,$ed,$a0,$d9,$21,$90,$1b,$cd,$ba,$20,$3e,$a8,$b4,$d9,$77,$d9 ; 0a00
    db $7d,$d9,$ed,$a0,$77,$3c,$12,$18,$4f,$21,$48,$0e,$11,$a7,$c4,$ed ; 0a10
    db $a0,$ed,$a0,$dd,$21,$3d,$c4,$dd,$36,$04,$01,$21,$3d,$c4,$11,$49 ; 0a20
    db $c4,$01,$18,$00,$ed,$b0,$dd,$7e,$03,$47,$3d,$4f,$e6,$07,$20,$02 ; 0a30
    db $0c,$0c,$dd,$71,$0f,$78,$3c,$4f,$e6,$07,$20,$02,$0d,$0d,$dd,$71 ; 0a40
    db $1b,$21,$a5,$c4,$11,$a9,$c4,$01,$08,$00,$ed,$b0,$dd,$21,$6b,$c4 ; 0a50
    db $dd,$36,$01,$01,$dd,$36,$02,$01,$f1,$c9 ; 0a60

; A ball beyond F7 becomes inactive. EF62 marks the loss.
DetectDrain:
    ld a,($c46b)
    and a
    jr z,$0a80
    ld a,($c4a5)
    cp $f8
    jr c,$0a80
    ld hl,$c4a5
    call $0b2f
    ld ($c46b),a
    ld a,($c46c)
    and a
    jr z,$0a96
    ld a,($c4a9)
    cp $f8
    jr c,$0a96
    ld hl,$c4a9
    call $0b2f
    ld ($c46c),a
    ld a,($c46d)
    and a
    jr z,$0aac
    ld a,($c4ad)
    cp $f8
    jr c,$0aac
    ld hl,$c4ad
    call $0b2f
    ld ($c46d),a
    ld hl,$c46b
    ld b,$03
    xor a
    cp (hl)
    jr nz,$0abe
    inc hl
    djnz $0ab2
    ld a,$ff
    ld ($ef62),a
    ret
    db $21,$fe ; 0abe
    db $c4,$cb,$46,$28,$1e,$23,$23,$7e,$fe,$d9,$38,$17,$fe,$f0,$30,$13 ; 0ac0
    db $2b,$3a,$3a,$c4,$d6,$20,$be,$30,$0a,$c6,$20,$be,$38,$05,$2b,$cb ; 0ad0
    db $e6,$cb,$f6,$21,$01,$c5,$cb,$46,$28,$1e,$23,$23,$7e,$fe,$d9,$38 ; 0ae0
    db $17,$fe,$f0,$30,$13,$2b,$3a,$3a,$c4,$d6,$20,$be,$30,$0a,$c6,$20 ; 0af0
    db $be,$38,$05,$2b,$cb,$e6,$cb,$f6,$21,$04,$c5,$cb,$46,$28,$1e,$23 ; 0b00
    db $23,$7e,$fe,$d9,$38,$17,$fe,$f0,$30,$13,$2b,$3a,$3a,$c4,$d6,$20 ; 0b10
    db $be,$30,$0a,$c6,$20,$be,$38,$05,$2b,$cb,$e6,$cb,$f6,$a7,$c9,$af ; 0b20
    db $77,$23,$77,$c9,$dd,$21,$b1,$c4,$21,$63,$c4,$cb,$7e,$20,$5c,$3a ; 0b30
    db $65,$c4,$be,$20,$20,$c5,$3a,$39,$c4,$47,$dd,$7e,$02,$e6,$07,$b0 ; 0b40
    db $dd,$77,$02,$dd,$77,$06,$47,$3a,$65,$c4,$fe,$02,$20,$03,$dd,$70 ; 0b50
    db $0a,$c1,$c3,$82,$0c,$a7,$20,$14,$7e,$32,$64,$c4,$fe,$02,$20,$07 ; 0b60
    db $f5,$3e,$09,$cd,$ae,$67,$f1,$cb,$ff,$77,$18,$08,$cb,$fe,$3a,$8a ; 0b70
    db $ed,$32,$64,$c4,$cd,$91,$0c,$11,$83,$0c,$cd,$4a,$20,$1a,$32,$66 ; 0b80
    db $c4,$32,$68,$c4,$af,$32,$67,$c4,$c3,$82,$0c,$3a,$68,$c4,$a7,$28 ; 0b90
    db $07,$3d,$32,$68,$c4,$c3,$82,$0c,$3a,$66,$c4,$32,$68,$c4,$cd,$91 ; 0ba0
    db $0c,$cb,$27,$21,$87,$0c,$cd,$56,$20,$eb,$e9,$21,$20,$0f,$cd,$ba ; 0bb0
    db $20,$3a,$64,$c4,$a7,$3a,$67,$c4,$20,$04,$47,$3e,$09,$90,$cb,$27 ; 0bc0
    db $0e,$48,$fe,$0e,$20,$02,$0e,$60,$cd,$50,$20,$7c,$b1,$67,$3a,$67 ; 0bd0
    db $c4,$3c,$32,$67,$c4,$fe,$0a,$20,$03,$cd,$9a,$0c,$dd,$75,$03,$dd ; 0be0
    db $74,$02,$23,$dd,$75,$07,$dd,$74,$06,$c3,$82,$0c,$dd,$21,$b1,$c4 ; 0bf0
    db $21,$d0,$0b,$cd,$ba,$20,$23,$3e,$48,$b4,$dd,$77,$0a,$dd,$75,$0b ; 0c00
    db $3a,$64,$c4,$a7,$3a,$67,$c4,$20,$1a,$fe,$07,$20,$0d,$af,$dd,$77 ; 0c10
    db $09,$dd,$77,$08,$32,$86,$c4,$32,$85,$c4,$dd,$35,$01,$dd,$34,$05 ; 0c20
    db $c3,$6e,$0c,$a7,$20,$0c,$dd,$7e,$01,$d6,$08,$dd,$77,$09,$dd,$36 ; 0c30
    db $08,$e8,$dd,$34,$01,$dd,$35,$05,$dd,$7e,$01,$fe,$d9,$30,$09,$dd ; 0c40
    db $7e,$05,$fe,$16,$38,$0d,$18,$16,$dd,$35,$01,$dd,$35,$05,$dd,$35 ; 0c50
    db $09,$18,$0b,$dd,$34,$01,$dd,$34,$05,$dd,$34,$09,$18,$00,$3a,$67 ; 0c60
    db $c4,$3c,$32,$67,$c4,$fe,$08,$20,$09,$cd,$9a,$0c,$c3,$82,$0c,$cd ; 0c70
    db $9a,$0c,$c9,$00,$03,$01,$00,$00,$00,$bb,$0b,$fc,$0b,$7f,$0c,$00 ; 0c80
    db $00,$3a,$64,$c4,$47,$3a,$65,$c4,$b0,$c9,$3a,$64,$c4,$32,$65,$c4 ; 0c90
    db $3a,$63,$c4,$cb,$bf,$32,$63,$c4 ; 0ca0

; Move both sprite halves and publish C43A and C43B.
UpdatePaddle:
    ld ix,$c4b1
    push hl
    ld hl,$c461
    ld a,($ef66)
    and a
    jr z,$0cbb
    ld a,($c4a6)
    jr $0cbe
    ld a,($c47c)
    ld b,a
    sub (hl)
    ld (hl),b
    ld b,a
    ld a,(ix+$01)
    add a,b
    jr nc,$0cdd
    bit 7,b
    jr z,$0ce7
    ld a,(ix+$05)
    add a,b
    cp $16
    jp c,$0db7
    cp $d9
    jp nc,$0db7
    jp $0de0
    bit 7,b
    jp nz,$0db7
    cp $d9
    jp c,$0de0
    ld a,$d9
    sub (ix+$01)
    ld b,a
    ld (ix+$01),$d9
    add a,(ix+$05)
    ld (ix+$05),a
    ld a,($c465)
    cp $02
    jr z,$0d07
    ld a,($c463)
    and $0f
    cp $02
    jr nz,$0d0e
    ld a,b
    add a,(ix+$09)
    ld (ix+$09),a
    db $3a,$ce ; 0d0e
    db $c4,$a7,$ca,$05,$0e,$3e,$18,$cd,$ae,$67,$3e,$03,$cf,$21,$89,$c4 ; 0d10
    db $11,$8a,$c4,$01,$27,$00,$36,$00,$ed,$b0,$3a,$65,$c4,$e6,$0f,$fe ; 0d20
    db $02,$28,$15,$3a,$63,$c4,$e6,$0f,$fe,$02,$28,$0c,$21,$b9,$c4,$cd ; 0d30
    db $34,$0e,$21,$85,$c4,$cd,$34,$0e ; 0d40
    assert $ == $0d48
; The exit animation hides every ball before RoundLife sees the board.
    ld a,(Race)
    or a
    call nz,SaveBalls
    xor a
    ld hl,$c46b
    ld (hl),a
    inc hl
    ld (hl),a
    inc hl
    ld (hl),a
    assert $ == $0d58
    db $dd,$21,$b1,$c4,$dd,$7e,$01,$fe ; 0d58
    db $f8,$28,$03,$dd,$34,$01,$dd,$7e,$05,$fe,$f8,$28,$03,$dd,$34,$05 ; 0d60
    db $3a,$65,$c4,$e6,$0f,$fe,$02,$28,$09,$3a,$63,$c4,$e6,$0f,$fe,$02 ; 0d70
    db $20,$0a,$dd,$7e,$09,$fe,$f8,$28,$03,$dd,$34,$09,$e1,$e5,$cd,$ab ; 0d80
    db $0e,$e7,$dd,$7e,$01,$fe,$f8,$20,$c3,$dd,$7e,$05,$fe,$f8,$20,$bc ; 0d90
    db $e1,$06,$64,$11,$10,$00,$cd,$23,$27,$e7,$10,$f7,$af,$32,$83,$ed ; 0da0
    db $32,$62,$ef,$32,$ce,$c4,$c9
    ld a,$16
    sub (ix+$05)
    ld b,a
    ld (ix+$05),$16
    add a,(ix+$01)
    ld (ix+$01),a
    ld a,($c465)
    cp $02
    jr z,$0dd7
    ld a,($c463)
    and $0f
    cp $02
    jr nz,$0e05
    ld a,b
    add a,(ix+$09)
    ld (ix+$09),a
    jr $0e05
    ld a,b
    add a,(ix+$01)
    ld (ix+$01),a
    ld a,b
    add a,(ix+$05)
    ld (ix+$05),a
    ld a,($c465)
    cp $02
    jr z,$0dfe
    ld a,($c463)
    and $0f
    cp $02
    jr nz,$0e05
    ld a,b
    add a,(ix+$09)
    ld (ix+$09),a
    pop hl
    call $0eab
    ld a,(ix+$01)
    ld ($c43a),a
    ld a,(ix+$05)
    ld ($c43b),a
    ret
    xor a
    ld ($c437),a
    ld a,($c438)
    inc a
    ld ($c438),a
    cp $06
    jr nz,$0e29
    xor a
    ld ($c438),a
    ld hl,$0e40
    call $2050
    ld a,(hl)
    ld ($c439),a
    ret
    db $36,$00,$23,$36,$00,$23,$36,$00,$23,$36,$00,$c9 ; 0e34
    db $48,$50,$58,$60,$58,$50,$e0,$80,$61,$b8
    ld b,$06
    ld a,b
    cp $02
    call z,$0eab
    ld hl,$0e6f
    ld a,b
    dec a
    sla a
    call $2056
    ex de,hl
    ld de,$0e7b
    ld a,b
    dec a
    call $204a
    ld a,(de)
    call $0e81
    ld a,$05
    rst $18    ; suspend for A frames
    djnz $0e4c
    ret
    db $20 ; 0e6f
    db $0f,$00,$0f,$e0,$0e,$c0,$0e,$a0,$0e,$80,$0e,$50,$50,$58,$60,$48 ; 0e70
    db $48
    call $20ba
    ld ix,$c4b1
    ld (ix+$03),l
    or h
    ld h,a
    ld (ix+$02),h
    inc hl
    ld (ix+$07),l
    ld (ix+$06),h
    ld a,$e8
    ld (ix+$00),a
    ld (ix+$04),a
    ld a,($c43a)
    ld (ix+$01),a
    sub $10
    ld (ix+$05),a
    ret
    push hl
    push de
    push bc
    ld hl,$c4b1
    ld de,$c47d
    ld b,$02
    ld a,($c465)
    cp $02
    jr z,$0ec6
    ld a,($c463)
    and $0f
    cp $02
    jr nz,$0ec7
    inc b
    ld a,(hl)
    add a,$04
    ld (de),a
    inc de
    inc hl
    ld a,(hl)
    add a,$04
    ld (de),a
    inc de
    inc hl
    ld a,(hl)
    and $07
    or $40
    ld (de),a
    inc de
    inc hl
    ldi
    inc bc
    djnz $0ec7
    pop bc
    pop de
    pop hl
    ret
    ld a,$1a
    call $67ae
    ld hl,$c47d
    ld de,$c47e
    ld bc,$003f
    ld (hl),$00
    ldir
    ld hl,$0f20
    ld a,$50
    call $0e81
    call $0eab
    ld a,$03
    rst $08
    ld a,$0a
    rst $18    ; suspend for A frames
    ld hl,$1060
    ld a,$48
    call $0e81
    ld a,$05
    rst $18    ; suspend for A frames
    ld hl,$1080
    ld a,$60
    call $0e81
    ld a,$0a
    rst $18    ; suspend for A frames
    db $21,$b1,$c4 ; 0f1d
    db $11,$b2,$c4,$01,$0b,$00,$36,$00,$ed,$b0,$21,$7d,$c4,$11,$7e,$c4 ; 0f20
    db $01,$07,$00,$36,$00,$ed,$b0,$3e,$00,$32,$38,$c4
    call DeathNotice
    db $cd
    db $ba,$20,$4d,$7c,$32,$6e,$c4,$21,$a3,$0f,$3a,$38,$c4,$cb,$27,$cd ; 0f40
    db $56,$20,$1a,$47,$21,$7d,$c4,$cd,$83,$0f,$21,$ab,$0f,$3a,$38,$c4 ; 0f50
    db $cd,$50,$20,$46,$e7,$10,$fd,$3a,$38,$c4,$3c,$32,$38,$c4,$fe,$04 ; 0f60
    db $20,$d5,$21,$7d,$c4,$11,$7e,$c4
    call DebrisSize
    db $36,$00,$ed,$b0,$3e
    db $3c,$df,$c9,$c5,$13,$1a,$4f,$13,$1a,$c6,$e8,$77,$23,$79,$47,$3a ; 0f80
    db $3a,$c4,$80,$77,$23,$3a,$6e,$c4,$f6,$48,$77,$23,$c1,$71,$23,$0c ; 0f90
    db $10,$e1,$c9,$af,$0f,$bc,$0f,$bc,$0f,$cf,$0f,$06,$08,$0a,$0c,$06 ; 0fa0
    db $f0,$f8,$f0,$00,$f0,$08,$00,$f8,$00,$00,$00,$08,$09,$e8,$f8,$e8 ; 0fb0
    db $00,$e8,$08,$f8,$f8,$f8,$00,$f8,$08,$08,$f8,$08,$00,$08,$08,$08 ; 0fc0
    db $e8,$f8,$e8,$00,$e8,$08,$f8,$f8,$f8,$08,$08,$f8,$08,$00,$08,$08 ; 0fd0

    assert $ == $0fe0
MapDirectory:
    dw Packed01,Packed02,Packed03,Packed04,Packed05,Packed06,Packed07,Packed08
    dw Packed09,Packed10,Packed11,Packed12,Packed13,Packed14,Packed15,Packed16
    dw Packed17,Packed18,Packed19,Packed20,Packed21,Packed22,Packed23,Packed24
    dw Packed25,Packed26,Packed27,Packed28,Packed29,Packed30,Packed31,Packed32
    dw Packed33
; Every round expands into the active grid before native silver conversion.
; 00-1E and FF are literal cells. 83-FE copy 3-126 cells from the given
; backward distance. Forward LDIR supports repeated rows and single cells.
ExpandGrid:
    ld de,($ed88)
    push hl
    call PickLayouts
    ld a,($ed72)
    add a,a
    call $2050
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    pop bc
    push de
.next:
    ld a,(hl)
    inc hl
    cp $7f
    jr z,.done
    jr c,.store
    inc a
    jr z,.metal
    dec a
    and $7f
    ld c,a
    ld b,0
    ld a,e
    sub (hl)
    inc hl
    push hl
    ld l,a
    ld a,d
    sbc a,0
    ld h,a
    ldir
    pop hl
    jr .next
.metal:
    dec a
.store:
    ld (de),a
    inc de
    jr .next
.done:
    pop hl
    ld d,h
    ld e,l
    ret
ResetClocks:
    xor a
    call RestoreBank
    ld hl,Lap1
    ld de,Lap1+1
    ld bc,TimeRows-Lap1-1
    ld (hl),a
    ldir
    ld a,(Choice)
    and 1
    jr z,.clear
    ld (Race),a
    call CleanHUD
.clear:
    jp $2715
; Clear the active lap only on a round change. Save the total,
; including its fractional carry, immediately after the lap bytes.
NewLap:
    call PlayerLap
    ld b,5
.zero:
    ld (hl),0
    inc hl
    djnz .zero
    ex de,hl
    call PlayerClock
    ld bc,5
    ldir
    ret
    assert $ <= $109a
    if $ < $109a
        defs $109a-$,0
    endif
; Round 5 in the native tile order. ExpandGrid decodes the copy spans.
Packed05:
    db $00,$9c,$01,$1e,$86,$06,$8d,$0d,$88,$1b,$85,$1f,$93,$0d,$03,$86
    db $01,$8d,$0d,$87,$19,$12,$03,$85,$04,$90,$0d,$03,$8a,$01,$9d,$0d
    db $89,$5b,$85,$0d,$86,$62,$8f,$0d,$88,$6a,$00,$85,$81,$8e,$0d,$7f
    assert $ == $10ca

    push hl
    ld a,(ix+$03)
    and $0f
    cp $06
    jr c,$10e6
    cp $0b
    jr nc,$10e6
    ld a,(ix+$02)
    add a,$02
    cp $0f
    jr c,$10e3
    ld a,$0e
    ld (ix+$02),a
    ld a,(ix+$0b)
    and a
    jr z,$1142
    dec (ix+$0b)
    jr nz,$10f6
    ld a,$03
    call $67ae
    push hl
    call HeldOffset
    ld b,a
    ld a,($c43a)
    sub b
    inc hl
    ld (hl),a
    dec hl
    pop hl
    ld a,($ed6f)
    bit 1,a
    jr z,$1125
    ld a,($bfff)
    cp $76
    jr nz,$1125
    ld a,($c4c1)
    bit 7,a
    jr z,$1125
    ld a,($c4c0)
    bit 2,a
    jr nz,$113e
    set 2,a
    res 0,a
    jr $1130
    ld a,($c4c0)
    bit 0,a
    jr nz,$113e
    set 0,a
    res 2,a
    assert $ == $1130
    call ReleaseSticky
    xor a
    ld (ix+$0b),a
    ld a,$03
    call $67ae
    jr $1142
    xor a
    ld (ix+$02),a
    call $114a
    call $127e
    pop hl
    ret
    push hl
    ld a,(ix+$03)
    push de
    push hl
    push ix
    pop de
    call $124f
    pop hl
    pop de
    ld a,(ix+$01)
    call $11bf
    bit 1,(ix+$00)
    jr z,$1166
    cpl
    inc a
    inc hl
    push af
    add a,(hl)
    ld (ix+$08),a
    pop af
    call $11ad
    ld a,(ix+$01)
    rrca
    rrca
    rrca
    rrca
    call $11bf
    bit 0,(ix+$00)
    jr z,$1182
    cpl
    inc a
    dec hl
    push af
    add a,(hl)
    ld (ix+$07),a
    pop af
    call $11ad
    inc (ix+$05)
    ld a,$01
    cp (ix+$02)
    jr nz,$119c
    bit 0,(ix+$05)
    jr z,$11ab
    ld a,(ix+$06)
    ld b,a
    inc a
    and $0f
    ld c,a
    ld a,b
    and $f0
    or c
    ld (ix+$06),a
    pop hl
    ret
    push de
    push hl
    ld de,$0004
    ld b,(ix+$04)
    ld c,a
    ld a,c
    add a,(hl)
    ld (hl),a
    add hl,de
    djnz $11b6
    pop hl
    pop de
    ret
    and $0f
    jr z,$1221
    cp $01
    jr nz,$11cc
    ld de,$1227
    jr $11e1
    cp $05
    jr nz,$11d5
    ld de,$1231
    jr $11e1
    cp $07
    jr nz,$11de
    ld de,$123b
    jr $11e1
    ld de,$1245
    ld a,(ix+$02)
    srl a
    jr nc,$11ef
    bit 0,(ix+$05)
    jr z,$11ef
    inc a
    and a
    jr z,$1221
    push de
    ld c,a
    dec a
    and $03
    srl a
    jr z,$11fc
    inc de
    ld a,(de)
    jr c,$1203
    rrca
    rrca
    rrca
    rrca
    and $0f
    ld b,a
    pop de
    ld a,c
    inc a
    call $204a
    ld a,(de)
    add a,c
    ld c,a
    ld a,(ix+$06)
    and $03
    ld de,$1223
    call $204a
    ld a,(de)
    and b
    ld a,c
    jr nz,$1220
    dec a
    ret
    db $af,$c9,$01,$02,$04,$08,$15,$7f,$00,$ff,$fe,$fd,$fd,$fc,$fb ; 1221
    db $fa,$5f,$5f,$00,$ff,$ff,$fe,$fe,$fd,$fd,$fc,$75,$1f,$00,$00,$00 ; 1230
    db $ff,$ff,$ff,$ff,$fe,$ff,$ff,$00,$00,$00,$00,$00,$00,$00,$00
    push af
    srl a
    srl a
    srl a
    ld hl,$127a
    call $2050
    ldi
    pop af
    and $0f
    ld hl,$126a
    call $2050
    ldi
    ret
    db $f0,$f1,$f5,$f7,$ff,$7f ; 126a
    db $5f,$1f,$0f,$1f,$5f,$7f,$ff,$f7,$f5,$f1,$01,$00,$02,$03
    push hl
    call $1318
    pop hl
    call $1287
    ret
    ld iy,$c4fe
    ld a,(iy+$00)
    bit 0,a
    jr z,$12a2
    bit 4,a
    jr nz,$12a2
    ld d,(iy+$01)
    ld e,(iy+$02)
    call $12d1
    ld (iy+$00),a
    ld a,(iy+$03)
    bit 0,a
    jr z,$12b9
    bit 4,a
    jr nz,$12b9
    ld d,(iy+$04)
    ld e,(iy+$05)
    call $12d1
    ld (iy+$03),a
    ld a,(iy+$06)
    bit 0,a
    jr z,$12d0
    bit 4,a
    jr nz,$12d0
    ld d,(iy+$07)
    ld e,(iy+$08)
    call $12d1
    ld (iy+$06),a
    ret
    db $e5,$f5,$23,$7e,$d6,$12,$ba,$30,$3b,$c6,$0e,$ba,$38,$36,$2b ; 12d1
    db $7e,$d6,$08,$bb,$30,$2f,$c6,$0c,$bb,$38,$2a,$d6,$03,$bb,$38,$14 ; 12e0
    db $d6,$06,$bb,$30,$0f,$cd,$ba,$14,$cb,$67,$20,$04,$cb,$df,$18,$07 ; 12f0
    db $cb,$9f,$18,$03,$cd,$ba,$14,$dd,$77,$03,$dd,$cb,$06,$be,$f1,$cb ; 1300
    db $e7,$cb,$ef,$e1,$c9,$f1,$e1,$c9
    ld a,(hl)
    inc hl
    bit 7,(ix+$06)
    jp nz,$141b
    cp $e4
    jp c,$141b
    cp $ec
    jp nc,$141b
    ld a,($c43a)
    add a,$0c
    sub (hl)
    jp c,$141b
    ld b,a
    ld a,($c43b)
    sub $04
    sub (hl)
    jp nc,$141b
    cpl
    inc a
    cp b
    jr c,$134b
    ld de,$1415
    ld c,$01
    ld a,b
    jr $1350
    ld de,$140f
    ld c,$00
    push hl
    ld b,$03
    ld hl,$140c
    cp (hl)
    jr c,$135e
    inc hl
    djnz $1356
    jr $135c
    ld a,($c473)
    and a
    jr z,$1369
    ld a,$03
    call $67ae
    ld a,r
    or $80
    ld ($c473),a
    ld a,b
    dec a
    sla a
    ex de,hl
    call $2056
    set 7,(ix+$06)
    ld hl,$0000
    ld ($c478),hl
    ld hl,($c476)
    inc hl
    ld ($c476),hl
    jr $139a
    ld a,h
    and a
    jr nz,$139a
    ld a,l
    srl a
    srl a
    srl a
    cp $04
    jr c,$139c
    ld a,$04
    call $204a
    ld a,(de)
    ld (ix+$03),a
    ld hl,$c461
    ld a,($c47c)
    sub (hl)
    bit 7,a
    ld b,a
    jr z,$13b0
    cpl
    cp $10
    pop hl
    jr c,PaddleReturn
    bit 7,b
    jr nz,$13be
    inc (hl)
    inc (hl)
    inc (hl)
    jr PaddleReturn
    dec (hl)
    dec (hl)
    dec (hl)

; The ball has rebounded. Test for catch after computing the native angle.
PaddleReturn:
    assert $ == $13c1
    call ReturnPolicy
    assert $ == $13c4
    cp $03
    ret nz
    ld a,(ix+$0b)
    and a
    ret nz
    ld a,$78
    ld (ix+$0b),a
    ld a,($c43a)
    sub (hl)
    ld ($c47a),a
    ld a,$19
    call $67ae
    xor a
    cp c
    jr z,$13e6
    dec (hl)
    dec (hl)
    dec (hl)
    jr $13e9
    inc (hl)
    inc (hl)
    inc (hl)
    dec hl
    ld (hl),$e4
    inc hl
    ret
    db $1c,$19 ; 13ee
    db $1f,$1b,$1a,$1c,$19,$1f,$1b,$1b,$1e,$19,$1f,$1d,$1e,$02,$07,$01 ; 13f0
    db $03,$02,$04,$07,$01,$05,$05,$04,$07,$01,$05,$06,$03,$08,$1e,$f8 ; 1400
    db $13,$f3,$13,$ee,$13,$fd,$13,$02,$14,$07,$14
    ld d,(hl)
    dec hl
    ld e,(hl)
    ld a,$1c
    cp d
    jr c,$1430
    bit 4,(ix+$03)
    jr z,$1442
    call $14ba
    res 4,a
    jr $14a7
    ld a,$e0
    cp d
    jr nc,$1442
    bit 4,(ix+$03)
    jr nz,$1442
    call $14ba
    set 4,a
    jr $14a7
    ld a,$1c
    cp e
    jr c,$14b9

; Check the round speed floor near the ceiling.
RoofSpeed:
    assert $ == $1447
    jp NearRoof
    assert $ == $144a
    and a
    jr nz,$1484
    ld hl,$1462
    ld a,($ed72)
    call $2050
    ld a,($c462)
    cp (hl)
    jr nc,$1484
    ld a,(hl)
    ld ($c462),a
    jr $1484
    db $07,$07,$08,$00,$07,$07,$07,$00,$07,$05,$07,$07,$08,$06 ; 1462
    db $07,$05,$07,$07,$07,$00,$07,$00,$00,$00,$00,$07,$08,$07,$00,$07 ; 1470
    db $00,$00,$00,$00
    ld a,(ix+$03)
    and $18
    jr z,RoofBounce
    cp $18
    jr nz,$14b9

; Upward ball hit the roof. Reflect the angle and release the paddle latch.
RoofBounce:
    assert $ == $148f
    call ShrinkPaddle
    assert $ == $1492
    bit 4,a
    jr nz,$149c
    set 3,a
    res 4,a
    jr $14a7
    res 3,a
    jr $14a7
    ld a,$f0
    cp e
    jr nc,$14b9
    jr $14b9
    ld (ix+$03),a
    res 7,(ix+$06)
    ld a,($ef63)
    inc a
    ld ($ef63),a
    ld (ix+$0b),$00
    ret
    db $dd,$7e,$03,$4f,$2f,$3c ; 14ba
    db $e6,$07,$47,$79,$e6,$18,$b0,$cb,$5f,$20,$04,$cb,$df,$18,$02,$cb ; 14c0
    db $9f,$c9,$c9,$c9 ; 14d0
    assert $ == $14d4
; Only the roof reflection changes width. Moving the two sprite anchors
; inward also changes the limits used by 132B and 1335. Death rebuilds both.
NearRoof:
    ld a,(Mode)
    or a
    jp nz,$1484
    ld a,($c470)
    jp $144a
ShrinkPaddle:
    ld a,(Mode)
    or a
    jr z,.reflect
    ld a,(ShortBat)
    or a
    jr nz,.reflect
    inc a
    call LatchShrink
    ; Keep eight pixels between the two 16-pixel sprite origins. The
    ; overlap hides only the center, leaving both end caps and all three
    ; distance bands per side (thresholds at $140c) on a 24-pixel bat.
    ld a,($c4b2)
    sub 4
    ld ($c4b2),a
    ld a,($c4b6)
    add a,4
    ld ($c4b6),a
.reflect:
    jp $14ba
    assert $ <= $1504
    if $ < $1504
        defs $1504-$,0
    endif
    dw SUM1
    assert $ == $1506
; One exact video frame is 384*264/6000000 seconds or 1056/625
; centiseconds. Keep the fractional remainder through deaths and rounds.
TickClock:
    ; HL selects either lap or total, returned unchanged.
    push hl
    inc hl
    inc hl
    inc hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    ex de,hl
    ld bc,431
    add hl,bc
    ld bc,625
    or a
    sbc hl,bc
    ld a,2
    jr nc,.save
    add hl,bc
    dec a
.save:
    ex de,hl
    ld (hl),d
    dec hl
    ld (hl),e
    dec hl
    add a,(hl)
    cp 100
    jr c,.store
    sub 100
    ld (hl),a
    dec hl
    inc (hl)
    ld a,(hl)
    and 63
    cp 60
    jr nz,.end
    ld a,(hl)
    add a,4
    ld (hl),a
    dec hl
    jr nc,.limit
    inc (hl)
.limit:
    call LimitTime
    jr .end
.store:
    ld (hl),a
.end:
    pop hl
    ret
LimitTime:
    ld a,(hl)
    cp 250
    ret c
    ld (hl),249
    inc hl
    ld (hl),251
    inc hl
    ld (hl),99
    dec hl
    dec hl
    ret
; Rebase to the previous round's exact finish before charging a
; full three minutes. This also discards any overshoot on the cap frame.
RestoreStart:
    call PlayerClock
    push hl
    ex de,hl
    call PlayerLap
    ld bc,5
    add hl,bc
    ldir
    pop hl
    ret
; HL points at packed minutes*64 + seconds. Three minutes = $00C0.
AddThree:
    inc hl
    ld a,(hl)
    add a,$c0
    ld (hl),a
    dec hl
    ld a,(hl)
    adc a,0
    ld (hl),a
    ret
; Use hidden sprite coordinates during the button wait. World Classic
; and Speed still place the ball on the Vaus before the first yield.
ParkBall:
    ld a,(Mode)
    or a
    jp nz,$0b2f
    ld (hl),$e4
    inc hl
    ld a,($c43a)
    ld (hl),a
    ret
    assert $ <= $157d
    if $ < $157d
        defs $157d-$,0
    endif
; Round 6 in the native tile order. ExpandGrid decodes the copy spans.
Packed06:
    db $00,$b3,$01,$15,$00,$11,$00,$0d,$00,$09,$00,$0d,$83,$08,$15,$16
    db $00,$12,$00,$0e,$00,$0a,$00,$0e,$83,$08,$16,$8d,$1a,$8d,$27,$8f
    db $34,$ff,$06,$87,$02,$88,$34,$0a,$83,$52,$12,$8d,$34,$9c,$4e,$06
    db $00,$06,$00,$ff,$87,$04,$06,$8d,$8f,$9a,$d0,$7f
    defs 5,$ff
    assert $ == $15be

; MCU dial exchange, sprite transfer and AY inputs.
SampleControls:
    ld a,($c4c4)
    and a
    jp z,$163c
    ld hl,$d00c
    bit 6,(hl)
    jr z,$15c8
    ld a,($c4be)
    add a,$16
    ld b,a
    ld a,($c4c7)
    inc a
    ld ($c4c7),a
    push hl
    ld hl,$7e98
    call $2050
    ld a,b
    add a,(hl)
    pop hl
    ld ($d018),a
    bit 6,(hl)
    jr z,$15e6
    ld a,($c47c)
    ld ($d018),a
    bit 6,(hl)
    jr z,$15f0
    bit 7,(hl)
    jr nz,$15f4
    ld de,$c47c
    ld a,(de)
    ld ($c4c6),a
    ld a,($c4be)
    call $204a
    push hl
    push de
    ld hl,$c47d
    ld de,$e800
    ld bc,$0040
    ldir
    pop de
    pop hl
    ld a,($d018)
    ld (de),a
    push hl
    ld hl,$c4c6
    sub (hl)
    ld ($c4c5),a
    pop hl
    bit 7,(hl)
    jr nz,$1621
    ld a,$0e
    ld ($d000),a
    ld a,($d001)
    ld ($c4bd),a
    push de
    call $204a
    pop hl
    ld a,($d018)
    add a,(hl)
    ld (hl),a
    jr $1652
    ld hl,$c47d
    ld de,$e800
    ld bc,$0040
    ldir
    ld a,$0e
    ld ($d000),a
    ld a,($d001)
    ld ($c4bd),a
    ld a,($ef66)
    and a
    ld a,$ff
    jr nz,$1664
    ld a,($c4bf)
    ld b,a
    ld a,($d010)
    cp b
    jr z,$166a
    ld ($c4bf),a
    ld ($c4c0),a
    ld a,($c47b)
    ld ($d008),a
    ld hl,$15be
    ld de,$1695
    ld bc,$0028
    ld a,(de)
    cpi
    jr nz,$1685
    inc de
    ld a,b
    or c
    jr nz,$1679
    jr $1694
    ld a,r
    ld ($ed71),a
    ld ($c4be),a
    ld ($d018),a
    ld a,$ed
    ld i,a
    ret
    db $3a,$c4,$c4,$a7,$ca,$3c,$16,$21,$0c,$d0,$cb ; 1695
    db $76,$28,$fc,$3a,$be,$c4,$c6,$16,$47,$3a,$c7,$c4,$3c,$32,$c7,$c4 ; 16a0
    db $e5,$21,$98,$7e,$cd,$50,$20,$78,$86,$e1,$32,$18,$d0 ; 16b0
    assert $ == $16bd
; 0900 follows loading the speed into the ball object. Ignore the stock
; wall-contact acceleration for Breakanoid. Its hold byte waits for fire.
SpeedPolicy:
    ld a,(Mode)
    or a
    jr z,.classic
    ld a,($c448)
    or a
    jp nz,AwaitServe
    jp MoveProgressive
.classic:
    ld a,($c462)
    jp $0903
ReturnPolicy:
    ld a,(Mode)
    or a
    jr z,.finish
    ; The first real contact counts as return one and enables bricks.
    call StartRally
    push hl
    push de
    push bc
    call BoardReturn
    pop bc
    pop de
    pop hl
.finish:
    ld a,($c659)
    ret

SpareDigit:
    call BrickBonus
    ld hl,$e6be
    jp SpareNumber
    assert $ <= $16f3
    if $ < $16f3
        defs $16f3-$,$ff
    endif
    assert $ == $16f3
; ScoreBank 2 exchanges just the five records with a parked table.
; The ordinary two-bank exchange still owns the score HUD bytes.
StandardBanks:
    ld hl,ScoreBank
    cp (hl)
    ret z
    push af
    ld a,(hl)
    cp 2
    jr nz,.choose
    xor a
    ld (hl),a
    call SwapTimes
    call CleanHUD
.choose:
    pop af
    cp 2
    jp nz,SelectScores
    xor a
    call SelectScores
    call SwapTimes
    ld a,2
    ld (ScoreBank),a
    jp CleanHUD
SwapTimes:
    ld de,TimeRows
    ld hl,$ef79
    ld b,35
    jp SelectScores.swap
CleanHUD:
    ld hl,$e080
    ld de,64
    ld b,28
.clear:
    ld (hl),0
    inc hl
    ld (hl),32
    inc hl
    ld (hl),0
    inc hl
    ld (hl),32
    dec hl
    dec hl
    dec hl
    add hl,de
    djnz .clear
    ld a,1
    ld ($c4d5),a
    ret
; Keep side walls, the Vaus and drain active during the opening descent.
; Skip both brick grids up to the first paddle rebound.
RallyContact:
    ld a,(InRally)
    or a
    jp z,$0997
    jp $0962
    assert $ <= $1752
    if $ < $1752
        defs $1752-$,0
    endif
; Round 7 in the native tile order. ExpandGrid decodes the copy spans.
Packed07:
    db $00,$b8,$01,$1d,$1d,$19,$8c,$0c,$19,$15,$8c,$0c,$15,$11,$86,$58
    db $86,$0c,$11,$87,$0c,$1a,$15,$16,$11,$12,$0d,$0d,$84,$73,$86,$18
    db $0d,$0d,$09,$84,$80,$83,$30,$84,$18,$09,$85,$0d,$87,$18,$09,$05
    db $84,$9a,$84,$24,$0e,$83,$0c,$85,$0d,$11,$11,$0e,$0d,$0a,$09,$06
    db $05,$01,$85,$b4,$85,$24,$87,$0c,$00,$86,$0c,$01,$87,$cd,$85,$0c
    db $89,$d9,$88,$18,$7f
    assert $ == $17a7

; Test RAM before resetting the MCU.
PowerOn:
    ld hl,$17ad
    jp TestRAM
    ld a,$00
    ld ($c47b),a
    ld ($d008),a
    di
    ld hl,$c000
    ld de,$c001
    ld bc,$07ff
    ld (hl),$00
    ldir
    ld hl,$e000
    ld de,$e001
    ld bc,$0fff
    ld (hl),$00
    ldir
    ld a,($c47b)
    set 7,a
    ld ($c47b),a
    ld ($d008),a
    ld a,($d018)
    ld sp,$c7fe
    call $67db
    ld b,$00
    ld a,($d00c)
    bit 7,a
    jr z,$17f2
    djnz $17e6
    jp $0398
    call InitRanks
    call $2706
    ld a,r
    jr z,$17e6
    ld hl,$17e6
    ld a,($d018)
    call $2117
    call $1855
    call $2038
    ld a,$0f
    ld ($d000),a
    ld a,($d001)
    ld ($c4c1),a
    call $95bf
    xor a
    ld hl,$e59e
    ld de,$188b
    call DrawText
    xor a
    ld hl,$e764
    ld de,$189a
    call DrawText
    xor a
    ld hl,$e52a
    ld de,$18b7
    call DrawText
    ld a,$0f
    ld ($d000),a
    ld a,($d001)
    ld ($c4c1),a
    ld a,$0f
    ld ($d000),a
    ld a,($d001)
    ld ($c4c1),a
    ld a,$01
    ld ($c3e0),a
    jp StreamProgram
    call $202c
    call $1873
    ld a,($d00c)
    and $30
    ret z
    call $2038
    xor a
    ld hl,$e520
    ld de,$1880
    call DrawText
    ld ($d010),a
    jr $186e
    ld b,$00
    ld ix,$0000
    ld ix,$0000
    djnz $1875
    ret
    db $0a,$49,$2e,$4f,$20,$45,$52,$52,$4f,$52,$2e,$0e,$48,$41,$52,$44 ; 1880
    db $57,$41,$52,$45,$20,$43,$48,$45,$43,$4b,$1c,$57,$41,$49,$54,$20 ; 1890
    db $55,$4e,$54,$49,$4c,$20,$54,$49,$4d,$45,$52,$20,$52,$45,$41,$43 ; 18a0
    db $48,$45,$53,$20,$27,$30,$27,$07,$54,$49,$4d,$45,$52,$20,$3a ; 18b0
    assert $ == $18bf
; The fixed-PROM World board has no palette RAM. The orphan palette
; writer and three RGB lookup planes here have no task or call site.
; Keep the preceding startup diagnostics and the original page sums.
TourDirectory:
    dw Tour01,Tour02,Tour03,Tour04,Tour05,Tour06,Tour07,Tour08
    dw Tour09,Tour10,Tour11,Tour12,Tour13,Tour14,Tour15,Tour16
    dw Tour17,Tour18,Tour19,Tour20,Tour21,Tour22,Tour23,Tour24
    dw Tour25,Tour26,Tour27,Tour28,Tour29,Tour30,Tour31,Tour32
Tour01:
    db $00,$b3,$01,$03,$8d,$01,$02,$06,$0a,$03,$0e,$12,$16,$03,$1a,$1e
    db $02,$83,$0d,$05,$83,$0d,$11,$16,$03,$19,$84,$0d,$01,$05,$09,$83
    db $1a,$15,$83,$0d,$01,$8b,$27,$88,$1a,$0d,$11,$83,$1a,$1d,$8e,$1a
    db $8d,$4e,$8e,$67,$00,$c0,$01,$7f
Tour02:
    db $00,$b4,$01,$03,$15,$83,$02,$11,$11,$11,$12,$11,$11,$00,$00,$16
    db $03,$83,$02,$01,$01,$02,$01,$01,$01,$8f,$1a,$15,$84,$28,$83,$17
    db $8d,$1a,$11,$84,$34,$85,$15,$88,$1a,$85,$15,$88,$1a,$84,$47,$02
    db $8b,$1a,$12,$86,$03,$86,$34,$85,$1c,$02,$85,$34,$12,$12,$84,$7e
    db $84,$84,$a8,$c2,$7f
Tour03:
    db $00,$c0,$01,$ff,$8c,$01,$87,$13,$87,$55,$06,$05,$83,$01,$ff,$84
    db $05,$06,$00,$8d,$1a,$0d,$0d,$0e,$00,$86,$30,$0d,$0e,$0d,$8e,$34
    db $11,$11,$12,$11,$11,$ff,$11,$84,$07,$88,$61,$89,$68,$87,$5b,$91
    db $68,$16,$15,$83,$01,$ff,$84,$05,$16,$8e,$68,$01,$01,$00,$88,$99
    db $01,$02,$7f
Tour04:
    db $00,$a4,$01,$12,$8a,$0a,$12,$87,$0c,$1d,$84,$01,$89,$0c,$8a,$0e
    db $1d,$88,$01,$8b,$0c,$09,$09,$83,$66,$89,$0c,$84,$0e,$87,$18,$87
    db $0d,$ff,$1e,$ff,$9e,$0d,$8c,$41,$8f,$0d,$00,$8c,$75,$88,$a4,$89
    db $a8,$11,$83,$01,$83,$06,$85,$07,$7f
Tour05:
    db $00,$c0,$01,$03,$1d,$1d,$83,$05,$ff,$03,$00,$00,$1d,$1d,$03,$1d
    db $85,$0e,$84,$0c,$1e,$03,$1d,$85,$04,$00,$86,$0c,$1e,$85,$1e,$1d
    db $87,$06,$86,$2c,$83,$30,$1e,$8a,$2e,$8c,$48,$93,$54,$87,$60,$8d
    db $40,$94,$54,$8b,$2e,$8f,$54,$7f
Tour06:
    db $00,$b4,$01,$03,$84,$01,$86,$06,$83,$0d,$84,$11,$87,$06,$83,$16
    db $16,$00,$03,$86,$06,$84,$14,$1d,$00,$86,$06,$8e,$27,$8d,$41,$ab
    db $5b,$15,$85,$5b,$15,$86,$5b,$1e,$00,$85,$06,$aa,$5b,$7f
Tour07:
    db $00,$9a,$01,$ff,$84,$01,$86,$06,$ba,$0d,$00,$88,$07,$84,$4c,$02
    db $06,$0a,$00,$87,$4e,$00,$1a,$1e,$84,$0e,$85,$5b,$00,$12,$16,$86
    db $0e,$85,$0d,$0e,$86,$0e,$86,$0d,$0a,$86,$0e,$85,$1a,$87,$0e,$86
    db $34,$86,$0e,$00,$93,$68,$86,$01,$92,$0d,$7f
Tour08:
    db $00,$b6,$01,$03,$03,$85,$05,$86,$0c,$16,$16,$03,$85,$05,$85,$19
    db $15,$15,$03,$85,$05,$8c,$27,$93,$40,$8c,$20,$11,$12,$86,$07,$11
    db $03,$85,$06,$85,$5b,$12,$11,$88,$62,$03,$8b,$42,$03,$0d,$03,$88
    db $80,$84,$0d,$86,$1b,$03,$1d,$1d,$85,$27,$85,$09,$83,$0d,$87,$96
    db $1e,$1d,$03,$83,$a7,$8a,$b0,$7f
Tour09:
    db $00,$ff,$00,$8a,$01,$9d,$0d,$06,$0a,$0e,$12,$00,$16,$1a,$1e,$02
    db $84,$27,$83,$0c,$16,$00,$83,$0c,$06,$84,$34,$83,$0c,$1a,$00,$83
    db $0c,$0a,$84,$41,$12,$83,$23,$00,$02,$83,$2d,$90,$4e,$03,$8a,$01
    db $00,$00,$98,$1a,$90,$8f,$1e,$1a,$16,$12,$00,$0e,$0a,$06,$85,$75
    db $83,$0c,$0e,$00,$83,$0c,$1e,$84,$a9,$83,$0c,$0a,$00,$83,$0c,$1a
    db $85,$75,$83,$23,$00,$02,$83,$2d,$90,$c3,$8b,$01,$7f
Tour10:
    db $00,$b8,$01,$05,$05,$05,$8b,$0c,$06,$05,$05,$8a,$18,$15,$15,$87
    db $1c,$03,$84,$0c,$83,$0e,$03,$84,$30,$03,$05,$15,$16,$85,$0d,$05
    db $83,$3c,$84,$1a,$05,$84,$1a,$83,$46,$86,$0d,$16,$84,$1a,$89,$34
    db $83,$22,$86,$66,$84,$01,$8b,$5c,$8e,$76,$05,$ac,$be,$7f
Tour11:
    db $00,$b3,$01,$ff,$ff,$ff,$83,$04,$87,$06,$a7,$0d,$8d,$68,$1d,$1d
    db $83,$04,$1e,$83,$07,$86,$0b,$03,$03,$83,$54,$86,$07,$19,$19,$85
    db $04,$1a,$85,$07,$8d,$1a,$0d,$0d,$00,$00,$0e,$0d,$85,$07,$0d,$0e
    db $8d,$34,$09,$0a,$83,$04,$09,$00,$0a,$09,$84,$07,$8d,$4e,$11,$11
    db $84,$04,$87,$07,$7f
Tour12:
    db $00,$99,$01,$03,$15,$15,$15,$03,$84,$08,$11,$11,$11,$03,$8d,$0d
    db $00,$03,$16,$03,$86,$23,$12,$03,$00,$8b,$0d,$85,$2e,$88,$3e,$86
    db $05,$03,$0d,$0d,$0d,$03,$87,$15,$86,$0d,$8a,$60,$0e,$03,$00,$96
    db $0d,$89,$30,$09,$09,$09,$03,$84,$45,$05,$05,$05,$03,$86,$0d,$00
    db $86,$0d,$83,$1b,$87,$82,$05,$84,$82,$0a,$87,$8f,$06,$8e,$82,$8e
    db $8f,$7f
Tour13:
    db $00,$b3,$01,$03,$84,$01,$89,$08,$03,$1e,$1e,$1e,$03,$8a,$14,$19
    db $19,$19,$85,$20,$86,$2a,$16,$16,$16,$83,$2e,$88,$38,$11,$11,$11
    db $03,$8a,$44,$0e,$0e,$0e,$03,$8a,$50,$09,$09,$09,$8b,$54,$06,$06
    db $06,$03,$8f,$68,$c0,$01,$7f
Tour14:
    db $00,$d0,$01,$ff,$83,$01,$85,$05,$88,$10,$89,$05,$00,$12,$84,$0d
    db $16,$00,$8e,$1a,$8d,$34,$a4,$59,$89,$51,$8b,$49,$0e,$84,$68,$1a
    db $8b,$70,$93,$8d,$7f
Tour15:
    db $00,$db,$01,$03,$8a,$01,$83,$0d,$8a,$02,$94,$1a,$1e,$93,$1a,$88
    db $18,$1e,$9d,$34,$a8,$68,$7f
Tour16:
    db $00,$db,$01,$ff,$8a,$02,$90,$67,$12,$00,$11,$86,$04,$ab,$34,$15
    db $00,$16,$86,$04,$9b,$68,$9b,$cf,$7f
Tour17:
    db $00,$b4,$01,$ff,$8a,$0a,$92,$0d,$1e,$84,$01,$89,$0d,$03,$03,$03
    db $9b,$0d,$90,$34,$9f,$5b,$ff,$86,$01,$8d,$75,$00,$9d,$0d,$8a,$01
    db $00,$7f
Tour18:
    db $00,$aa,$01,$01,$01,$06,$05,$09,$87,$30,$03,$01,$05,$05,$09,$09
    db $03,$87,$3e,$84,$0c,$0d,$88,$1a,$05,$09,$0a,$0d,$0d,$88,$1a,$83
    db $18,$0d,$11,$88,$34,$84,$0c,$11,$88,$34,$0d,$0d,$12,$11,$15,$88
    db $4e,$83,$18,$15,$15,$88,$4e,$84,$0c,$19,$88,$68,$11,$15,$16,$19
    db $19,$88,$68,$83,$18,$19,$1d,$88,$82,$84,$0c,$1d,$88,$82,$19,$19
    db $1e,$1d,$01,$88,$9c,$83,$18,$01,$01,$88,$9c,$84,$0c,$05,$84,$e6
    db $7f
Tour19:
    db $00,$99,$01,$1e,$1d,$1d,$1d,$88,$04,$1d,$8d,$27,$ff,$84,$01,$88
    db $08,$8d,$41,$1a,$19,$19,$1a,$83,$02,$86,$03,$90,$5b,$ff,$86,$01
    db $90,$72,$09,$0a,$84,$02,$0a,$09,$09,$84,$03,$a7,$68,$11,$83,$01
    db $12,$83,$03,$12,$84,$09,$a7,$68,$7f
Tour20:
    db $00,$b8,$01,$03,$03,$03,$8a,$0c,$1d,$19,$19,$03,$8b,$0c,$15,$15
    db $03,$87,$25,$84,$0c,$11,$03,$8b,$0c,$11,$0d,$03,$86,$19,$15,$16
    db $12,$12,$0d,$87,$0d,$15,$15,$12,$12,$0e,$0d,$09,$87,$0d,$11,$12
    db $0e,$0e,$09,$87,$0d,$11,$11,$0e,$0e,$0a,$09,$05,$87,$0d,$0d,$0d
    db $09,$09,$05,$05,$87,$4f,$85,$0c,$88,$68,$84,$18,$01,$89,$83,$84
    db $0c,$91,$a9,$7f
Tour21:
    db $00,$b6,$01,$ff,$00,$ff,$02,$83,$04,$85,$0b,$8a,$15,$83,$18,$84
    db $15,$06,$84,$1f,$ff,$90,$32,$84,$36,$0a,$83,$32,$88,$36,$8e,$3c
    db $0e,$8c,$46,$8c,$25,$ff,$11,$84,$66,$8e,$4e,$87,$68,$16,$85,$68
    db $8d,$82,$87,$9c,$03,$ff,$91,$32,$00,$7f
Tour22:
    db $00,$ac,$01,$03,$98,$0d,$03,$1d,$03,$8b,$26,$1e,$03,$89,$31,$03
    db $1d,$1d,$1d,$03,$03,$85,$0a,$03,$1e,$86,$01,$83,$0a,$83,$30,$87
    db $01,$85,$38,$89,$1a,$86,$65,$86,$18,$88,$73,$86,$18,$88,$1a,$84
    db $03,$88,$18,$03,$85,$05,$86,$32,$88,$07,$85,$69,$87,$7b,$03,$8e
    db $a3,$7f
Tour23:
    db $00,$b9,$01,$ff,$8a,$3b,$03,$03,$83,$03,$88,$0b,$83,$1a,$84,$12
    db $86,$0b,$05,$06,$00,$06,$05,$85,$21,$85,$08,$ff,$84,$12,$83,$16
    db $83,$13,$1d,$1e,$00,$1e,$1d,$85,$0b,$85,$08,$ff,$84,$12,$83,$16
    db $83,$13,$0d,$0e,$00,$0e,$0d,$85,$0b,$85,$08,$ff,$84,$12,$83,$16
    db $83,$13,$11,$12,$00,$12,$11,$85,$0b,$85,$08,$ff,$84,$12,$83,$16
    db $11,$87,$82,$85,$0b,$86,$8a,$88,$82,$8b,$a3,$7f
Tour24:
    db $00,$b3,$01,$03,$8d,$01,$02,$02,$06,$06,$0a,$0a,$0e,$0e,$12,$12
    db $16,$03,$03,$1d,$01,$01,$05,$05,$09,$09,$0d,$0d,$11,$11,$83,$0d
    db $89,$0e,$83,$0d,$19,$8a,$0e,$83,$0d,$83,$0e,$83,$7a,$83,$2a,$83
    db $0d,$15,$19,$19,$84,$0d,$84,$38,$83,$0d,$83,$0e,$83,$94,$83,$46
    db $83,$0d,$11,$15,$15,$84,$0d,$84,$54,$83,$0d,$84,$0e,$85,$46,$83
    db $0d,$0e,$84,$0e,$1a,$84,$54,$02,$03,$03,$0d,$0d,$89,$1c,$03,$03
    db $0a,$84,$7c,$16,$84,$54,$1e,$8e,$a8,$7f
Tour25:
    db $00,$b3,$01,$ff,$02,$ff,$06,$ff,$0a,$ff,$0e,$ff,$12,$ff,$16,$ff
    db $ff,$03,$8b,$02,$8e,$27,$01,$ff,$05,$ff,$09,$ff,$0d,$ff,$11,$ff
    db $15,$ff,$8d,$34,$a7,$1a,$00,$cd,$01,$7f

PickLayouts:
    ld hl,MapDirectory
    ld a,(ScoreBank)
    cp 3
    ret c
    ld a,($ed72)
    cp 32                 ; shared DOH stage
    ret nc
    ld hl,TourDirectory
    ret
IsProgressive:
    ld a,(Choice)
    cp 4
    ld a,1
    ret z
    xor a
    ret
PanelIds:
    db 0,2,3,4,1
    assert $ == $1f3d
ClassicRank:
    ld hl,ClassicTitle
    ld de,$e4ca
    jp RankPrint
ProgressFighters:
    db 11,"FIGHTERS OF"
; The native printer leaves HL at the following line.
ProgressTitle:
    db 16,"SUPER BREAKANOID"
    db 11,"PROGRESSIVE"
    assert $ == $1f6f
MenuScores:
    ld a,(Choice)
    push af
    call PanelBank
    pop af
    ret
    assert $ <= $1f78
    if $ < $1f78
        defs $1f78-$,0
    endif
    assert $ == $1f78

    assert $ == $1f78
; The only caller is the Breakanoid brick erase path. D,E hold the
; full row and column even for the seven rows below the native grid.
OfferDrop:
    push bc
    push de
    push hl
    call ChooseDrop
    pop hl
    pop de
    pop bc
    ld a,(Texture)
    jp ErasePattern
ChooseDrop:
    ; Only count actual breaks with no capsule already falling.
    ld a,(Pill)
    or a
    ret nz
    ld hl,PillLeft
    or (hl)              ; A is zero from the in-flight check
    jr z,.ready
    dec (hl)
    ret nz
.ready:
    ; All rows count. Yellow (row index 12 onward) keeps the count
    ; at zero until the next blue, orange-red or green break.
    ld a,d
    cp 12
    ret nc
    call PillPool
    cp 3
    ret nc                 ; no eligible type, keep the earned drop
    ld hl,PillLeft
    ld (hl),PillInterval
.choose:
    ld bc,$f09b           ; R, laser red, sprites 3F0-3F7
    or a
    jp z,SpawnDrop
    ld bc,$f893           ; F, slow blue, sprites 3F8-3FF
    dec a
    jp z,SpawnDrop
    ld bc,$a0a9           ; original D, palette 15h and sprites 1A0-1A7
    jp SpawnDrop
BallCount:
    ld hl,$c46b
    ld a,(hl)
    inc hl
    add a,(hl)
    inc hl
    add a,(hl)
    ret
; The permanent per-player bonus survives every drain. After AddStock,
; +30 and +60 identify the first two clears. +90 means third or later.
; Return the command for the native queue in A.
EarnLife:
    xor a
    ld ($e5fe),a           ; refresh spares and the +90 award on clear three
    call AddStock
    cp $90
    ld a,ClearChime
    ret nc
    ld hl,$ed71
    inc (hl)
    ld a,$10
    ret
    assert $ <= $1fd4
    if $ < $1fd4
        defs $1fd4-$,0
    endif
; Round 8 in the native tile order. ExpandGrid decodes the copy spans.
Packed08:
    db $00,$b6,$01,$ff,$86,$02,$85,$0b,$8a,$15,$83,$18,$83,$19,$86,$1f
    db $88,$17,$02,$86,$62,$86,$17,$06,$83,$32,$89,$36,$0a,$8c,$3c,$0e
    db $8c,$46,$12,$00,$8a,$5b,$ff,$16,$ff,$8b,$65,$1a,$85,$b0,$8d,$68
    db $8d,$82,$8b,$9c,$90,$da,$7f
; Only Breakanoid uses the permanent bonus. Its low BCD byte grows by
; thirty per clear up to 90. Return that new value in A, even at cap.
AddStock:
    ld hl,Stock
    call PlayerByte
    ld a,(hl)
    cp $90
    ret nc
    add a,$30
    ld (hl),a
    ret
    defs $201a-$,$ff
; Reset just the displayed state. The native post-music setup
; retains ownership of serve speed, random seed and pill selection.
ResetStats:
    ld (ShortBat),a
    ld (Returns),a
    ld (FreezeHits),a
    ld (ExtraHits),a
    jp InitialMeter
    defs $202c-$,$ff
    assert $ == $202c
    db $3a,$7b,$c4,$cb

    db $df,$32,$7b,$c4,$32,$08,$d0,$c9,$3a,$7b,$c4,$cb,$9f,$32,$7b,$c4 ; 2030
    db $32,$08,$d0,$c9,$81,$4f,$d0,$04,$3f,$c9
    add a,e
    ld e,a
    ret nc
    inc d
    ccf
    ret
    add a,l
    ld l,a
    ret nc
    inc h
    ccf
    ret
    db $85,$6f,$30,$01,$24,$5e,$23,$56,$c9,$7b ; 2056
    db $cd,$77,$20,$08,$e5,$7a,$cd,$79,$20,$57,$08,$84,$65,$6b,$5f,$30 ; 2060
    db $01,$14,$c1,$09,$d0,$13,$c9,$1e,$00,$63,$6b,$87,$30,$02,$09,$8b ; 2070
    db $29,$8f,$30,$02,$09,$8b,$29,$8f,$30,$02,$09,$8b,$29,$8f,$30,$02 ; 2080
    db $09,$8b,$29,$8f,$30,$02,$09,$8b,$29,$8f,$30,$02,$09,$8b,$29,$8f ; 2090
    db $30,$02,$09,$8b,$29,$8f,$d0,$09,$8b,$c9,$2e,$00,$67,$48,$06,$00 ; 20a0
    db $3e,$08,$29,$30,$01,$09,$3d,$20,$f9,$c9,$cb,$3c,$cb,$1d,$cb,$3c ; 20b0
    db $cb,$1d,$cb,$3c,$cb,$1d,$cb,$3c,$cb,$1d,$f5,$7c,$e6,$03,$67,$f1 ; 20c0
    db $c9,$cb,$3c,$cb,$1d,$cb,$3c,$cb,$1d,$cb,$3c,$cb,$1d,$f5,$7c,$e6 ; 20d0
    db $07,$67,$f1,$c9,$c5,$7a,$2f,$3c,$e6,$f8,$06,$08,$cd,$aa,$20,$7b ; 20e0
    db $e6,$f8,$cb,$3f,$cb,$3f,$cd,$50,$20,$11,$00,$e0,$19,$5e,$23,$56 ; 20f0
    db $2b,$c1,$c9
    push af
    ld a,l
    sub $41
    ld l,a
    jr nc,$210b
    dec h
    pop af
    ret
    push af
    ld a,e
    sub $41
    ld e,a
    jr nc,$2115
    dec d
    pop af
    ret
    push hl
    push de
    push bc
    ld hl,$e000
    ld de,$e002
    ld bc,$07fe
    ld (hl),$00
    inc hl
    ld (hl),$20
    dec hl
    ldir
    pop bc
    pop de
    pop hl
    ret
    ld hl,$e004
    ld b,$20
    push bc
    push hl
    pop de
    inc de
    inc de
    ld bc,$003a
    ld (hl),$00
    inc hl
    ld (hl),$20
    dec hl
    push hl
    ldir
    pop hl
    ld de,$0040
    add hl,de
    pop bc
    djnz $2134
    ret
    db $21,$f0 ; 214e
    db $08,$cd,$d1,$20,$7c,$32,$cb,$c4,$4d,$21,$86,$e0,$cd,$6c,$21,$21 ; 2150
    db $46,$e7,$cd,$6c,$21,$21,$44,$e7,$cd,$80,$21,$c9,$11,$96,$21,$06 ; 2160
    db $1d,$3a,$cb,$c4,$f6,$48,$77,$23,$1a,$81,$77,$23,$13,$10,$f2,$c9 ; 2170
    db $11,$b4,$21,$06,$1c,$3a,$cb,$c4,$f6,$48,$77,$23,$1a,$81,$13,$77 ; 2180
    db $cd,$03,$21,$10,$f0,$c9,$04,$03,$02,$01,$00,$04,$03,$02,$01,$00 ; 2190
    db $04,$03,$02,$01,$00,$04,$03,$02,$01,$00,$04,$03,$02,$01,$00,$04 ; 21a0
    db $03,$02,$01,$00,$05,$0a,$0a,$0a,$0a,$06,$07,$08,$09,$0a,$0a,$0a ; 21b0
    db $0a,$0a,$0a,$0a,$0a,$0a,$0a,$06,$07,$08,$09,$0a,$0a,$0a,$0a,$0b ; 21c0
    db $e5,$d5,$c5,$21,$00,$e8,$11,$01,$e8,$01,$3f,$00,$36,$00,$ed,$b0 ; 21d0
    db $21,$7d,$c4,$11,$7e,$c4,$01,$3f,$00,$36,$00,$ed,$b0,$c1,$d1,$e1 ; 21e0
    db $c9 ; 21f0

; Draw a length-prefixed string at HL using the palette in A.
DrawText:
    push bc
    push af
    push af
    ld a,(de)
    ld b,a
    ld c,$ff
    pop af
    rlca
    rlca
    rlca
    inc de
    ex de,hl
    ld (de),a
    inc de
    ldi
    dec de
    call $210d
    djnz $21fe
    pop af
    pop bc
    ret
    db $c5,$07,$07,$07,$4f ; 220b
    db $1a,$47,$71,$23,$cd,$03,$21,$10,$f9,$79,$c1,$c9,$c5,$1a,$47,$af ; 2210
    db $77,$23,$36,$20,$cd,$03,$21,$10,$f7,$c1,$c9,$f5,$0a,$03,$32,$c9 ; 2220
    db $c4,$dd,$21,$c9,$c4,$f1,$07,$07,$07,$f5,$e5,$f5,$0a,$03,$cd,$50 ; 2230
    db $20,$eb,$f1,$b2,$77,$23,$73,$cd,$03,$21,$eb,$e6,$0f,$e1,$dd,$35 ; 2240
    db $00,$20,$e7,$f1,$c9,$eb,$c5,$e5,$cd,$65,$22,$e1,$01,$40,$00,$09 ; 2250
    db $c1,$0d,$20,$f2,$c9,$f5,$b2,$77,$f1,$23,$73,$13,$23,$10,$f6,$c9 ; 2260
    ld a,($ed72)
    cp $20
    jr nz,$2285
    ld a,$08
    ld ($c4ca),a
    ld hl,$37d0
    call $20d1
    inc hl
    jr $229f
    ld a,$f8
    ld ($c4ca),a
    ld hl,$0c00
    call $20d1
    ld a,($ed72)
    and $03
    ld de,$22c6
    call $204a
    ld a,(de)
    call $2050
    ex de,hl
    call IconLives
    dec a
    ret z
    cp $05
    jr c,$22ab
    ld a,$05
    ld b,a
    ld hl,$e73e
    push de
    call $22bb
    dec de
    call $22bb
    pop de
    djnz $22af
    ret
    ld a,($c4ca)
    add a,d
    ld (hl),a
    inc hl
    ld (hl),e
    call $2103
    ret
    db $05,$03,$05,$01
    assert $ == $22ca
; Match 52D1's position calculation. The capsule and its shadow
; live in empty enemy slots 4 and 3, away from balls 2 and 3.
SpawnDrop:
    ld a,d
    add a,a
    add a,a
    add a,a
    add a,24
    ld d,a
    ld a,e
    rlca
    rlca
    rlca
    rlca
    add a,24
    ld e,a
    ; Feed the native constructor its two work pointers, palette,
    ; and 10-bit sprite pair. It saves the base at C663-C664.
    ld hl,Pill
    ld ($c65b),hl
    ld l,low PillShadow
    ld ($c65d),hl
    ld a,c
    and $f8
    ld ($c660),a
    ld a,c
    and 3
    ld c,b
    ld b,a
    jp $52e7
    assert $ == $22f2

; Preserve the two native movement paths in Classic and Speed Mode.
ExtraMotion:
    ld a,(Mode)
    or a
    jp nz,FixedSpeed
    jp $10ca
; The stock queue accepts IDs below E0 and ignores IDs 1E through DF.
; Keep the original table for 00..1D. Dispatch only the new ID directly
; to the same priority and slot checks with D=ID, BC=voice, A=type.
ClearChime  equ $1e
EffectGate:
    cp ClearChime
    jp c,$660c
    ret nz
    ld a,(Mode)
    or a
    ret z
    ld d,ClearChime
    ld bc,ClearVoice
    ld a,(bc)
    jp $6638
    defs $2317-$,0

; B = digit palette/bank, C = zero tile. A scene repaint or a
; palette change invalidates the stationary label in column 5.
ShowRank:
    ld a,b
    or 7
    ld hl,$e5fe
    cp (hl)
    ret z
    jp PaintRank
    assert $ <= $2324
    if $ < $2324
        defs $2324-$,$ff
    endif
; Round 9 in the native tile order. ExpandGrid decodes the copy spans.
Packed09:
    db $00,$9a,$01,$ff,$00,$ff,$8a,$08,$ff,$0e,$84,$0d,$87,$08,$ff,$0a
    db $84,$1a,$87,$08,$ff,$ff,$84,$27,$85,$08,$92,$4d,$1a,$02,$02,$02
    db $1e,$89,$0d,$06,$06,$06,$8a,$0d,$0a,$0a,$0a,$8a,$1a,$0e,$0e,$0e
    db $8a,$27,$12,$12,$12,$8a,$34,$16,$16,$16,$1e,$00,$c4,$01,$7f
TurnDial:
    db 9,"TURN DIAL"
    defs $236f-$,$ff
    assert $ == $236f

    assert $ == $236f
BonusPolicy:
    ld a,(Mode)
    or a
    ret nz
    ld a,($ed6f)
    jp $2788
ContinuePolicy:
    ld a,(Mode)
    or a
    ret nz
    ld a,($c4c1)
    ret
ClearMode:
    xor a
    ld (Mode),a
    jp EndSession
ChooseLives:
    xor a
    ld ($c4c4),a
    ld (Phase1),a
    call ResetClears
    call SelectRules
    ld (Mode),a
    or a
    ld a,(hl)
    jr z,.save
    ld a,3
.save:
    ld ($ed76),a
    ret
; Mirror 095C-0961 with a mode-specific movement entry.
MoveProgressive:
    ld hl,$c4a5
    call FixedSpeed
    jp RallyContact
    assert $ <= $23ad
    if $ < $23ad
        defs $23ad-$,0
    endif
    dw SUM2
    assert $ == $23af
    db $00 ; 23af
    db $00,$00,$00,$00,$a8 ; 23b0

; Coin, score, bonus and HUD service.
FrameUI:
    ld iy,$c4cc
    inc (iy+$00)
    call $244e
    call LifePolicy
    call $24f5
    call DisplayHUD
    call $23cc
    ret
    db $3a,$ce,$c4,$a7 ; 23cc
    db $c8,$21,$cd,$c4,$34,$cb,$46,$c8,$7e,$f5,$fe,$0d,$20,$03,$3e,$07 ; 23d0
    db $77,$f1,$cb,$3f,$5f,$cb,$27,$cb,$27,$83,$83,$5f,$16,$00,$21,$24 ; 23e0
    db $24,$19,$7e,$32,$cf,$c4,$23,$eb,$21,$f0,$08,$cd,$d1,$20,$01,$b6 ; 23f0
    db $e0,$3e,$05,$f5,$e5,$1a,$fe,$ff,$20,$06,$3e,$20,$26,$00,$18,$01 ; 2400
    db $85,$03,$02,$0b,$3a,$cf,$c4,$ce,$00,$84,$02,$03,$03,$13,$e1,$f1 ; 2410
    db $3d,$20,$e0,$c9,$50,$10,$0f,$0e,$0d,$0c,$50,$15,$14,$13,$12,$11 ; 2420
    db $50,$19,$18,$ff,$17,$16,$60,$1d,$1c,$ff,$1b,$1a,$60,$1f,$22,$21 ; 2430
    db $20,$1e,$60,$1f,$25,$24,$23,$1e,$60,$1f,$2b,$2a,$29,$1e,$3a,$d0 ; 2440
    db $c4,$a7,$c8,$cb,$67,$28,$12,$cb,$47,$28,$38,$3a,$d1,$c4,$47,$3a ; 2450
    db $32,$c4,$b8,$c8,$32,$d1,$c4,$18,$0f,$cb,$e7,$32,$d0,$c4,$21,$fe ; 2460
    db $e2,$11,$a1,$24,$af,$cd,$f1,$21,$3a,$32,$c4,$dd,$21,$3e,$e1,$fe ; 2470
    db $0a,$dd,$36,$01,$20,$38,$06,$dd,$36,$01,$31,$d6,$0a,$c6,$30,$dd ; 2480
    db $77,$c1,$c9,$11,$a1,$24,$21,$fe,$e2,$cd,$1c,$22,$af,$32,$d0,$c4 ; 2490
    db $c9,$09,$43,$52,$45,$44,$49,$54,$20,$20,$20,$11,$d3,$24,$18,$03 ; 24a0
    db $11,$e4,$24,$31,$fe,$c7,$21,$20,$e7,$af,$cd,$f1,$21,$01,$00,$00 ; 24b0
    db $16,$03,$32,$10,$d0,$32,$10,$d0,$0b,$78,$b1,$20,$f5,$15,$20,$f2 ; 24c0
    db $c3,$00,$00,$10,$53,$54,$41,$43,$4b,$20,$4f,$56,$45,$52,$46,$4c ; 24d0
    db $4f,$57,$21,$21,$10,$50,$43,$20,$52,$41,$4e,$47,$45,$20,$45,$52 ; 24e0
    db $52,$4f,$52,$21,$21 ; end of PC range error
; FrameUI still takes the original inactive path. No caller arms C4D2.
; The selector uses PlayerHint, so the old flashing Start body is free.
    assert $ == $24f5
    ld ix,$c4d2
    ld a,(ix+0)
    and a
    ret z
    ret

; Task 05B5 still owns the outgoing player's grid after the explosion.
; A pending all-clear already has both starting bands from RallyDrain.
LossBurst:
    call $0ee4
    ld a,(Race)
    or a
    jp nz,FinalCost
    ld a,(Mode)
    or a
    ret z
    ld a,($ed71)
    cp 2
    ret c                 ; no next serve for this player
    call LowOccupied      ; any surviving brick in rows 19-23 blocks the march
    ret nz
LossDepth:
    ; Scan all native cells from the final green row through row 18.
    ; A single survivor stops the entire wall, even below a gap.
    ld hl,($ed88)
    ld de,(StartDepth-1)*13
    add hl,de
    ld b,(18-StartDepth+1)*13
    xor a
.limit:
    or (hl)
    ret nz
    inc hl
    djnz .limit
    call March            ; normal phase, recoloring, scroll and sound
    ld a,12
    rst $18               ; yield while inputs, watchdog and audio run
    jr LossDepth
; Short double ping with an octave overtone and a fading tail.
; The native first slot handles mixer, timing, priority and cutoff.
ClearVoice:
    db $84,$41,1,1,$41    ; lower priority number wins over a wall drop ($70)
    dw .ping
.ping:
    db 3,$40,$a0,$50,$50,$8e,$9a,$f7,$fc
    db 4,$40,$70,$50,$38,$8f,$9c
    db 5,$8c,$99
    db 5,$89,$96
    db 5,$85,$93
    db 0
    defs $2552-$,0        ; preserve the Speed Mode entry points
; Reuse the dormant flashing Start prompt strings and color cycle.
; Catch D before the native handler clears holds, shots and C659.
CheckTriple:
    ld a,(Race)
    or a
    jr z,.other
    ld a,($c658)
    cp $86
    jr nz,.other
    call $53eb            ; remove only capsule/shadow, restore C658
    jp RefillBalls
.other:
    xor a
    ld ($c448),a
    jp $538a
ClearReward:
    call SaveBalls
    ld a,($c659)          ; equipped type, never the falling pill
    ld (NextPower),a
    ld a,$10
    call $67ae
    jp StopClock
; One parked ball follows the paddle. Fan out only on actual release,
; after the launch heading is known and the held flag has cleared.
LaunchExtras:
    ld (Timing),a
    ld hl,LaunchCount
    ld a,(hl)
    ld (hl),0
    cp 2
    ret c
    jp nz,RefillBalls
    ld hl,$0202
    ld ($c469),hl
    jp AddThird
PreviewCount:
    ld a,(LaunchCount)
    or a
    ret nz
    jp BallCount
    defs $259e-$,0
    db $ff,$3a
    db $d5,$c4,$a7,$c8,$cb,$47,$ca,$a2,$26,$cb,$67,$cc,$b0,$25,$18,$57 ; 25a0
    db $cb,$e7,$32,$d5,$c4,$21,$80,$e6,$11,$f2,$26,$3e,$01,$cd,$f1,$21 ; 25b0
    db $af,$21,$42,$e7,$11,$ea,$26,$cd,$f1,$21,$cd,$2c,$26,$21,$00,$e5 ; 25c0
    db $11,$fa,$26,$3e,$01,$cd,$f1,$21,$21,$c2,$e4,$11,$e2,$26,$af,$cd ; 25d0
    db $f1,$21,$cd,$40,$26,$3a,$6f,$ed,$cb,$47,$28,$1b,$21,$c0,$e1,$11 ; 25e0
    db $f6,$26,$3e,$01,$cd,$f1,$21,$21,$82,$e2,$11,$ea,$26,$af,$cd,$f1 ; 25f0
    db $21,$cd,$36,$26,$32,$d6,$c4,$3a,$6f,$ed,$cb,$57,$28,$1d,$cd,$8e ; 2600
    db $26,$cb,$47,$28,$08,$cd,$2c,$26,$cd,$36,$26,$18,$08,$cb,$4f,$cc ; 2610
    db $2c,$26,$c4,$36,$26,$cd,$4a,$27,$cd,$40,$26,$c9,$21,$42,$e7,$11 ; 2620
    db $d7,$c4,$cd,$4a,$26,$c9,$21,$82,$e2,$11,$db,$c4,$cd,$4a,$26,$c9 ; 2630
    db $21,$c2,$e4,$11,$df,$c4,$cd,$4a,$26,$c9,$f5,$06,$03,$1a,$4f,$07 ; 2640
    db $07,$07,$07,$e6,$0f,$cd,$6f,$26,$78,$fe,$01,$20,$03,$32,$e3,$c4 ; 2650
    db $79,$e6,$0f,$cd,$6f,$26,$13,$10,$e4,$af,$32,$e3,$c4,$f1,$c9,$23 ; 2660
    db $a7,$f5,$20,$0b,$3a,$e3,$c4,$a7,$20,$05,$36,$20,$f1,$18,$07,$f1 ; 2670
    db $c6,$30,$77,$32,$e3,$c4,$2b,$36,$00,$23,$cd,$03,$21,$c9,$f5,$3a ; 2680
    db $d6,$c4,$3c,$32,$d6,$c4,$fe,$19,$cc,$bc,$26,$fe,$32,$cc,$bc,$26 ; 2690
    db $f1,$c9,$af,$32,$d5,$c4,$32,$d6,$c4,$21,$80,$e6,$11,$05,$27,$cd ; 26a0
    db $1c,$22,$21,$42,$e7,$11,$05,$27,$cd,$1c,$22,$c9,$f5,$3a,$6f,$ed ; 26b0
    db $21,$80,$e6,$11,$f2,$26,$cb,$4f,$28,$06,$11,$f6,$26,$21,$c0,$e1 ; 26c0
    db $f1,$fe,$32,$20,$09,$3e,$01,$cd,$f1,$21,$32,$d6,$c4,$c9,$cd,$1c ; 26d0
    db $22,$c9,$07,$20,$20,$20,$20,$20,$30,$30,$07,$20,$20,$20,$20,$20 ; 26e0
    db $30,$30,$03,$31,$55,$50,$03,$32,$55,$50,$0a,$48,$49,$47,$48,$20 ; 26f0
    db $53,$43,$4f,$52,$45,$1a,$21,$12,$27,$11,$df,$c4,$01,$03,$00,$ed ; 2700
    db $b0,$c9,$00,$50,$00,$21,$d7,$c4,$11,$d8,$c4,$01,$07,$00,$36,$00 ; 2710
    db $ed,$b0,$c9 ; 2720

; Add DE in BCD tens to the active score.
AddScore:
    push af
    ld a,($ef66)
    and a
    jr nz,$2748
    push hl
    ld a,($ed6f)
    ld hl,$c4d9
    bit 1,a
    jr z,$2738
    ld hl,$c4dd
    ld a,e
    add a,(hl)
    daa
    ld (hl),a
    ld a,d
    dec hl
    adc a,(hl)
    daa
    ld (hl),a
    ld a,$00
    dec hl
    adc a,(hl)
    daa
    ld (hl),a
    pop hl
    pop af
    ret
    push af
    push de
    push hl
    ld a,($ed6f)
    ld de,$c4df
    ld hl,$c4d7
    bit 1,a
    jr z,$275d
    ld hl,$c4db
    ld a,(de)
    cp (hl)
    jr z,$2765
    jr nc,$2781
    jr $2777
    inc hl
    inc de
    ld a,(de)
    cp (hl)
    jr z,$276f
    jr nc,$2781
    jr $277b
    inc hl
    inc de
    ld a,(de)
    cp (hl)
    jr nc,$2781
    jr $277f
    ld a,(hl)
    ld (de),a
    inc hl
    inc de
    ld a,(hl)
    ld (de),a
    inc hl
    inc de
    ld a,(hl)
    ld (de),a
    pop hl
    pop de
    pop af
    ret

; Compare active BCD score against the next extra life threshold.
CheckBonus:
    assert $ == $2785
    jp BonusPolicy
    assert $ == $2788
    ld de,$ef6c
    ld bc,$ef68
    ld hl,$c4d7
    bit 1,a
    jr z,$279e
    ld hl,$c4db
    ld de,$ef6e
    ld bc,$ef69
    ld a,(de)
    cp (hl)
    jr c,$27aa
    ret nz
    inc hl
    inc de
    ld a,(de)
    cp (hl)
    jr c,$27ab
    ret nz
    inc de
    ld a,(bc)
    bit 0,a
    jr nz,$27d5
    ld a,($ed71)
    inc a
    ld ($ed71),a
    ld a,$10
    call $67ae
    push hl
    ld a,($ed6f)
    ld hl,$ef6a
    bit 1,a
    jr z,$27ca
    ld hl,$ef6b
    inc (hl)
    pop hl
    push bc
    push de
    push hl
    call $2270
    pop hl
    pop de
    pop bc
    ld a,($c4c1)
    bit 4,a
    jr nz,$27e0
    ld a,(bc)
    set 0,a
    ld (bc),a
    push hl
    ld a,($ed6f)
    ld de,$ef6c
    ld hl,$ef6a
    bit 1,a
    jr z,$27f4
    ld de,$ef6e
    ld hl,$ef6b
    db $7e,$fe,$01,$20,$04,$3e,$40,$18,$02,$3e,$60,$e1 ; 27f4
    db $eb,$23,$86,$27,$77,$2b,$3e,$00,$8e,$27,$77,$c3,$85,$27,$21,$a0 ; 2800
    db $1c,$cd,$ba,$20,$11,$0e,$00,$19,$01,$b0,$60,$1e,$03,$16,$00,$cd ; 2810
    db $64,$29,$af,$32,$e4,$c4,$21,$a0,$1c,$cd,$ba,$20,$3a,$72,$ed,$3c ; 2820
    db $06,$ff,$d6,$0a,$04,$30,$fb,$c6,$0a,$4f,$c5,$06,$00,$09,$01,$b0 ; 2830
    db $90,$3e,$03,$1e,$00,$cd,$b9,$bd,$21,$a0,$1c,$cd,$ba,$20,$c1,$48 ; 2840
    db $79,$fe,$00,$c8,$06,$00,$09,$01,$b0,$88,$3e,$04,$1e,$00,$cd,$b9 ; 2850
    db $bd,$c9,$3a,$6f,$ed,$cb,$47,$28,$13,$01,$c0,$48,$cd,$83,$28,$01 ; 2860
    db $c0,$78,$cd,$97,$28,$01,$c0,$90,$cd,$b5,$28,$c9,$01,$c0,$6c,$cd ; 2870
    db $b5,$28,$c9,$c5,$21,$a0,$1c,$cd,$ba,$20,$11,$11,$00,$19,$1e,$03 ; 2880
    db $16,$05,$c1,$cd,$64,$29,$c9,$c5,$3a,$6f,$ed,$1e,$01,$cb,$4f,$28 ; 2890
    db $02,$1e,$02,$21,$a0,$1c,$cd,$ba,$20,$16,$00,$19,$3e,$08,$1e,$00 ; 28a0
    db $c1,$cd,$b9,$bd,$c9,$c5,$21,$a0,$1c,$cd,$ba,$20,$11,$14,$00,$19 ; 28b0
    db $1e,$03,$16,$09,$c1,$cd,$64,$29,$c9,$01,$b0,$38,$cd,$83,$28,$01 ; 28c0
    db $b0,$68,$cd,$97,$28,$01,$b0,$80,$cd,$e2,$28,$01,$b0,$a8,$cd,$f6 ; 28d0
    db $28,$c9,$c5,$21,$a0,$1c,$cd,$ba,$20,$11,$0a,$00,$19,$1e,$02,$16 ; 28e0
    db $0c,$c1,$cd,$64,$29,$c9,$c5,$21,$a0,$1c,$cd,$ba,$20,$11,$0c,$00 ; 28f0
    db $19,$1e,$02,$16,$0e,$c1,$cd,$64,$29,$c9,$3a,$6f,$ed,$cb,$47,$20 ; 2900
    db $0d,$01,$b0,$5e,$cd,$e2,$28,$01,$b0,$86,$cd,$f6,$28,$c9,$01,$70 ; 2910
    db $5e,$cd,$e2,$28,$01,$70,$86,$cd,$f6,$28,$c9,$21,$54,$29,$3a,$72 ; 2920
    db $ed,$e6,$03,$87,$cd,$56,$20,$3e,$07,$cd,$50,$20,$7e,$4f,$eb,$cd ; 2930
    db $d1,$20,$eb,$21,$2c,$e5,$06,$0a,$79,$b2,$77,$23,$73,$cd,$03,$21 ; 2940
    db $13,$10,$f5,$c9,$e0,$37,$30,$38,$80,$38,$d0,$38,$e0,$00,$e8,$00 ; 2950
    db $e8,$00,$f0,$00,$d5,$7a,$1e,$00,$d5,$e5,$c5,$cd,$b9,$bd,$c1,$e1 ; 2960
    db $d1,$23,$3e,$10,$80,$47,$d1,$14,$1d,$20,$e9,$c9
    assert $ == $297c
; Rank descending on the complement of the time so the existing
; insertion, initials and player-selection code can remain shared.
; EF9F and EFA3 already contain the native round or ALL sentinel.
RankResult:
    ld a,(Race)
    or a
    jp z,$a139
    call StopClock
    call PlayerClock       ; Z selects player one, NZ player two
    ld de,$ef9c
    jr z,.entry
    ld de,$efa0
.entry:
    ld a,($ef9f)
    inc a
    jr z,.encode
    ; Finalize the failed lap only after the native ALL check. The
    ; game-over cap cannot open the hatch or trigger a boss victory.
    push de
    call FailedLap
    pop de
    ; The failed round already costs three minutes. Charge only the
    ; remaining rounds, zero for a failed round 33 (ED72 is zero-based).
    ld a,($ed72)
    ld b,a
    ld a,32
    sub b
    jr z,.encode
    ld b,a
.penalty:
    call AddThree
    djnz .penalty
.encode:
    ld b,3
.invert:
    ld a,(hl)
    cpl
    ld (de),a
    inc hl
    inc de
    djnz .invert
    jp $a139
; C4D5 is the stock HUD visibility request. Time spent in attract,
; name entry and the menu does not tick either player's race clock.
DisplayHUD:
    call RecordKind
    cp 2
    jp nz,$259f
    ld a,($c4d5)
    bit 0,a
    ret z
    ld a,(Timing)
    or a
    call nz,StepTimer
    ld a,(Race)
    or a
    jr z,.best
    call PlayerClock
    push hl
    ld hl,ClockName
    bit 1,a
    jr z,.title
    ld hl,ClockName2
.title:
    ld de,$e640
    ld c,8
    call $a40d
    pop de
    ld hl,TotalDisplay
    xor a
    call ReadTime
    call PlayerLap
    ex de,hl
    ld hl,LapDisplay
    xor a
    jp ReadTime
.best:
    ld hl,BestTitle
    ld de,$e500
    ld c,8
    call $a40d
    ld hl,$e4c2
    ld de,$ef79
    jp ReadRecord

; The wall and countdown share one sequence. Bricks affect neither
; rank nor speed. At maximum rank, keep testing the last drop boundary
; so multiball still charges its extra returns without raising rank.
NextReturn:
    ld a,(hl)
    cp MaxRank
    ld a,MaxRank
    ret nc
    ld a,(hl)
    inc a
    ret
DropDisplay:
    call StatTile          ; white arrow on the same floor as the digits
    ld a,d
    jp StatNumber
    assert $ <= $2a21
    if $ < $2a21
        defs $2a21-$,$ff
    endif
; Round 10 in the native tile order. ExpandGrid decodes the copy spans.
Packed10:
    db $00,$ff,$00,$98,$01,$ff,$ac,$0d,$16,$8b,$34,$16,$0a,$16,$86,$41
    db $85,$0c,$02,$86,$0e,$ff,$85,$0c,$87,$0e,$ff,$85,$18,$03,$84,$1c
    db $8c,$1a,$8c,$34,$8c,$4e,$8c,$68,$ae,$9c,$8b,$01,$7f
; Leave the best score and credit line in place.
ClearLanding:
    ld hl,$e084
    ld de,8
    ld c,28
.col:
    ld b,28
.row:
    ld (hl),0
    inc hl
    ld (hl),32
    inc hl
    djnz .row
    add hl,de
    dec c
    jr nz,.col
    ret
    defs $2a66-$,0
    assert $ == $2a66
    db $f3,$cd,$bf,$95,$cd,$d0,$21,$cd,$57,$2d

    db $26,$d0,$2e,$0c,$cb,$76,$28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5 ; 2a70
    db $21,$98,$7e,$cd,$50,$20,$7e,$e1,$32,$18,$d0,$01,$00,$08,$0b,$78 ; 2a80
    db $b1,$20,$fb,$3a,$0c,$d0,$cb,$47,$32,$10,$d0,$20,$d3,$31,$fe,$c7 ; 2a90
    db $3e,$80,$32,$08,$d0,$32,$7b,$c4,$cd,$17,$21,$3e,$0f,$32,$00,$d0 ; 2aa0
    db $3a,$01,$d0,$32,$c1,$c4,$cd,$bf,$95,$cd,$2c,$20,$21,$02,$e5,$11 ; 2ab0
    db $50,$2e,$af,$cd,$f1,$21,$21,$8c,$e3,$11,$5a,$2e,$af,$cd,$f1,$21 ; 2ac0
    db $21,$8c,$e6,$11,$5f,$2e,$af,$cd,$f1,$21,$21,$10,$e7,$11,$67,$2e ; 2ad0
    db $af,$cd,$f1,$21,$21,$90,$e3,$11,$71,$2e,$af,$cd,$f1,$21,$21,$88 ; 2ae0
    db $e6,$11,$7b,$2e,$af,$cd,$f1,$21,$21,$88,$e3,$11,$81,$2e,$af,$cd ; 2af0
    db $f1,$21,$21,$14,$e7,$11,$87,$2e,$af,$cd,$f1,$21,$21,$94,$e3,$11 ; 2b00
    db $99,$2e,$af,$cd,$f1,$21,$21,$a6,$e6,$11,$7c,$2f,$af,$cd,$f1,$21 ; 2b10
    db $21,$24,$e5,$11,$04,$30,$af,$cd,$f1,$21,$21,$e6,$e2,$11,$f9,$2f ; 2b20
    db $af,$cd,$f1,$21,$21,$ac,$e6,$11,$f0,$2f,$af,$cd,$f1,$21,$21,$b0 ; 2b30
    db $e6,$11,$d3,$2f,$af,$cd,$f1,$21,$21,$b4,$e6,$11,$dc,$2f,$af,$cd ; 2b40
    db $f1,$21,$21,$1c,$e7,$11,$e5,$2f,$af,$cd,$f1,$21,$cd,$db,$67,$3a ; 2b50
    db $7b,$c4,$cb,$97,$32,$08,$d0,$3a,$7c,$c4,$32,$f5,$c4,$af,$32,$f6 ; 2b60
    db $c4,$3e,$ef,$cd,$ae,$67,$cd,$92,$67,$26,$d0,$2e,$0c,$cb,$76,$28 ; 2b70
    db $fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21,$98,$7e,$cd,$50,$20,$3e ; 2b80
    db $16,$86,$e1,$32,$18,$d0,$cb,$76,$28,$fc,$3a,$7c,$c4,$32,$18,$d0 ; 2b90
    db $cb,$76,$28,$fc,$cb,$7e,$20,$fc,$11,$7c,$c4,$e5,$d5,$21,$7d,$c4 ; 2ba0
    db $11,$00,$e8,$01,$40,$00,$ed,$b0,$d1,$e1,$3a,$18,$d0,$12,$cb,$7e ; 2bb0
    db $20,$fc,$d5,$cd,$92,$67,$e1,$3a,$18,$d0,$86,$77,$cd,$dd,$2b,$32 ; 2bc0
    db $10,$d0,$01,$c0,$0b,$0b,$78,$b1,$20,$fb,$c3,$79,$2b,$3a,$0c,$d0 ; 2bd0
    db $cb,$47,$11,$77,$2f,$20,$03,$11,$72,$2f,$21,$d0,$e4,$af,$cd,$f1 ; 2be0
    db $21,$3a,$0c,$d0,$cb,$4f,$11,$77,$2f,$20,$03,$11,$72,$2f,$21,$50 ; 2bf0
    db $e1,$af,$cd,$f1,$21,$3a,$0c,$d0,$cb,$57,$11,$77,$2f,$20,$03,$11 ; 2c00
    db $72,$2f,$21,$cc,$e4,$af,$cd,$f1,$21,$3a,$0c,$d0,$cb,$5f,$11,$77 ; 2c10
    db $2f,$20,$03,$11,$72,$2f,$21,$4c,$e2,$af,$cd,$f1,$21,$3a,$0c,$d0 ; 2c20
    db $cb,$67,$11,$77,$2f,$28,$03,$11,$72,$2f,$21,$48,$e5,$af,$cd,$f1 ; 2c30
    db $21,$3a,$0c,$d0,$cb,$6f,$11,$77,$2f,$28,$03,$11,$72,$2f,$21,$48 ; 2c40
    db $e2,$af,$cd,$f1,$21,$3a,$10,$d0,$cb,$47,$11,$77,$2f,$20,$03,$11 ; 2c50
    db $72,$2f,$21,$d4,$e4,$af,$cd,$f1,$21,$3a,$10,$d0,$cb,$57,$11,$77 ; 2c60
    db $2f,$20,$03,$11,$72,$2f,$21,$54,$e1,$af,$cd,$f1,$21,$11,$8f,$2e ; 2c70
    db $3a,$0c,$d0,$cb,$4f,$20,$03,$11,$a1,$2e,$21,$18,$e7,$af,$cd,$f1 ; 2c80
    db $21,$3a,$0c,$d0,$cb,$4f,$3a,$7b,$c4,$cb,$97,$20,$02,$cb,$d7,$32 ; 2c90
    db $08,$d0,$3a,$7c,$c4,$21,$e5,$c4,$cd,$2a,$2d,$21,$d8,$e4,$11,$e5 ; 2ca0
    db $c4,$af,$cd,$f1,$21,$3a,$0c,$d0,$cb,$4f,$3a,$7b,$c4,$cb,$97,$20 ; 2cb0
    db $02,$cb,$d7,$32,$08,$d0,$3a,$f5,$c4,$47,$3a,$7c,$c4,$90,$21,$0c ; 2cc0
    db $d0,$cb,$46,$20,$11,$21,$f6,$c4,$cb,$46,$20,$0f,$cd,$ae,$67,$21 ; 2cd0
    db $f6,$c4,$cb,$c6,$18,$05,$21,$f6,$c4,$cb,$86,$21,$e5,$c4,$cd,$2a ; 2ce0
    db $2d,$21,$9c,$e4,$11,$e5,$c4,$af,$cd,$f1,$21,$3e,$0f,$32,$00,$d0 ; 2cf0
    db $3a,$01,$d0,$21,$e5,$c4,$36,$08,$23,$06,$08,$36,$4c,$cb,$47,$28 ; 2d00
    db $02,$36,$48,$23,$0f,$10,$f4,$11,$e5,$c4,$21,$26,$e5,$af,$cd,$f1 ; 2d10
    db $21,$c9,$64,$2f,$56,$2f,$48,$2f,$3a,$2f,$36,$04,$23,$36,$3a,$23 ; 2d20
    db $36,$20,$23,$f5,$cb,$3f,$cb,$3f,$cb,$3f,$cb,$3f,$fe,$0a,$30,$04 ; 2d30
    db $c6,$30,$18,$02,$c6,$37,$77,$23,$f1,$e6,$0f,$fe,$0a,$30,$04,$c6 ; 2d40
    db $30,$18,$02,$c6,$37,$77,$c9,$21,$48,$2e,$11,$00,$e0,$01,$04,$00 ; 2d50
    db $ed,$b0,$21,$00,$e0,$01,$3c,$00,$ed,$b0,$21,$4c,$2e,$11,$40,$e0 ; 2d60
    db $01,$04,$00,$ed,$b0,$21,$40,$e0,$01,$3c,$00,$ed,$b0,$21,$00,$e0 ; 2d70
    db $11,$80,$e0,$01,$80,$07,$ed,$b0,$21,$10,$e2,$3e,$18,$16,$66,$cd ; 2d80
    db $b1,$2d,$21,$10,$e3,$3e,$18,$16,$65,$cd,$b1,$2d,$21,$10,$e4,$3e ; 2d90
    db $18,$16,$64,$cd,$b1,$2d,$21,$10,$e5,$3e,$18,$16,$63,$cd,$b1,$2d ; 2da0
    db $c9,$1e,$04,$0e,$04,$e5,$d5,$f5,$06,$04,$77,$23,$72,$23,$10,$fa ; 2db0
    db $d6,$08,$0d,$20,$f3,$f1,$d1,$e1,$f5,$3e,$40,$cd,$50,$20,$f1,$1d ; 2dc0
    db $20,$e1,$c9 ; 2dd0

; Destructive startup check for video, sprite and work RAM.
TestRAM:
    exx
    ld hl,$e000
    ld bc,$0800
    xor a
    ld (hl),a
    cp (hl)
    jr nz,$2e18
    dec a
    ld (hl),a
    cp (hl)
    jr nz,$2e18
    inc hl
    dec bc
    ld a,b
    or c
    jr nz,$2dda
    ld hl,$e800
    ld bc,$0040
    xor a
    ld (hl),a
    cp (hl)
    jr nz,$2e18
    dec a
    ld (hl),a
    cp (hl)
    jr nz,$2e18
    inc hl
    dec bc
    ld a,b
    or c
    jr nz,$2df0
    ld hl,$c000
    ld bc,$0800
    xor a
    ld (hl),a
    cp (hl)
    jr nz,$2e18
    dec a
    ld (hl),a
    cp (hl)
    jr nz,$2e18
    inc hl
    dec bc
    ld a,b
    or c
    jr nz,$2e06
    exx
    jp (hl)
    db $f3,$31,$ff,$c7,$d5,$cd,$17,$21 ; 2e18
    db $cd,$d0,$21,$e1,$7c,$fe,$e8,$28,$0b,$e6,$f0,$fe,$e0,$28,$0a,$11 ; 2e20
    db $bd,$2f,$18,$08,$11,$ac,$2f,$18,$03,$11,$9b,$2f,$21,$20,$e6,$af ; 2e30
    db $cd,$f1,$21,$32,$10,$d0,$18,$fb,$00,$60,$00,$61,$00,$5e,$00,$62 ; 2e40
    db $09,$54,$45,$53,$54,$20,$4d,$4f,$44,$45,$04,$54,$49,$4c,$54,$07 ; 2e50
    db $53,$45,$52,$56,$49,$43,$45,$09,$31,$50,$20,$53,$45,$4c,$45,$43 ; 2e60
    db $54,$09,$32,$50,$20,$53,$45,$4c,$45,$43,$54,$05,$43,$4f,$49,$4e ; 2e70
    db $41,$05,$43,$4f,$49,$4e,$42,$07,$31,$50,$20,$46,$49,$52,$45,$09 ; 2e80
    db $31,$50,$20,$50,$41,$44,$44,$4c,$45,$07,$32,$50,$20,$46,$49,$52 ; 2e90
    db $45,$09,$32,$50,$20,$50,$41,$44,$44,$4c,$45,$0a,$49,$4e,$54,$45 ; 2ea0
    db $52,$52,$55,$50,$54,$20,$0a,$47,$41,$4d,$45,$20,$53,$54,$59,$4c ; 2eb0
    db $45,$06,$53,$43,$52,$45,$45,$4e,$06,$45,$58,$54,$45,$4e,$44,$06 ; 2ec0
    db $50,$4c,$41,$59,$45,$52,$04,$43,$4f,$49,$4e,$0a,$44,$49,$46,$46 ; 2ed0
    db $49,$43,$55,$4c,$54,$59,$09,$54,$45,$53,$54,$20,$4d,$4f,$44,$45 ; 2ee0
    db $07,$3a,$20,$55,$50,$20,$20,$20,$07,$3a,$20,$54,$41,$42,$4c,$45 ; 2ef0
    db $08,$3a,$20,$4e,$4f,$52,$4d,$41,$4c,$08,$3a,$20,$49,$4e,$56,$45 ; 2f00
    db $52,$54,$0f,$3a,$20,$4f,$4e,$4c,$59,$20,$32,$30,$30,$30,$30,$20 ; 2f10
    db $20,$20,$0f,$3a,$20,$32,$30,$30,$30,$30,$20,$45,$20,$36,$30,$30 ; 2f20
    db $30,$30,$03,$3a,$20,$33,$03,$3a,$20,$35,$0d,$3a,$20,$31,$43,$4f ; 2f30
    db $49,$4e,$20,$31,$50,$4c,$41,$59,$0d,$3a,$20,$31,$43,$4f,$49,$4e ; 2f40
    db $20,$32,$50,$4c,$41,$59,$0d,$3a,$20,$32,$43,$4f,$49,$4e,$20,$31 ; 2f50
    db $50,$4c,$41,$59,$0d,$3a,$20,$32,$43,$4f,$49,$4e,$20,$33,$50,$4c ; 2f60
    db $41,$59,$04,$3a,$4f,$4e,$20,$04,$3a,$4f,$46,$46,$06,$44,$49,$50 ; 2f70
    db $53,$57,$3a,$0b,$3a,$20,$44,$49,$46,$46,$49,$43,$55,$4c,$54,$0b ; 2f80
    db $3a,$20,$45,$41,$53,$59,$20,$20,$20,$20,$20,$10,$53,$43,$52,$45 ; 2f90
    db $45,$4e,$20,$52,$41,$4d,$20,$45,$52,$52,$4f,$52,$10,$4f,$42,$4a ; 2fa0
    db $45,$43,$54,$20,$52,$41,$4d,$20,$45,$52,$52,$4f,$52,$0e,$57,$4f ; 2fb0
    db $52,$4b,$20,$52,$41,$4d,$20,$45,$52,$52,$4f,$52,$06,$42,$41,$44 ; 2fc0
    db $20,$48,$57,$08,$52,$41,$4d,$20,$20,$20,$4f,$4b,$08,$52,$4f,$4d ; 2fd0
    db $20,$20,$20,$4f,$4b,$0a,$53,$4f,$55,$4e,$44,$20,$43,$4f,$44,$45 ; 2fe0
    db $08,$53,$4f,$55,$4e,$44,$20,$4f,$4b,$0a,$4c,$3a,$4f,$4e,$20,$48 ; 2ff0
    db $3a,$4f,$46,$46,$08,$38,$37,$36,$35,$34,$33,$32,$31,$00,$00,$00 ; 3000
    assert $ == $3010
; Power-on has already cleared the scores, round bytes and HUD best.
; Fill the empty initials with spaces before seeding Classic as usual.
InitRanks:
    ld hl,OtherRanks+4
    ld de,5
    ld b,5
    ld a,$20
.row:
    ld (hl),a
    inc hl
    ld (hl),a
    inc hl
    ld (hl),a
    add hl,de
    djnz .row
    jp SeedBest

; Reuse the credit-aware attract delay for each of the two screens.
FirstRanks:
    xor a
    call SelectBanks
    jp $21d0
NextRanks:
    jp CycleRanks
; Spare count, hits remaining or frozen returns.
StatNumber:
    ld d,0
.tens:
    inc d
    sub 10
    jr nc,.tens
    dec d
    add a,10
    ld e,a
    ld a,d
    cp 10
    jp DigitPair
    assert $ <= $3040
    if $ < $3040
        defs $3040-$,0
    endif
    assert $ == $3040
; HL = rotated VRAM address, DE = clock or complemented ranking key.
ReadRecord:
    ld a,(de)
    or a
    jr z,.empty
    xor a
    cpl
    jr ReadTime
.empty:
    ex de,hl
    ld hl,NoTime
    ld c,0
    jp $a40d
NoTime:
    db 9,"---:--.--"
ReadTime:
    ld b,a
    ld a,(de)
    xor b
    ld c,a
    inc de
    ld a,(de)
    xor b
    push af
    inc de
    ld a,(de)
    xor b
    ld b,a
    pop af
    ld e,a
    ld d,b
    push de
    ; Save seconds and hundredths while converting minutes.
    and 63
    push af
    ld a,e
    and $c0
    ld e,a
    ld d,c
    ld b,6
.shift:
    srl d
    rr e
    djnz .shift
    ld b,0
.hundreds:
    ld a,d
    or a
    jr nz,.sub
    ld a,e
    cp 100
    jr c,.minutes
.sub:
    ld a,e
    sub 100
    ld e,a
    ld a,d
    sbc a,0
    ld d,a
    inc b
    jr .hundreds
.minutes:
    ; The only time field in this VRAM column is the two-digit lap.
    ld a,h
    cp HIGH LapDisplay
    jr z,.short
    ld a,b
    call Digit
.short:
    ld a,e
    call TwoDigits
    ld a,":"
    call Punct
    pop af
    call TwoDigits
    ld a,"."
    call Punct
    pop de
    ld a,d
    jp TwoDigits
TwoDigits:
    ld b,0
.tens:
    cp 10
    jr c,.out
    sub 10
    inc b
    jr .tens
.out:
    push af
    ld a,b
    call Digit
    pop af
Digit:
    add a,"0"
Punct:
    ld (hl),0
    inc hl
    ld (hl),a
    jp $2103
    assert $ <= $30d0
    if $ < $30d0
        defs $30d0-$,$ff
    endif
; Round 11 in the native tile order. ExpandGrid decodes the copy spans.
Packed11:
    db $00,$b4,$01,$03,$8a,$01,$83,$0d,$89,$43,$84,$0d,$88,$1c,$85,$0d
    db $87,$1c,$86,$0d,$86,$1c,$87,$0d,$86,$0f,$8e,$1a,$8e,$34,$8e,$4e
    db $8e,$68,$8d,$82,$a8,$c2,$7f
    assert $ == $30f7
    db $cd,$d0,$21,$cd,$17,$21,$21,$98,$e6

    db $11,$a9,$5c,$af,$cd,$c3,$32,$e7,$cd,$12,$33,$3e,$01,$32,$d5,$c4 ; 3100
    db $01,$e0,$01,$26,$d0,$2e,$0c,$e7,$cb,$76,$28,$fc,$3a,$c7,$c4,$3c ; 3110
    db $32,$c7,$c4,$e5,$21,$98,$7e,$cd,$50,$20,$7e,$e1,$32,$18,$d0,$cd ; 3120
    db $90,$32,$c2,$36,$32,$0b,$78,$b1,$20,$dd,$cd,$d0,$21,$cd,$17,$21 ; 3130
    db $3a,$7b,$c4,$cb,$f7,$cb,$ef,$32,$7b,$c4,$cd,$d9,$a5,$e7,$cd,$35 ; 3140
    db $a6,$cd,$95,$32,$3e,$01,$32,$d5,$c4,$32,$d0,$c4,$3e,$07,$f7,$af ; 3150
    db $32,$00,$ec,$e7,$cd,$b0,$a7,$cd,$74,$a7,$cd,$90,$32,$c2,$36,$32 ; 3160
    db $3a,$b3,$ef,$fe,$1e,$20,$ec,$3e,$00,$32,$d5,$c4,$e7,$cd,$17,$21 ; 3170
    db $3e,$07,$cf,$21,$18,$31,$11,$45,$34,$01,$17,$00,$1a,$ed,$a1,$20 ; 3180
    db $07,$13,$78,$b1,$20,$f6,$18,$0d,$21,$00,$e0,$11,$00,$c0,$01,$ff ; 3190
    db $0f,$ed,$b0,$18,$0c,$e7,$3a,$7b,$c4,$cb,$b7,$cb,$af,$32,$7b,$c4 ; 31a0
    db $e7,$ed,$5f,$e6,$1f,$32,$72,$ed,$21,$8b,$ed,$22,$88,$ed,$af,$32 ; 31b0
    db $6f,$ed,$32,$ce,$c4,$32,$62,$ef,$3a,$c1,$c4,$e6,$20,$07,$07,$07 ; 31c0
    db $21,$28,$9a,$cd,$50,$20,$7e,$32,$71,$ed,$cd,$5b,$96,$3e,$04,$f7 ; 31d0
    db $01,$b8,$0b,$e7,$cd,$90,$32,$20,$4d,$0b,$78,$b1,$20,$f5,$3e,$04 ; 31e0
    db $cf,$3e,$03,$cf,$3e,$06,$cf,$af,$32,$ce,$c4,$32,$c4,$c4,$cd,$17 ; 31f0
    db $21 ; 3200
    assert $ == $3201
    call FirstRanks
    assert $ == $3204
    db $e7,$cd,$f8,$9e,$01,$e0,$01,$26,$d0,$2e,$0c,$cb ; 3204
    db $76,$28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21,$98,$7e,$cd,$50 ; 3210
    db $20,$7e,$e1,$32,$18,$d0,$e7,$cd,$90,$32,$c2,$36,$32,$0b,$79,$b0 ; 3220
    db $20,$dd,$e7 ; 3230
    assert $ == $3233
    jp NextRanks
    assert $ == $3236
    db $3e,$04,$cf,$3e,$03,$cf,$3e,$06,$cf,$3e ; 3236
    db $07,$cf,$af,$32,$ce,$c4,$32,$c4,$c4,$e7,$cd,$a8,$32,$cd,$17,$21 ; 3240
    db $cd,$d0,$21,$3a,$7b,$c4,$cb,$b7,$cb,$af,$32,$7b,$c4,$3e,$01,$32 ; 3250
    db $d0,$c4,$32,$d5,$c4,$cd,$c3,$32,$e7,$cd,$12,$33,$21,$0f,$32,$11 ; 3260
    db $45,$34,$01,$17,$00,$1a,$ed,$a1,$20,$07,$13,$78,$b1,$20,$f6,$18 ; 3270
    db $09,$ed,$5f,$32,$18,$d0,$3e,$ed,$ed,$47,$3e,$00,$d7,$af,$df,$e7 ; 3280
    db $3a,$32,$c4,$a7,$c9,$3a,$f7,$c4,$3d,$32,$f7,$c4,$11,$b7,$32,$21 ; 3290
    db $18,$e5,$af,$cd,$f1,$21,$18,$0b,$11,$b7,$32,$21,$18,$e5,$cd,$1c ; 32a0
    db $22,$3e,$10,$32,$f7,$c4,$c9,$0b,$49,$4e,$53,$45,$52,$54,$20,$43 ; 32b0
    db $4f,$49,$4e,$af,$32,$fa,$c4,$21,$00,$90,$01,$00,$10,$3a,$fa,$c4 ; 32c0
    db $86,$32,$fa,$c4,$23,$0b,$78,$b1,$20,$f3,$3a,$fa,$c4,$21,$73,$a5 ; 32d0
    db $be,$28,$0c,$3e,$ea,$ed,$47,$e7,$3e,$ed,$ed,$47,$ed,$46,$e7,$21 ; 32e0
    db $80,$03,$cd,$d1,$20,$eb,$21,$cc,$e0,$0e,$19,$06,$06,$e5 ; 32f0
    assert $ == $32fe
    call TitleTile
    inc hl
    ld (hl),a
    nop
    assert $ == $3304
    db $23,$13,$10,$f6,$e1,$3e,$40,$cd,$50,$20,$0d,$20 ; 3304
    db $ea,$c9,$3a,$ff,$bf,$fe,$76,$28,$48,$fe,$92,$28,$24,$fe,$33,$28 ; 3310
    db $0a,$3e,$ed,$ed,$47,$ed,$5e,$e7,$c3,$45,$23
    assert $ == $332b
    call DrawVariety
    ld hl,$e6b2           ; center 22 characters on the credit line
    assert $ == $3331
    db $af,$cd,$f1,$21,$11,$d6,$33,$21,$76,$e6,$af,$cd,$f1,$21,$18 ; 3330
    db $34,$11,$ea,$33,$21,$32,$e7,$af,$cd,$f1,$21,$11,$05,$34,$21,$b6 ; 3340
    db $e6,$af,$cd,$f1,$21,$11,$19,$34,$21,$ba,$e6,$af,$cd,$f1,$21,$18 ; 3350
    db $14,$11,$bd,$33,$21,$f2,$e6,$af,$cd,$f1,$21,$11,$d6,$33,$21,$76 ; 3360
    db $e6,$af,$cd,$f1,$21,$21,$30,$08,$cd,$d1,$20,$01,$a3,$33,$3e,$ff ; 3370
    db $32,$f8,$c4,$3a,$f8,$c4,$3c,$32,$f8,$c4,$fe,$02,$c8,$e5,$21,$9f ; 3380
    db $33,$cb,$27,$cd,$56,$20,$e1,$3a,$f9,$c4,$cd,$2b,$22,$18,$e4,$6c ; 3390
    db $e5,$6e,$e5,$0c,$00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0a,$0b ; 33a0
    db $0c,$0c,$0d,$0e,$0f,$10,$11,$12,$13,$14,$15,$16,$17
    assert $ == $33bd
; This World parent always branches to 332B (BFFF=33). Its unused
; regional strings leave two spans around the shared rights line.
; The replacement art uses blank cells on logo rows 0, 1 and 5.
; B counts the six rows backwards and DE walks tiles 070 through 105.
MaskVariety:
    ld a,b
    sub 2
    cp 3
    jp c,MenuTile
    push bc
    push hl
    ld hl,VarietyTop
    ld bc,34             ; both 16s are outside the logo tile range
    ld a,e
    cpir
    pop hl
    pop bc
    jp FinishMask
    defs $33d6-$,0
    db 19,"ALL RIGHTS RESERVED"
    assert $ == $33ea
DrawVariety:
    ld hl,$e5da
    ld de,VarietyTop
    ld a,$16             ; same palette as the Arkanoid wordmark
    call DrawText
    ex de,hl             ; HL advanced to the second strip
    ld hl,$e5dc
    call DrawText
    ld de,WorldCredit
    ret
FinishMask:
    jp nz,MenuTile
    ld (hl),$b0
    ld a,32
    ret
    defs $340b-$,0
VarietyTop:
    db 16,$76,$7b,$81,$88,$8e,$94,$99,$9a,$9f,$a0,$a5,$a6,$ab,$ac,$b2,$b7
    db 16,$b8,$bd,$c3,$c4,$ca,$cb,$d0,$d5,$d6,$dc,$e1,$e2,$ed,$f4,$fa,$fb
    assert $ == $342d
WorldCredit:
    db 22,"@ 1986 TAITO COW JAPAN",0
    assert $ == $3445
    db $cb,$76,$28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4 ; 3445
    db $e5,$21,$98,$7e,$cd,$50,$20,$7e,$e1,$32,$18,$d0 ; 3450
    assert $ == $345c
; Leave the enemy task and its delayed ROM check running. Deny spawn slots.
EnemyPolicy:
    ld a,(Mode)
    or a
    jr z,.classic
    xor a
    ret
.classic:
    ld a,($ef64)
    ret
; Active player phase persists across serves. The Atari wall adds four
; blank rows and four filled rows in alternation.
CurrentPhase:
    ld hl,Phase1
PlayerByte:
    ld a,($ed6f)
    bit 1,a
    ret z
    inc hl
    ret
; The last 5 rows are outside the stock MCU's 234-cell map.
LowerBase:
    ld a,($ed6f)
    bit 1,a
    ld hl,$c710
    ret z
    ld l,$77              ; P2 lower five rows follow TourRanks
    ret

PaintRank:
    ld d,a
    ld a,c
    rrca
    rrca
    add a,$a4             ; 02 -> 24, C2 -> 54 in bank 7
    ld e,3                 ; leave column 8 as scrolling floor
    jp RankLetters
    assert $ <= $348a
    if $ < $348a
        defs $348a-$,0
    endif
    dw SUM3
    assert $ == $348c

    assert $ == $348c
; Gold and non-final silver hits already left via 59D8. The saved
; AF at the top of the stack contains the destroyed cell index.
BrokenCell:
    ld a,(Race)
    or a
    jr z,.sound
    ld a,($c658)
    bit 7,a
    jr nz,.sound
    ld a,(hl)
    cp $e2                ; door trigger, not a brick
    jr z,.sound
    pop af
    push af
    ld ($c65a),a
    push hl
    push de
    push bc
    call EmitRacePill
    pop bc
    pop de
    pop hl
.sound:
    ld a,4
    call $67ae
    jp $5999

; Slot 9 never overlaps the three live balls. When lasers or an
; extended bat occupy slot 2, keep the shadow off the sprite list.
EmitRacePill:
    call NextPill
    ld ($c658),a
    ld a,c
    inc a
    and 3
    ld (hl),a
    ld hl,$c4a1
    ld ($c65b),hl
    call ShadowFree       ; include a power caught earlier this frame
    ld hl,$c485
    jr z,.ready
    ld hl,SpareShadow
.ready:
    ld ($c65d),hl
    jp $52a4
    assert $ <= $34d6
    if $ < $34d6
        defs $34d6-$,0
    endif
; Round 12 in the native tile order. ExpandGrid decodes the copy spans.
Packed12:
    db $00,$b3,$01,$ff,$8c,$01,$85,$11,$86,$17,$1a,$83,$1b,$02,$88,$0d
    db $84,$28,$86,$03,$8a,$0d,$0e,$00,$ff,$95,$1a,$06,$85,$2a,$16,$8d
    db $34,$96,$0d,$12,$95,$41,$0a,$8a,$85,$8b,$7f,$00,$1e,$8d,$aa,$7f
; HL is the last ID in a column. C counts down from 26 to 1.
; Preserve the meter even when its tile ID matches a floor graphic.
ScrollFloor:
    ; Save the column base with the counter for both ends of the scroll.
    ld a,(de)
    ld b,a
    push de
    push bc
    ld d,h
    ld e,l
    ld a,(hl)
    dec l
    dec l
    sub $86
    cp $3c
    ld a,c
    jr nc,.fixed
    inc l                  ; the rank glyphs in bank 7 overlap floor IDs
    bit 2,(hl)
    dec hl                 ; preserve Z
    jr z,.bottom
.fixed:
    dec e
    dec e
    dec l
    dec l
    jr .paddle
.bottom:
    ldd
    ldd
.paddle:
    dup 4
        ldd
    edup
    call ShadeFloor
    pop bc
    push bc
    ld a,(Texture)
    dec a
    and 3
    add a,b
    ld (hl),a
    dec l
    dec l
    ld d,h
    ld e,l
    dec l
    dec l
    jp ScrollWall
    defs $3546-$,$ff
    assert $ == $3546
    db $b2,$18,$c7,$00,$1b,$c6,$00,$1b,$c7,$00

    db $10,$15,$02,$b6,$00,$14,$02,$fb,$15,$02,$b6,$00,$14,$02,$c7,$00 ; 3550
    db $1a,$01,$02,$fd,$2f,$fb,$15,$ae,$ff,$bf,$04,$cb,$00,$1a,$24,$02 ; 3560
    db $3c,$10,$b7,$00,$17,$02,$16,$17,$c7,$00,$19,$01,$02,$fd,$2f,$fb ; 3570
    db $15,$02,$b6,$00,$14,$02,$4d,$27,$0a,$c7,$00,$17,$cb,$00,$10,$97 ; 3580
    db $c7,$00,$16,$01,$02,$fd,$2f,$fb,$15,$02,$b6,$00,$14,$02,$c7,$00 ; 3590
    db $1a,$01,$02,$fd,$2f,$fb,$15,$27,$0a,$c7,$00,$17,$cb,$00,$10,$97 ; 35a0
    db $c7,$00,$16,$01,$02,$fd,$2f,$17,$c7,$00,$19,$01,$02,$fd,$2f,$fb ; 35b0
    db $15,$02,$b6,$00,$14,$02,$4d,$fb,$15,$02,$b6,$00,$14,$02,$c7,$00 ; 35c0
    db $1a,$01,$02,$fd,$2f,$fb,$15,$fb,$15,$02,$b6,$00,$14,$02,$c7,$00 ; 35d0
    db $1a,$01,$02,$fd,$2f,$fb,$15,$27,$0a,$c7,$00,$17,$cb,$00,$10,$97 ; 35e0
    db $c7,$00,$16,$01,$02,$fd,$2f,$fb,$15,$02,$b6,$00,$14,$02,$c7,$00 ; 35f0
    db $1a,$01,$02,$fd,$2f,$fb,$15,$a6,$ff,$b7,$02,$a6,$fc,$b7,$06,$a6 ; 3600
    db $00,$b7,$05,$ae,$80,$3f,$10,$cb,$00,$10,$c7,$00,$10,$5c,$26,$f6 ; 3610
    db $a6,$ff,$b7 ; 3620

; Check page 1 before polling the enemy budget.
EnemyTask:
    rst $20    ; yield one frame
    xor a
    ld ($c565),a
    ld hl,$1000
    ld bc,$1000
    ld a,($c565)
    add a,(hl)
    ld ($c565),a
    inc hl
    dec bc
    ld a,b
    or c
    jr nz,$362e
    ld a,($c565)
    ld hl,$23b4
    cp (hl)
    jr z,$364a
    ld ($c564),a
    ld ($c433),a
    rst $20    ; yield one frame
    ld a,($ed72)
    cp $20
    jp z,$8809

; Enemy task reads its spawn limit after the page checksum.
EnemyBudget:
    assert $ == $3653
    call EnemyPolicy
    assert $ == $3656
    and a
    jr z,$364a
    ld a,($c549)
    bit 4,a
    jr nz,$3666
    inc a
    ld ($c549),a
    jr $364a
    call $3db4
    ld a,($ef64)
    ld ($c55c),a
    ld ($ef65),a
    xor a
    ld ($c55e),a
    ld ($c55d),a
    ld a,($ef64)
    ld b,a
    ld a,$03
    sub b
    and a
    db $47,$28,$0f,$dd,$21,$07,$c5,$dd,$cb,$0b,$c6,$11,$14,$00,$dd ; 3681
    db $19,$10,$f5,$3a,$fd,$c4,$21,$9d,$36,$cd,$a8,$3d,$e9,$a5,$36,$d0 ; 3690
    db $37,$fb,$38,$90,$3a,$e7,$cd,$3c,$3c,$dd,$21,$07,$c5,$21,$fe,$c4 ; 36a0
    db $22,$fb,$c4,$21,$85,$4b,$22,$44,$c5,$21,$00,$17,$22,$46,$c5,$af ; 36b0
    db $32,$5f,$c5,$3a,$5e,$c5,$a7,$28,$15,$dd,$cb,$0b,$46,$28,$0f,$3d ; 36c0
    db $32,$5e,$c5,$3a,$65,$ef,$3c,$32,$65,$ef,$dd,$cb,$0b,$86,$dd,$7e ; 36d0
    db $0d,$e6,$22,$c4,$44,$40,$dd,$cb,$0b,$46,$c2,$b2,$37,$dd,$cb,$0b ; 36e0
    db $5e,$20,$06,$dd,$cb,$0b,$7e,$20,$06,$cd,$ae,$3e,$c3,$b2,$37,$cd ; 36f0
    db $7a,$3c,$d2,$b2,$37,$cd,$3b,$3d,$fd,$7e,$00,$fe,$28,$30,$0e,$dd ; 3700
    db $36,$11,$00,$dd,$36,$13,$00,$cd,$53,$3d,$c3,$8f,$37,$dd,$cb,$11 ; 3710
    db $5e,$20,$55,$dd,$cb,$11,$fe,$cd,$07,$47,$cd,$d4,$4a,$da,$8f,$37 ; 3720
    db $dd,$36,$11,$00,$dd,$cb,$11,$de,$dd,$34,$02,$3e,$10,$dd,$be,$02 ; 3730
    db $20,$04,$dd,$36,$02,$0f,$fd,$7e,$01,$fe,$78,$38,$04,$dd,$cb,$11 ; 3740
    db $d6,$dd,$cb,$11,$56,$28,$05,$21,$db,$4c,$18,$03,$21,$0d,$4d,$7e ; 3750
    db $dd,$77,$03,$23,$7e,$dd,$77,$12,$dd,$36,$13,$00,$21,$0d,$4d,$22 ; 3760
    db $60,$c5,$21,$db,$4c,$22,$62,$c5,$cd,$0c,$4b,$cd,$bb,$3b,$30,$0f ; 3770
    db $21,$0d,$4d,$22,$60,$c5,$21,$db,$4c,$22,$62,$c5,$cd,$f5,$3b,$fd ; 3780
    db $e5,$e1,$cd,$4a,$11,$e5,$fd,$e1,$cd,$de,$42,$fd,$7e,$00,$fe,$f8 ; 3790
    db $30,$08,$2a,$fb,$c4,$cd,$29,$3e,$18,$05,$cd,$f6,$3c,$18,$03,$cd ; 37a0
    db $41,$3e,$11,$03,$00,$2a,$fb,$c4,$19,$22,$fb,$c4,$11,$14,$00,$dd ; 37b0
    db $19,$3a,$5f,$c5,$3c,$32,$5f,$c5,$fe,$03,$ca,$a5,$36,$c3,$c3,$36 ; 37c0
    db $e7,$cd,$3c,$3c,$dd,$21,$07,$c5,$21,$fe,$c4,$22,$fb,$c4,$21,$a7 ; 37d0
    db $4b,$22,$44,$c5,$21,$a0,$15,$22,$46,$c5,$af,$32,$5f,$c5,$3a,$5e ; 37e0
    db $c5,$a7,$28,$15,$dd,$cb,$0b,$46,$28,$0f,$3d,$32,$5e,$c5,$3a,$65 ; 37f0
    db $ef,$3c,$32,$65,$ef,$dd,$cb,$0b,$86,$dd,$7e,$0d,$e6,$22,$c4,$44 ; 3800
    db $40,$dd,$cb,$0b,$46,$c2,$dd,$38,$dd,$cb,$0b,$5e,$20,$06,$dd,$cb ; 3810
    db $0b,$7e,$20,$06,$cd,$ae,$3e,$c3,$dd,$38,$cd,$7a,$3c,$d2,$dd,$38 ; 3820
    db $cd,$3b,$3d,$fd,$7e,$00,$fe,$28,$30,$0e,$dd,$36,$11,$00,$dd,$36 ; 3830
    db $13,$00,$cd,$53,$3d,$c3,$ba,$38,$dd,$cb,$11,$5e,$20,$55,$dd,$cb ; 3840
    db $11,$fe,$cd,$07,$47,$cd,$d4,$4a,$da,$ba,$38,$dd,$36,$11,$00,$dd ; 3850
    db $cb,$11,$de,$dd,$35,$02,$3e,$00,$dd,$be,$02,$20,$04,$dd,$36,$02 ; 3860
    db $01,$fd,$7e,$01,$fe,$78,$38,$04,$dd,$cb,$11,$d6,$dd,$cb,$11,$56 ; 3870
    db $28,$05,$21,$7b,$4d,$18,$03,$21,$5b,$4d,$7e,$dd,$77,$03,$23,$7e ; 3880
    db $dd,$77,$12,$dd,$36,$13,$00,$21,$5b,$4d,$22,$60,$c5,$21,$7b,$4d ; 3890
    db $22,$62,$c5,$cd,$0c,$4b,$cd,$bb,$3b,$30,$0f,$21,$5b,$4d,$22,$60 ; 38a0
    db $c5,$21,$7b,$4d,$22,$62,$c5,$cd,$f5,$3b,$fd,$e5,$e1,$cd,$4a,$11 ; 38b0
    db $e5,$fd,$e1,$fd,$7e,$00,$fe,$f8,$30,$0b,$cd,$de,$42,$2a,$fb,$c4 ; 38c0
    db $cd,$29,$3e,$18,$05,$cd,$f6,$3c,$18,$03,$cd,$41,$3e,$11,$03,$00 ; 38d0
    db $2a,$fb,$c4,$19,$22,$fb,$c4,$11,$14,$00,$dd,$19,$3a,$5f,$c5,$3c ; 38e0
    db $32,$5f,$c5,$fe,$03,$ca,$d0,$37,$c3,$ee,$37,$e7,$cd,$3c,$3c,$dd ; 38f0
    db $21,$07,$c5,$21,$fe,$c4,$22,$fb,$c4,$21,$d9,$4b,$22,$44,$c5,$21 ; 3900
    db $a0,$12,$22,$46,$c5,$21,$77,$4b,$22,$4a,$c5,$3e,$08,$32,$4c,$c5 ; 3910
    db $af,$32,$5f,$c5,$3a,$5e,$c5,$a7,$28,$15,$dd,$cb,$0b,$46,$28,$0f ; 3920
    db $3d,$32,$5e,$c5,$3a,$65,$ef,$3c,$32,$65,$ef,$dd,$cb,$0b,$86,$dd ; 3930
    db $7e,$0d,$e6,$22,$c4,$44,$40,$dd,$cb,$0b,$46,$c2,$72,$3a,$dd,$cb ; 3940
    db $0b,$5e,$20,$06,$dd,$cb,$0b,$7e,$20,$06,$cd,$ae,$3e,$c3,$72,$3a ; 3950
    db $cd,$7a,$3c,$d2,$72,$3a,$dd,$cb,$0b,$56,$20,$34,$2a,$fb,$c4,$cb ; 3960
    db $66,$28,$61,$d5,$11,$50,$00,$cd,$23,$27,$d1,$3e,$8e,$a6,$77,$dd ; 3970
    db $cb,$0b,$d6,$21,$77,$4b,$7e,$dd,$77,$0e,$23,$dd,$77,$0f,$3e,$08 ; 3980
    db $dd,$77,$0c,$dd,$36,$10,$00,$2a,$46,$c5,$cd,$73,$3e,$c3,$72,$3a ; 3990
    db $dd,$35,$0e,$c2,$72,$3a,$dd,$34,$10,$dd,$7e,$10,$cb,$27,$21,$77 ; 39a0
    db $4b,$16,$00,$5f,$19,$7e,$fe,$ff,$28,$14,$dd,$77,$0e,$23,$7e,$dd ; 39b0
    db $77,$0f,$dd,$34,$0c,$2a,$46,$c5,$cd,$73,$3e,$c3,$72,$3a,$cd,$f6 ; 39c0
    db $3c,$c3,$72,$3a,$cd,$3b,$3d,$fd,$7e,$00,$fe,$28,$30,$0e,$dd,$36 ; 39d0
    db $11,$00,$dd,$36,$13,$00,$cd,$53,$3d,$c3,$4f,$3a,$dd,$cb,$11,$5e ; 39e0
    db $20,$46,$dd,$cb,$11,$fe,$cd,$07,$47,$cd,$d4,$4a,$38,$51,$dd,$36 ; 39f0
    db $11,$00,$dd,$cb,$11,$de,$fd,$7e,$01,$fe,$78,$38,$04,$dd,$cb,$11 ; 3a00
    db $d6,$dd,$cb,$11,$56,$28,$05,$21,$ab,$4d,$18,$03,$21,$9b,$4d,$7e ; 3a10
    db $dd,$77,$03,$23,$7e,$dd,$77,$12,$dd,$36,$13,$00,$21,$9b,$4d,$22 ; 3a20
    db $60,$c5,$21,$ab,$4d,$22,$62,$c5,$cd,$0c,$4b,$cd,$bb,$3b,$30,$0f ; 3a30
    db $21,$9b,$4d,$22,$60,$c5,$21,$ab,$4d,$22,$62,$c5,$cd,$f5,$3b,$fd ; 3a40
    db $e5,$e1,$cd,$4a,$11,$e5,$fd,$e1,$fd,$7e,$00,$fe,$f8,$30,$0b,$cd ; 3a50
    db $de,$42,$2a,$fb,$c4,$cd,$29,$3e,$18,$05,$cd,$f6,$3c,$18,$03,$cd ; 3a60
    db $41,$3e,$11,$03,$00,$2a,$fb,$c4,$19,$22,$fb,$c4,$11,$14,$00,$dd ; 3a70
    db $19,$3a,$5f,$c5,$3c,$32,$5f,$c5,$fe,$03,$ca,$fb,$38,$c3,$24,$39 ; 3a80
    db $e7,$cd,$3c,$3c,$dd,$21,$07,$c5,$21,$fe,$c4,$22,$fb,$c4,$21,$3b ; 3a90
    db $4c,$22,$44,$c5,$21,$60,$14,$22,$46,$c5,$af,$32,$5f,$c5,$3a,$5e ; 3aa0
    db $c5,$a7,$28,$15,$dd,$cb,$0b,$46,$28,$0f,$3d,$32,$5e,$c5,$3a,$65 ; 3ab0
    db $ef,$3c,$32,$65,$ef,$dd,$cb,$0b,$86,$dd,$7e,$0d,$e6,$22,$c4,$44 ; 3ac0
    db $40,$dd,$cb,$0b,$46,$c2,$9d,$3b,$dd,$cb,$0b,$5e,$20,$06,$dd,$cb ; 3ad0
    db $0b,$7e,$20,$06,$cd,$ae,$3e,$c3,$9d,$3b,$cd,$7a,$3c,$d2,$9d,$3b ; 3ae0
    db $cd,$3b,$3d,$fd,$7e,$00,$fe,$28,$30,$0e,$dd,$36,$11,$00,$dd,$36 ; 3af0
    db $13,$00,$cd,$53,$3d,$c3,$7a,$3b,$dd,$cb,$11,$5e,$20,$55,$dd,$cb ; 3b00
    db $11,$fe,$cd,$07,$47,$cd,$d4,$4a,$da,$7a,$3b,$dd,$36,$11,$00,$dd ; 3b10
    db $cb,$11,$de,$dd,$34,$02,$3e,$0f,$dd,$be,$02,$20,$04,$dd,$36,$02 ; 3b20
    db $0f,$fd,$7e,$01,$fe,$78,$38,$04,$dd,$cb,$11,$d6,$dd,$cb,$11,$56 ; 3b30
    db $28,$05,$21,$dd,$4d,$18,$03,$21,$bb,$4d,$7e,$dd,$77,$03,$23,$7e ; 3b40
    db $dd,$77,$12,$dd,$36,$13,$00,$21,$bb,$4d,$22,$60,$c5,$21,$dd,$4d ; 3b50
    db $22,$62,$c5,$cd,$0c,$4b,$cd,$bb,$3b,$30,$0f,$21,$bb,$4d,$22,$60 ; 3b60
    db $c5,$21,$dd,$4d,$22,$62,$c5,$cd,$f5,$3b,$fd,$e5,$e1,$cd,$4a,$11 ; 3b70
    db $e5,$fd,$e1,$fd,$7e,$00,$fe,$f8,$30,$0b,$cd,$de,$42,$2a,$fb,$c4 ; 3b80
    db $cd,$29,$3e,$18,$05,$cd,$f6,$3c,$18,$03,$cd,$41,$3e,$11,$03,$00 ; 3b90
    db $2a,$fb,$c4,$19,$22,$fb,$c4,$11,$14,$00,$dd,$19,$3a,$5f,$c5,$3c ; 3ba0
    db $32,$5f,$c5,$fe,$03,$ca,$90,$3a,$c3,$ae,$3a,$dd,$cb,$11,$46,$20 ; 3bb0
    db $23,$fd,$7e,$04,$fe,$b8,$d8,$dd,$cb,$11,$c6,$dd,$36,$13,$00,$21 ; 3bc0
    db $4d,$4d,$dd,$cb,$11,$56,$28,$03,$21,$3f,$4d,$7e,$dd,$77,$03,$23 ; 3bd0
    db $7e,$dd,$77,$12,$21,$4d,$4d,$22,$60,$c5,$21,$3f,$4d,$22,$62,$c5 ; 3be0
    db $cd,$f5,$3b,$a7,$c9,$dd,$7e,$12,$dd,$96,$02,$dd,$77,$12,$d0,$dd ; 3bf0
    db $34,$13,$dd,$cb,$11,$56,$28,$05,$2a,$62,$c5,$18,$03,$2a,$60,$c5 ; 3c00
    db $dd,$7e,$13,$cb,$27,$5f,$16,$00,$19,$3e,$ff,$be,$20,$14,$dd,$cb ; 3c10
    db $11,$56,$28,$05,$2a,$62,$c5,$18,$03,$2a,$60,$c5,$dd,$36,$13,$00 ; 3c20
    db $18,$00,$7e,$dd,$77,$03,$23,$7e,$dd,$77,$12,$c9,$3a,$64,$ef,$f5 ; 3c30
    db $3a,$5c,$c5,$47,$f1,$f5,$b8,$28,$18,$30,$19,$c1,$3a,$5c,$c5,$32 ; 3c40
    db $65,$ef,$90,$32,$5d,$c5,$3a,$64,$ef,$32,$5c,$c5,$af,$32,$5e,$c5 ; 3c50
    db $c9,$f1,$af,$c9,$3a,$5c,$c5,$32,$65,$ef,$f1,$90,$32,$5e,$c5,$3a ; 3c60
    db $64,$ef,$32,$5c,$c5,$af,$32,$5d,$c5,$c9,$dd,$cb,$0b,$76,$20,$46 ; 3c70
    db $2a,$fb,$c4,$cb,$46,$28,$08,$cb,$6e,$20,$09,$cb,$76,$20,$05,$af ; 3c80
    db $37,$c9,$af,$c9,$d5,$11,$10,$00,$cd,$23,$27,$3e,$14,$cd,$ae,$67 ; 3c90
    db $d1,$3e,$8e,$a6,$77,$dd,$cb,$0b,$f6,$21,$8d,$4c,$7e,$dd,$77,$0e ; 3ca0
    db $23,$7e,$dd,$77,$0f,$23,$7e,$dd,$77,$0c,$dd,$36,$10,$00,$21,$e0 ; 3cb0
    db $1b,$cd,$73,$3e,$af,$c9,$dd,$35,$0e,$20,$c7,$dd,$34,$10,$dd,$7e ; 3cc0
    db $10,$cb,$27,$cb,$27,$21,$8d,$4c,$16,$00,$5f,$19,$7e,$fe,$ff,$28 ; 3cd0
    db $15,$dd,$77,$0e,$23,$7e,$dd,$77,$0f,$23,$7e,$dd,$77,$0c,$21,$e0 ; 3ce0
    db $1b,$cd,$73,$3e,$af,$c9,$cd,$3b,$3d,$fd,$e5,$e1,$06,$08,$36,$00 ; 3cf0
    db $23,$10,$fb,$3e,$30,$dd,$a6,$0b,$dd,$77,$0b,$dd,$36,$11,$00,$dd ; 3d00
    db $7e,$0d,$e6,$22,$dd,$77,$0d,$2a,$fb,$c4,$3e,$8e,$a6,$77,$23,$36 ; 3d10
    db $00,$23,$36,$00,$3a,$5d,$c5,$a7,$28,$0f,$3d,$32,$5d,$c5,$3a,$65 ; 3d20
    db $ef,$3d,$32,$65,$ef,$dd,$cb,$0b,$c6,$af,$c9,$dd,$7e,$0b,$e6,$30 ; 3d30
    db $cb,$3f,$cb,$3f,$cb,$3f,$cb,$3f,$3d,$21,$71,$4b,$cd,$a8,$3d,$e5 ; 3d40
    db $fd,$e1,$c9,$fd,$7e,$01,$fe,$d9,$38,$13,$ed,$5f,$e6,$1f,$cb,$e7 ; 3d50
    db $dd,$77,$03,$fd,$36,$01,$d8,$fd,$36,$05,$d8,$18,$15,$fe,$17,$30 ; 3d60
    db $11,$ed,$5f,$e6,$1f,$cb,$a7,$dd,$77,$03,$fd,$36,$01,$18,$fd,$36 ; 3d70
    db $05,$18,$fd,$7e,$04,$fe,$19,$d0,$dd,$7e,$03,$a7,$20,$04,$ed,$5f ; 3d80
    db $e6,$1f,$cb,$67,$20,$04,$cb,$df,$18,$02,$cb,$9f,$dd,$77,$03,$fd ; 3d90
    db $36,$04,$18,$fd,$36,$00,$20,$c9,$d5,$07,$16,$00,$5f,$19,$5e,$23 ; 3da0
    db $56,$eb,$d1,$c9,$21,$89,$c4,$11,$8a,$c4,$01,$17,$00,$36,$00,$ed ; 3db0
    db $b0,$21,$07,$c5,$11,$08,$c5,$01,$3c,$00,$36,$00,$ed,$b0,$21,$54 ; 3dc0
    db $c5,$11,$55,$c5,$01,$07,$00,$36,$00,$ed,$b0,$3e,$00,$32,$67,$c5 ; 3dd0
    db $32,$49,$c5,$3a,$72,$ed,$e6,$03,$32,$fd,$c4,$fe,$03,$20,$02,$c6 ; 3de0
    db $02,$4f,$3e,$00,$32,$43,$c5,$79,$fd,$21,$fe,$c4,$dd,$21,$07,$c5 ; 3df0
    db $06,$03,$fd,$77,$00,$f5,$fd,$77,$01,$fd,$77,$02,$32,$49,$c5,$3a ; 3e00
    db $43,$c5,$0e,$10,$81,$dd,$77,$0b,$32,$43,$c5,$f1,$11,$14,$00,$dd ; 3e10
    db $19,$11,$03,$00,$fd,$19,$10,$da,$c9,$f5,$dd,$e5,$e5,$dd,$e1,$fd ; 3e20
    db $7e,$01,$d6,$08,$dd,$77,$01,$fd,$7e,$04,$dd,$77,$02,$dd,$e1,$f1 ; 3e30
    db $c9,$dd,$35,$0e,$c0,$dd,$34,$10,$dd,$7e,$10,$2a,$44,$c5,$cb,$27 ; 3e40
    db $cb,$27,$16,$00,$5f,$19,$3e,$ff,$be,$20,$07,$2a,$44,$c5,$dd,$36 ; 3e50
    db $10,$00,$7e,$dd,$77,$0e,$23,$7e,$dd,$77,$0f,$23,$7e,$dd,$77,$0c ; 3e60
    db $2a,$46,$c5,$fd,$e5,$d5,$e5,$cd,$3b,$3d,$e1,$cd,$ba,$20,$dd,$7e ; 3e70
    db $0c,$cb,$27,$16,$00,$5f,$19,$7d,$fd,$77,$07,$dd,$7e,$0f,$cb,$27 ; 3e80
    db $cb,$27,$cb,$27,$84,$fd,$77,$06,$23,$7d,$fd,$77,$03,$dd,$7e,$0f ; 3e90
    db $cb,$27,$cb,$27,$cb,$27,$84,$fd,$77,$02,$d1,$fd,$e1,$c9,$fd,$21 ; 3ea0
    db $54,$c5,$dd,$cb,$0d,$46,$c2,$e9,$3e,$dd,$cb,$0d,$66,$c2,$71,$3f ; 3eb0
    db $dd,$cb,$0b,$5e,$c2,$df,$3f,$3a,$3b,$c4,$fe,$78,$da,$57,$3f,$3a ; 3ec0
    db $54,$c5,$e6,$0f,$c0,$3a,$54,$c5,$cb,$c7,$32,$54,$c5,$dd,$cb,$0d ; 3ed0
    db $c6,$fd,$36,$02,$ff,$fd,$36,$01,$01,$fd,$35,$01,$c0,$fd,$34,$02 ; 3ee0
    db $fd,$7e,$02,$21,$ab,$4c,$cb,$27,$cb,$27,$16,$00,$5f,$19,$3e,$ff ; 3ef0
    db $be,$ca,$1e,$3f,$7e,$fd,$77,$01,$23,$7e,$fd,$77,$06,$23,$7e,$fd ; 3f00
    db $77,$05,$dd,$e5,$dd,$21,$82,$e2,$cd,$d3,$40,$dd,$e1,$c9,$dd,$cb ; 3f10
    db $0d,$86,$dd,$cb,$0b,$de,$dd,$36,$10,$ff,$dd,$36,$0e,$01,$cd,$41 ; 3f20
    db $3e,$cd,$3b,$3d,$fd,$36,$00,$18,$fd,$36,$04,$10,$fd,$36,$01,$b0 ; 3f30
    db $fd,$36,$05,$b0,$dd,$36,$03,$10,$dd,$36,$04,$02,$3e,$01,$dd,$77 ; 3f40
    db $02,$2a,$fb,$c4,$cb,$c6,$c9,$3a,$54,$c5,$e6,$f0,$c0,$3a,$54,$c5 ; 3f50
    db $cb,$e7,$32,$54,$c5,$dd,$cb,$0d,$e6,$fd,$36,$04,$ff,$fd,$36,$03 ; 3f60
    db $01,$fd,$35,$03,$c0,$fd,$34,$04,$fd,$7e,$04,$21,$ab,$4c,$cb,$27 ; 3f70
    db $cb,$27,$16,$00,$5f,$19,$3e,$ff,$be,$ca,$a6,$3f,$7e,$fd,$77,$03 ; 3f80
    db $23,$7e,$fd,$77,$06,$23,$7e,$fd,$77,$05,$dd,$e5,$dd,$21,$02,$e6 ; 3f90
    db $cd,$d3,$40,$dd,$e1,$c9,$dd,$cb,$0d,$a6,$dd,$cb,$0b,$de,$dd,$36 ; 3fa0
    db $10,$ff,$dd,$36,$0e,$01,$cd,$41,$3e,$cd,$3b,$3d,$fd,$36,$00,$18 ; 3fb0
    db $fd,$36,$04,$10,$fd,$36,$01,$40,$fd,$36,$05,$40,$dd,$36,$03,$10 ; 3fc0
    db $dd,$36,$04,$02,$3e,$01,$dd,$77,$02,$2a,$fb,$c4,$cb,$c6,$c9,$cd ; 3fd0
    db $41,$3e,$cd,$3b,$3d,$fd,$e5,$e1,$cd,$4a,$11,$e5,$fd,$e1,$2a,$fb ; 3fe0
    db $c4,$cd,$29,$3e,$3e,$18,$fd,$be,$04,$38,$01,$c9,$ed,$5f,$e6,$1f ; 3ff0
    db $dd,$77,$03,$dd,$cb,$0b,$9e,$dd,$cb,$0b,$fe,$fd,$7e,$01,$fe,$78 ; 4000
    db $38,$19,$3a,$54,$c5,$cb,$cf,$32,$54,$c5,$dd,$cb,$0d,$ce,$fd,$21 ; 4010
    db $54,$c5,$fd,$36,$02,$ff,$fd,$36,$01,$01,$c9,$3a,$54,$c5,$cb,$ef ; 4020
    db $32,$54,$c5,$dd,$cb,$0d,$ee,$fd,$21,$54,$c5,$fd,$36,$04,$ff,$fd ; 4030
    db $36,$03,$01,$c9,$fd,$21,$54,$c5,$dd,$cb,$0d,$6e,$c2,$84,$40,$fd ; 4040
    db $35,$01,$c0,$fd,$34,$02,$fd,$7e,$02,$21,$c1,$4c,$cb,$27,$cb,$27 ; 4050
    db $16,$00,$5f,$19,$3e,$ff,$be,$ca,$b9,$40,$7e,$fd,$77,$01,$23,$7e ; 4060
    db $fd,$77,$06,$23,$7e,$fd,$77,$05,$dd,$e5,$dd,$21,$82,$e2,$cd,$d3 ; 4070
    db $40,$dd,$e1,$c9,$fd,$35,$03,$c0,$fd,$34,$04,$fd,$7e,$04,$21,$c1 ; 4080
    db $4c,$cb,$27,$cb,$27,$16,$00,$5f,$19,$3e,$ff,$be,$ca,$c6,$40,$7e ; 4090
    db $fd,$77,$03,$23,$7e,$fd,$77,$06,$23,$7e,$fd,$77,$05,$dd,$e5,$dd ; 40a0
    db $21,$02,$e6,$cd,$d3,$40,$dd,$e1,$c9,$3a,$54,$c5,$e6,$f0,$32,$54 ; 40b0
    db $c5,$dd,$36,$0d,$00,$c9,$3a,$54,$c5,$e6,$0f,$32,$54,$c5,$dd,$36 ; 40c0
    db $0d,$00,$c9,$e5,$d5,$c5,$21,$f0,$08,$cd,$d1,$20,$fd,$7e,$05,$16 ; 40d0
    db $00,$5f,$19,$11,$40,$00,$06,$04,$7d,$dd,$77,$03,$fd,$7e,$06,$cb ; 40e0
    db $27,$cb,$27,$cb,$27,$84,$dd,$77,$02,$23,$e5,$dd,$e5,$e1,$ed,$52 ; 40f0
    db $e5,$dd,$e1,$e1,$10,$e2,$c1,$d1,$e1,$c9 ; 4100
    assert $ == $410a
; Preserve the stock 30 + 50 frames of MCU traffic before each serve.
RoundPrompt:
    ld a,(Mode)
    or a
    jp z,$280e
    xor a
    ld ($c4e4),a
    ; Two new pairs in slots 0-1 and the original white READY in 9-11.
    ; Both are cleared automatically by the native call at 06FA.
    ld hl,GetReady
    ld de,$c47d
    ld bc,8
    ldir
    ld bc,$7cb0
    jp $28b5
PlayerPrompt:
    ld a,(Mode)
    or a
    jp z,$2862
    ld a,($ed6f)
    rrca
    ret nc
    ld bc,$60c0
    call $2883
    ld bc,$90c0
    jp $2897
    assert $ <= $413e
    if $ < $413e
        defs $413e-$,0
    endif
    assert $ == $413e
; Apply the cost to the outgoing player. Keep both fractional
; remainders unless the 10 seconds reach or cross the lap cap.
DeathCost:
    call PlayerLap
    inc hl
    ld a,(hl)
    cp $b2                 ; 2:50.00
    jp nc,CapSeconds
    call PlusSeconds
    call PlayerClock
    inc hl
PlusSeconds:
    ld a,(hl)
    and 63
    cp 50
    ld a,10
    jr c,.add
    ld a,14                ; skip the unused seconds 60-63
.add:
    add a,(hl)
    ld (hl),a
    ret nc
    dec hl
    inc (hl)
    ret
Packed13:
    db $00,$b4,$01,$1d,$1d,$1d,$00,$01,$01,$01,$85,$08,$00,$19,$19,$19
    db $00,$05,$05,$05,$85,$08,$00,$15,$15,$15,$00,$09,$0a,$09,$85,$08
    db $00,$11,$11,$11,$00,$0d,$0d,$0d,$85,$08,$00,$0d,$0e,$83,$09,$12
    db $11,$85,$08,$00,$09,$09,$85,$23,$85,$08,$84,$3d,$89,$45,$00,$01
    db $02,$85,$57,$85,$08,$ce,$01,$7f
    assert $ <= $41a8
    if $ < $41a8
        defs $41a8-$,0
    endif
    assert $ == $41a8
; Test the next rank without spending it until the drop is due.
AdvanceCounter:
    ; Spend at most one protected return per contact. The natural
    ; wall threshold still applies after this count reaches zero.
    ld hl,ExtraHits
    ld a,(hl)
    or a
    jr z,.rank
    dec (hl)
.rank:
    ld hl,Returns
    call NextReturn
    jr nc,.due
    ld hl,.moves
    ld bc,.end-.moves
    cpir
    jr nz,.store
.due:
    ld d,a
    ld a,(ExtraHits)
    or a
    ret nz                 ; keep rank below the threshold until due
    jp QueueMarch
.store:
    ; Only committed returns change speed. Testing the countdown or
    ; using a multiball credit leaves all live balls at their old tier.
    jp SetRank
    assert $ == $41ce
.moves:
    ; Sorted thresholds for both the wall and the hits remaining.
    db 5,9,13
    db 16,19,22,25,28,31
    db 33,35,37,39,41,43,45,47,49,51,MaxRank
.end:
    assert $ == $41e2

; Preserve 10CA's stack frame. Bypass the stock +2 to (IX+2) for
; shallow angles 6 through 10 modulo 16. Keep motion and collisions.
FixedSpeed:
    push hl
    jp $10e6
    assert $ <= $41e8
    defs $41e8-$,$ff
; Four full blue rows, four blank, four green. Clear the rest per player.
PlainBricks:
    ld a,(Mode)
    or a
    jr z,.done
    ld hl,($ed88)
    ld b,52
    ld a,Blue
    call .fill
    ld b,52
    xor a
    call .fill
    ld b,52
    ld a,Green
    call .fill
    ld b,78
    xor a
    call .fill
    call LowerBase
    ld b,LowCells
    xor a
    call .fill
.done:
    ld a,($ed72)
    ret
.fill:
    ld (hl),a
    inc hl
    djnz .fill
    ret
UpperDigits:
    jp c,StatTile
    jp SpareHundreds
    assert $ <= $4224
    if $ < $4224
        defs $4224-$,$ff
    endif
    assert $ == $4224
; Draw native rank labels and initials with a wider time column.
TableDispatch:
    call RecordKind
    cp 2
    jr z,.speed
    call RankHead
    jp RankColumns
.speed:
    ld b,6
    call $a41d
    ld de,$e564
    ld hl,TimeColumns
    ld c,16
    call $a40d
    ld de,$e50a
    ld a,($ef66)
    or a
    jr nz,.caption
    ld hl,TimeColumns
    ld de,$e618
    ld c,16
    call $a40d
    ld hl,$a097
    ld de,$e652
    ld c,8
    call $a40d
    ld de,$e50a
.caption:
    call TimeCaption
    ld c,16
    call $a40d
    ld hl,$e5e8
    ld de,$ef79
    ld b,5
.rows:
    push bc
    push de
    push hl
    call ReadRecord
    pop hl
    pop de
    ld a,7
    call $a3ea
    ld bc,4
    add hl,bc
    pop bc
    djnz .rows
    jp RankRounds
TimeColumns:
    db 16,"TIME  ROUND NAME"

; When the L supply is gone, only restore columns 11 through 17.
HideAmmo:
    ld de,PreviewBase
    ld hl,$e47e
    ld b,7
    jp RestoreStrip
    assert $ <= $42a7
    if $ < $42a7
        defs $42a7-$,$ff
    endif
; Round 14 in the native tile order. ExpandGrid decodes the copy spans.
Packed14:
    db $00,$b3,$01,$16,$15,$8b,$01,$ff,$8b,$42,$ff,$8c,$1a,$16,$8d,$5b
    db $06,$03,$8a,$01,$06,$8d,$34,$02,$01,$8a,$01,$02,$8d,$8f,$0a,$8b
    db $34,$0a,$8d,$68,$12,$11,$8a,$01,$12,$8d,$c3,$8c,$1a,$11,$8d,$9c
    db $7f
    defs 6,$ff
    assert $ == $42de
    db $3a,$5f

    db $c5,$21,$6b,$4b,$cd,$a8,$3d,$e9,$3a,$18,$c5,$cb,$5f,$c0,$3a,$2c ; 42e0
    db $c5,$cb,$5f,$c0,$3a,$14,$c5,$e6,$11,$28,$12,$ed,$5b,$91,$c4,$cd ; 42f0
    db $e7,$44,$30,$76,$3a,$67,$c5,$cb,$47,$20,$79,$18,$5d,$3a,$28,$c5 ; 4300
    db $e6,$11,$28,$11,$2a,$89,$c4,$cd,$fb,$44,$30,$5e,$3a,$67,$c5,$cb ; 4310
    db $47,$20,$61,$18,$4d,$2a,$89,$c4,$ed,$5b,$91,$c4,$cd,$ca,$45,$30 ; 4320
    db $49,$3a,$67,$c5,$cb,$47,$20,$4c,$3a,$12,$c5,$cb,$5f,$20,$2b,$3a ; 4330
    db $26,$c5,$cb,$5f,$20,$2c,$21,$0a,$c5,$11,$1e,$c5,$cd,$f6,$45,$21 ; 4340
    db $18,$c5,$11,$2c,$c5,$fd,$e5,$fd,$21,$1b,$c5,$cd,$0f,$45,$fd,$e1 ; 4350
    db $3a,$67,$c5,$cb,$c7,$32,$67,$c5,$18,$2c,$11,$1e,$c5,$cd,$40,$46 ; 4360
    db $18,$dd,$21,$0a,$c5,$cd,$7c,$46,$18,$d5,$3a,$67,$c5,$cb,$87,$32 ; 4370
    db $67,$c5,$18,$12,$3a,$0a,$c5,$47,$3a,$1e,$c5,$90,$30,$02,$2f,$3c ; 4380
    db $fe,$03,$30,$02,$18,$b0,$3a,$40,$c5,$cb,$5f,$c0,$3a,$14,$c5,$e6 ; 4390
    db $11,$28,$12,$ed,$5b,$99,$c4,$cd,$e7,$44,$30,$75,$3a,$67,$c5,$cb ; 43a0
    db $4f,$20,$77,$18,$5c,$3a,$3c,$c5,$e6,$11,$28,$11,$2a,$89,$c4,$cd ; 43b0
    db $fb,$44,$30,$5d,$3a,$67,$c5,$cb,$4f,$20,$5f,$18,$4c,$2a,$89,$c4 ; 43c0
    db $ed,$5b,$99,$c4,$cd,$ca,$45,$30,$48,$3a,$67,$c5,$cb,$4f,$20,$4a ; 43d0
    db $3a,$12,$c5,$cb,$5f,$20,$2a,$3a,$3a,$c5,$cb,$5f,$20,$2b,$21,$0a ; 43e0
    db $c5,$11,$32,$c5,$cd,$f6,$45,$21,$18,$c5,$11,$40,$c5,$fd,$e5,$fd ; 43f0
    db $21,$2f,$c5,$cd,$0f,$45,$fd,$e1,$3a,$67,$c5,$cb,$cf,$32,$67,$c5 ; 4400
    db $c9,$11,$32,$c5,$cd,$40,$46,$18,$de,$21,$0a,$c5,$cd,$7c,$46,$18 ; 4410
    db $d6,$3a,$67,$c5,$cb,$8f,$32,$67,$c5,$c9,$3a,$0a,$c5,$47,$3a,$32 ; 4420
    db $c5,$90,$30,$02,$2f,$3c,$fe,$03,$d0,$18,$b3,$3a,$2c,$c5,$cb,$5f ; 4430
    db $c0,$3a,$40,$c5,$cb,$5f,$c0,$3a,$28,$c5,$e6,$11,$28,$12,$ed,$5b ; 4440
    db $99,$c4,$cd,$e7,$44,$30,$75,$3a,$67,$c5,$cb,$57,$20,$77,$18,$5c ; 4450
    db $3a,$3c,$c5,$e6,$11,$28,$11,$2a,$91,$c4,$cd,$fb,$44,$30,$5d,$3a ; 4460
    db $67,$c5,$cb,$57,$20,$5f,$18,$4c,$2a,$91,$c4,$ed,$5b,$99,$c4,$cd ; 4470
    db $ca,$45,$30,$48,$3a,$67,$c5,$cb,$57,$20,$4a,$3a,$26,$c5,$cb,$5f ; 4480
    db $20,$2a,$3a,$3a,$c5,$cb,$5f,$20,$2b,$21,$1e,$c5,$11,$32,$c5,$cd ; 4490
    db $f6,$45,$21,$2c,$c5,$11,$40,$c5,$fd,$e5,$fd,$21,$2f,$c5,$cd,$0f ; 44a0
    db $45,$fd,$e1,$3a,$67,$c5,$cb,$d7,$32,$67,$c5,$c9,$11,$32,$c5,$cd ; 44b0
    db $40,$46,$18,$de,$21,$1e,$c5,$cd,$7c,$46,$18,$d6,$3a,$67,$c5,$cb ; 44c0
    db $97,$32,$67,$c5,$c9,$3a,$1e,$c5,$47,$3a,$32,$c5,$90,$30,$02,$2f ; 44d0
    db $3c,$fe,$03,$d0,$18,$b3,$c9,$cb,$47,$20,$08,$26,$40,$2e,$18,$cd ; 44e0
    db $ca,$45,$c9,$26,$b0,$2e,$18,$cd,$ca,$45,$c9,$cb,$47,$20,$08,$16 ; 44f0
    db $40,$1e,$18,$cd,$ca,$45,$c9,$16,$b0,$1e,$18,$cd,$ca,$45,$c9,$7e ; 4500
    db $cb,$5f,$c2,$8a,$45,$cb,$7f,$ca,$6b,$45,$e6,$cc,$f5,$3a,$66,$c5 ; 4510
    db $cb,$47,$20,$10,$f1,$cb,$ef,$77,$1a,$cb,$7f,$28,$17,$e6,$cc,$cb ; 4520
    db $e7,$12,$18,$10,$f1,$cb,$e7,$77,$1a,$cb,$7f,$28,$07,$e6,$cc,$cb ; 4530
    db $ef,$12,$18,$00,$3a,$66,$c5,$cb,$4f,$20,$10,$7e,$cb,$77,$20,$03 ; 4540
    db $cb,$f7,$77,$1a,$cb,$77,$c8,$cb,$b7,$12,$c9,$7e,$cb,$77,$28,$03 ; 4550
    db $cb,$b7,$77,$1a,$cb,$77,$c0,$cb,$f7,$12,$c9,$1a,$cb,$5f,$c2,$ad ; 4560
    db $45,$cb,$7f,$c8,$e6,$cc,$f5,$3a,$66,$c5,$cb,$47,$20,$06,$f1,$cb ; 4570
    db $e7,$12,$18,$c0,$f1,$cb,$ef,$12,$18,$ba,$c3,$6b,$45,$cb,$57,$28 ; 4580
    db $0e,$cb,$97,$77,$dd,$36,$13,$00,$dd,$36,$12,$00,$c3,$6b,$45,$cb ; 4590
    db $d7,$77,$dd,$36,$13,$00,$dd,$36,$12,$00,$c3,$6b,$45,$c9,$cb,$57 ; 45a0
    db $28,$0c,$cb,$97,$12,$fd,$36,$13,$00,$fd,$36,$12,$00,$c9,$cb,$d7 ; 45b0
    db $12,$fd,$36,$13,$00,$fd,$36,$12,$00,$c9,$af,$32,$66,$c5,$44,$4d ; 45c0
    db $7a,$90,$30,$0c,$2f,$3c,$f5,$3a,$66,$c5,$cb,$c7,$32,$66,$c5,$f1 ; 45d0
    db $fe,$0f,$d0,$7b,$91,$30,$0c,$2f,$3c,$f5,$3a,$66,$c5,$cb,$cf,$32 ; 45e0
    db $66,$c5,$f1,$fe,$0f,$c9,$e5,$3a,$66,$c5,$21,$bf,$46,$cd,$a8,$3d ; 45f0
    db $e9,$e1,$7e,$a7,$28,$3a,$fe,$18,$38,$2b,$18,$34,$e1,$7e,$a7,$28 ; 4600
    db $2f,$fe,$09,$30,$20,$18,$29,$e1,$7e,$d6,$10,$38,$18,$a7,$28,$20 ; 4610
    db $fe,$09,$30,$11,$18,$1a,$e1,$7e,$d6,$08,$38,$09,$a7,$28,$11,$fe ; 4620
    db $09,$30,$02,$18,$0b,$7e,$e5,$21,$4b,$4b,$cd,$50,$20,$7e,$e1,$77 ; 4630
    db $3a,$66,$c5,$21,$cf,$46,$cd,$a8,$3d,$e9,$1a,$a7,$c8,$fe,$18,$38 ; 4640
    db $21,$c9,$1a,$a7,$c8,$fe,$09,$30,$19,$c9,$1a,$d6,$10,$38,$13,$a7 ; 4650
    db $c8,$fe,$09,$30,$0d,$c9,$1a,$d6,$08,$38,$07,$a7,$c8,$fe,$09,$30 ; 4660
    db $01,$c9,$1a,$21,$4b,$4b,$cd,$50,$20,$7e,$12,$c9,$e5,$3a,$66,$c5 ; 4670
    db $21,$c7,$46,$cd,$a8,$3d,$e9,$e1,$7e,$a7,$c8,$fe,$18,$38,$24,$c9 ; 4680
    db $e1,$7e,$a7,$c8,$fe,$09,$30,$1b,$c9,$e1,$7e,$d6,$10,$38,$14,$a7 ; 4690
    db $c8,$fe,$09,$30,$0e,$c9,$e1,$7e,$d6,$08,$38,$07,$a7,$c8,$fe,$09 ; 46a0
    db $30,$01,$c9,$7e,$e5,$21,$4b,$4b,$cd,$50,$20,$7e,$e1,$77,$c9,$01 ; 46b0
    db $46,$0c,$46,$17,$46,$26,$46,$87,$46,$90,$46,$99,$46,$a6,$46,$66 ; 46c0
    db $46,$5a,$46,$52,$46,$4a,$46,$7c,$d6,$18,$38,$29,$cb,$3f,$cb,$3f ; 46d0
    db $cb,$3f,$cb,$3f,$fe,$0d,$30,$1d,$67,$7d,$d6,$18,$d8,$cb,$3f,$cb ; 46e0
    db $3f,$cb,$3f,$6f,$3e,$11,$95,$d8,$7d,$a7,$28,$06,$af,$c6,$0d,$2d ; 46f0
    db $20,$fb,$84,$a7,$c9,$37,$c9,$dd,$7e,$03,$e6,$07,$28,$0b,$dd,$7e ; 4700
    db $03,$cb,$67,$c2,$47,$48,$c3,$ae,$47,$dd,$7e,$03,$e6,$1c,$cb,$3f ; 4710
    db $cb,$3f,$cb,$3f,$21,$43,$4b,$cd,$a8,$3d,$e9,$dd,$cb,$11,$4e,$20 ; 4720
    db $2f,$dd,$cb,$11,$46,$20,$3a,$cd,$3b,$49,$d0,$dd,$cb,$11,$6e,$20 ; 4730
    db $04,$cd,$87,$49,$d0,$dd,$cb,$11,$66,$20,$04,$cd,$1f,$4a,$d0,$dd ; 4740
    db $cb,$11,$b6,$dd,$cb,$11,$a6,$dd,$cb,$11,$ae,$dd,$36,$03,$10,$c9 ; 4750
    db $cd,$70,$4a,$38,$d2,$dd,$cb,$11,$6e,$20,$cc,$cd,$87,$49,$38,$c7 ; 4760
    db $c9,$cd,$a4,$4a,$38,$c1,$dd,$cb,$11,$66,$20,$bb,$cd,$1f,$4a,$38 ; 4770
    db $b6,$c9,$cd,$d3,$49,$d0,$dd,$cb,$11,$6e,$20,$04,$cd,$87,$49,$d0 ; 4780
    db $dd,$cb,$11,$66,$20,$04,$cd,$1f,$4a,$d0,$cd,$e0,$48,$dd,$cb,$11 ; 4790
    db $ae,$dd,$cb,$11,$a6,$dd,$cb,$11,$f6,$dd,$36,$03,$00,$c9,$dd,$cb ; 47a0
    db $11,$76,$20,$2c,$cd,$d3,$49,$d0,$dd,$cb,$11,$6e,$20,$04,$cd,$87 ; 47b0
    db $49,$d0,$dd,$cb,$11,$66,$20,$04,$cd,$1f,$4a,$d0,$cd,$e0,$48,$dd ; 47c0
    db $cb,$11,$ae,$dd,$cb,$11,$a6,$dd,$cb,$11,$f6,$dd,$36,$03,$00,$c9 ; 47d0
    db $dd,$cb,$11,$4e,$20,$2f,$dd,$cb,$11,$46,$20,$42,$cd,$3b,$49,$d0 ; 47e0
    db $dd,$cb,$11,$6e,$20,$04,$cd,$87,$49,$d0,$dd,$cb,$11,$66,$20,$04 ; 47f0
    db $cd,$1f,$4a,$d0,$dd,$cb,$11,$b6,$dd,$cb,$11,$a6,$dd,$cb,$11,$ae ; 4800
    db $dd,$36,$03,$10,$c9,$dd,$cb,$11,$6e,$20,$d1,$cd,$87,$49,$38,$cc ; 4810
    db $fd,$7e,$01,$dd,$46,$13,$b8,$c0,$dd,$cb,$11,$8e,$18,$d6,$dd,$cb ; 4820
    db $11,$66,$20,$b8,$cd,$1f,$4a,$38,$b3,$fd,$7e,$01,$dd,$46,$13,$b8 ; 4830
    db $c0,$dd,$cb,$11,$86,$18,$bd,$dd,$cb,$11,$76,$20,$2c,$cd,$d3,$49 ; 4840
    db $d0,$dd,$cb,$11,$66,$20,$04,$cd,$1f,$4a,$d0,$dd,$cb,$11,$6e,$20 ; 4850
    db $04,$cd,$87,$49,$d0,$cd,$e0,$48,$dd,$cb,$11,$ae,$dd,$cb,$11,$a6 ; 4860
    db $dd,$cb,$11,$f6,$dd,$36,$03,$00,$c9,$dd,$cb,$11,$4e,$20,$2f,$dd ; 4870
    db $cb,$11,$46,$20,$42,$cd,$3b,$49,$d0,$dd,$cb,$11,$66,$20,$04,$cd ; 4880
    db $1f,$4a,$d0,$dd,$cb,$11,$6e,$20,$04,$cd,$87,$49,$d0,$dd,$cb,$11 ; 4890
    db $b6,$dd,$cb,$11,$a6,$dd,$cb,$11,$ae,$dd,$36,$03,$10,$c9,$dd,$cb ; 48a0
    db $11,$6e,$20,$d1,$cd,$87,$49,$38,$cc,$fd,$7e,$01,$dd,$46,$13,$b8 ; 48b0
    db $c0,$dd,$cb,$13,$8e,$18,$d6,$dd,$cb,$11,$66,$20,$b8,$cd,$1f,$4a ; 48c0
    db $38,$b3,$fd,$7e,$01,$dd,$46,$13,$b8,$c0,$dd,$cb,$11,$86,$18,$bd ; 48d0
    db $fd,$7e,$00,$c6,$08,$6f,$26,$18,$16,$18,$cd,$d7,$46,$4f,$06,$0d ; 48e0
    db $2a,$88,$ed,$79,$cd,$50,$20,$7e,$e6,$03,$28,$0b,$0c,$f5,$3e,$10 ; 48f0
    db $82,$57,$f1,$10,$eb,$18,$2b,$fd,$6e,$00,$fd,$7e,$01,$c6,$10,$67 ; 4900
    db $cd,$d7,$46,$47,$79,$d6,$0d,$b8,$38,$0c,$dd,$cb,$11,$ce,$dd,$cb ; 4910
    db $11,$86,$dd,$72,$13,$c9,$dd,$cb,$11,$c6,$dd,$cb,$11,$8e,$dd,$72 ; 4920
    db $13,$c9,$3e,$fc,$dd,$a6,$11,$dd,$77,$11,$c9,$fd,$7e,$00,$d6,$08 ; 4930
    db $6f,$fd,$7e,$01,$c6,$0f,$67,$cd,$d7,$46,$da,$d2,$4a,$2a,$88,$ed ; 4940
    db $cd,$50,$20,$7e,$e6,$03,$c2,$d2,$4a,$fd,$7e,$00,$d6,$08,$6f,$fd ; 4950
    db $7e,$01,$d6,$0f,$c6,$10,$67,$cd,$d7,$46,$da,$d2,$4a,$2a,$88,$ed ; 4960
    db $cd,$50,$20,$7e,$e6,$03,$c2,$d2,$4a,$dd,$36,$03,$00,$dd,$cb,$11 ; 4970
    db $ae,$dd,$cb,$11,$a6,$a7,$c9,$fd,$7e,$00,$c6,$07,$6f,$fd,$7e,$01 ; 4980
    db $3d,$fe,$d7,$d2,$cd,$49,$c6,$10,$67,$cd,$d7,$46,$da,$cd,$49,$2a ; 4990
    db $88,$ed,$cd,$50,$20,$7e,$e6,$03,$c2,$cd,$49,$fd,$7e,$00,$d6,$07 ; 49a0
    db $6f,$fd,$7e,$01,$3d,$c6,$10,$67,$cd,$d7,$46,$2a,$88,$ed,$cd,$50 ; 49b0
    db $20,$7e,$e6,$03,$c2,$cd,$49,$dd,$36,$03,$08,$a7,$c9,$dd,$cb,$11 ; 49c0
    db $ee,$37,$c9,$fd,$7e,$00,$c6,$08,$6f,$fd,$7e,$01,$c6,$0f,$67,$cd ; 49d0
    db $d7,$46,$da,$d2,$4a,$2a,$88,$ed,$cd,$50,$20,$7e,$e6,$03,$c2,$d2 ; 49e0
    db $4a,$fd,$7e,$00,$c6,$08,$6f,$fd,$7e,$01,$d6,$0f,$c6,$10,$67,$cd ; 49f0
    db $d7,$46,$da,$d2,$4a,$2a,$88,$ed,$cd,$50,$20,$7e,$e6,$03,$c2,$d2 ; 4a00
    db $4a,$dd,$36,$03,$10,$dd,$cb,$11,$ae,$dd,$cb,$11,$a6,$a7,$c9,$fd ; 4a10
    db $7e,$00,$c6,$07,$6f,$fd,$7e,$01,$d6,$0f,$fe,$09,$da,$6a,$4a,$c6 ; 4a20
    db $10,$67,$cd,$d7,$46,$da,$6a,$4a,$2a,$88,$ed,$cd,$50,$20,$7e,$e6 ; 4a30
    db $03,$c2,$6a,$4a,$fd,$7e,$00,$d6,$07,$6f,$fd,$7e,$01,$d6,$0f,$c6 ; 4a40
    db $10,$67,$cd,$d7,$46,$da,$6a,$4a,$2a,$88,$ed,$cd,$50,$20,$7e,$e6 ; 4a50
    db $03,$c2,$6a,$4a,$dd,$36,$03,$18,$a7,$c9,$dd,$cb,$11,$e6,$37,$c9 ; 4a60
    db $fd,$7e,$01,$c6,$10,$67,$fd,$6e,$00,$cd,$d7,$46,$38,$54,$2a,$88 ; 4a70
    db $ed,$cd,$50,$20,$7e,$e6,$03,$20,$49,$fd,$7e,$01,$c6,$10,$67,$fd ; 4a80
    db $6e,$04,$cd,$d7,$46,$38,$3b,$2a,$88,$ed,$cd,$50,$20,$7e,$e6,$03 ; 4a90
    db $20,$30,$a7,$c9,$fd,$66,$01,$fd,$6e,$00,$cd,$d7,$46,$38,$23,$2a ; 4aa0
    db $88,$ed,$cd,$50,$20,$7e,$e6,$03,$20,$18,$fd,$66,$01,$fd,$6e,$04 ; 4ab0
    db $cd,$d7,$46,$38,$0d,$2a,$88,$ed,$cd,$50,$20,$7e,$e6,$03,$20,$02 ; 4ac0
    db $a7,$c9,$37,$c9,$dd,$cb,$11,$76,$20,$f8,$fd,$7e,$00,$fe,$70,$38 ; 4ad0
    db $f1,$c6,$08,$6f,$26,$18,$cd,$d7,$46,$38,$1c,$0e,$00,$06,$0d,$2a ; 4ae0
    db $88,$ed,$f5,$cd,$50,$20,$7e,$e6,$03,$28,$06,$0c,$3e,$01,$b9,$28 ; 4af0
    db $08,$f1,$3c,$10,$ea,$a7,$c9,$a7,$c9,$f1,$37,$c9,$fd,$7e,$01,$fe ; 4b00
    db $d9,$38,$18,$dd,$7e,$03,$dd,$36,$12,$00,$dd,$36,$13,$00,$dd,$cb ; 4b10
    db $11,$d6,$fd,$36,$01,$d8,$fd,$36,$05,$d8,$c9,$fe,$17,$d0,$dd,$36 ; 4b20
    db $12,$00,$dd,$36,$13,$00,$dd,$cb,$11,$96,$fd,$36,$01,$18,$fd,$36 ; 4b30
    db $05,$18,$c9,$2b,$47,$ae,$47,$82,$47,$47,$48,$10,$11,$12,$13,$14 ; 4b40
    db $15,$16,$17,$18,$19,$1a,$1b,$1c,$1d,$1e,$1f,$00,$01,$02,$03,$04 ; 4b50
    db $05,$06,$07,$08,$09,$0a,$0b,$0c,$0d,$0e,$0f,$e8,$42,$3b,$44,$e6 ; 4b60
    db $44,$89,$c4,$91,$c4,$99,$c4,$03,$0d,$04,$0d,$05,$0d,$08,$0d,$08 ; 4b70
    db $0d,$08,$0d,$ff,$ff,$07,$12,$00,$00,$07,$12,$01,$00,$07,$12,$02 ; 4b80
    db $00,$07,$12,$03,$00,$07,$12,$04,$00,$07,$12,$05,$00,$07,$12,$06 ; 4b90
    db $00,$07,$12,$07,$00,$ff,$ff,$0a,$11,$00,$00,$0a,$11,$01,$00,$0a ; 4ba0
    db $11,$02,$00,$0a,$11,$03,$00,$0a,$11,$04,$00,$0a,$11,$05,$00,$0a ; 4bb0
    db $11,$06,$00,$0a,$11,$07,$00,$0a,$11,$08,$00,$0a,$11,$09,$00,$0a ; 4bc0
    db $11,$0a,$00,$0a,$11,$05,$00,$ff,$ff,$05,$0d,$00,$00,$05,$0d,$01 ; 4bd0
    db $00,$05,$0d,$02,$00,$05,$0d,$03,$00,$05,$0d,$04,$00,$05,$0d,$05 ; 4be0
    db $00,$05,$0d,$06,$00,$05,$0d,$07,$00,$05,$0e,$00,$00,$05,$0e,$01 ; 4bf0
    db $00,$05,$0e,$02,$00,$05,$0e,$03,$00,$05,$0e,$04,$00,$05,$0e,$05 ; 4c00
    db $00,$05,$0e,$06,$00,$05,$0e,$07,$00,$05,$0f,$00,$00,$05,$0f,$01 ; 4c10
    db $00,$05,$0f,$02,$00,$05,$0f,$03,$00,$05,$0f,$04,$00,$05,$0f,$05 ; 4c20
    db $00,$05,$0f,$06,$00,$05,$0f,$07,$00,$ff,$ff,$0a,$10,$00,$00,$0a ; 4c30
    db $10,$01,$00,$0a,$10,$02,$00,$0a,$10,$03,$00,$0a,$10,$04,$00,$0a ; 4c40
    db $10,$05,$00,$0a,$10,$00,$00,$0a,$10,$01,$00,$0a,$10,$02,$00,$0a ; 4c50
    db $10,$03,$00,$0a,$10,$04,$00,$0a,$10,$05,$00,$05,$10,$06,$00,$05 ; 4c60
    db $10,$07,$00,$05,$10,$08,$00,$0a,$10,$09,$00,$05,$10,$08,$00,$05 ; 4c70
    db $10,$07,$00,$05,$10,$06,$00,$0a,$10,$05,$00,$ff,$ff,$05,$13,$00 ; 4c80
    db $00,$05,$13,$01,$00,$05,$13,$02,$00,$05,$13,$03,$00,$05,$13,$00 ; 4c90
    db $00,$05,$13,$04,$00,$05,$13,$05,$00,$ff,$ff,$04,$09,$2c,$00,$04 ; 4ca0
    db $09,$30,$00,$04,$09,$34,$00,$04,$09,$38,$00,$04,$09,$3c,$00,$ff ; 4cb0
    db $ff,$04,$09,$3c,$00,$04,$09,$38,$00,$04,$09,$34,$00,$04,$09,$30 ; 4cc0
    db $00,$04,$09,$2c,$00,$04,$09,$06,$00,$ff,$ff,$15,$30,$16,$10,$17 ; 4cd0
    db $20,$18,$38,$19,$08,$1b,$08,$1c,$08,$1e,$08,$1f,$08,$00,$08,$04 ; 4ce0
    db $08,$06,$08,$07,$08,$08,$2d,$09,$08,$0a,$08,$0b,$08,$0c,$08,$0d ; 4cf0
    db $28,$0e,$08,$0f,$08,$10,$08,$12,$04,$14,$04,$ff,$ff,$0b,$30,$0a ; 4d00
    db $10,$09,$20,$08,$38,$07,$08,$05,$08,$04,$08,$02,$08,$01,$08,$00 ; 4d10
    db $08,$1c,$08,$1a,$08,$19,$08,$18,$2d,$17,$08,$16,$08,$15,$08,$14 ; 4d20
    db $08,$13,$28,$12,$08,$11,$08,$10,$08,$0e,$04,$0c,$04,$ff,$ff,$18 ; 4d30
    db $08,$17,$10,$15,$0a,$14,$0b,$13,$0c,$12,$0d,$11,$1d,$08,$08,$09 ; 4d40
    db $10,$0b,$0a,$0c,$0b,$0d,$0c,$0e,$0d,$0f,$1d,$0e,$28,$0d,$26,$0a ; 4d50
    db $15,$09,$18,$08,$1f,$04,$1a,$01,$0e,$1c,$0e,$19,$10,$17,$1a,$16 ; 4d60
    db $28,$14,$13,$12,$15,$10,$0e,$0d,$1c,$ff,$ff,$12,$28,$13,$26,$16 ; 4d70
    db $15,$17,$18,$18,$1f,$1c,$1a,$1f,$0e,$04,$0e,$07,$10,$09,$1a,$0a ; 4d80
    db $28,$0c,$13,$0e,$15,$10,$0e,$13,$1c,$ff,$ff,$0a,$11,$0e,$34,$0b ; 4d90
    db $11,$08,$11,$05,$11,$02,$34,$06,$11,$ff,$ff,$16,$11,$12,$34,$15 ; 4da0
    db $11,$18,$11,$1b,$11,$1e,$34,$1a,$11,$ff,$ff,$0f,$24,$0d,$39,$0a ; 4db0
    db $1c,$09,$24,$08,$30,$06,$24,$04,$1c,$01,$10,$1d,$13,$1a,$18,$19 ; 4dc0
    db $26,$18,$21,$16,$28,$15,$26,$13,$15,$11,$26,$ff,$ff,$11,$24,$13 ; 4dd0
    db $39,$16,$1c,$17,$24,$18,$30,$1a,$24,$1c,$1c,$1f,$10,$03,$13,$06 ; 4de0
    db $18,$07,$26,$08,$21,$0a,$28,$0b,$26,$0d,$15,$0f,$26,$ff,$ff,$73 ; 4df0
    assert $ == $4e00
; All live cells carry the tier for their current height. Score units are
; tens. No brick contact can change the rank-based movement speed.
ContactSpeed:
    push af
    ld a,(Mode)
    or a
    jr nz,.tier
    pop af
    jp $5a3b
.tier:
    pop af
    ld de,1
    cp Yellow
    jp z,BrickAward
    ld e,3
    cp Green
    jp z,BrickAward
    ld e,5
    cp Orange
    jp z,BrickAward
    ld e,7
    jp BrickAward
ClassicTitle:
    db 8,"ARKANOID"
    assert $ == $4e30

; The native erase pass cannot see a yellow neighbor below row 17.
ShadowGuard:
    ld a,(Mode)
    or a
    jp z,$5ab7
    ld a,(hl)
    cp $c9
    jp nz,$5ab7
    scf
    ret

; The native loop subtracts the current ball. Draw one icon even with
; zero spares in Breakanoid. Other rulesets keep their native icon count.
IconLives:
    ld a,(Mode)
    or a
    ld a,($ed71)
    ret z
    ld a,2
    ret
    assert $ <= $4e4a
    if $ < $4e4a
        defs $4e4a-$,0
    endif
    dw SUM4
    assert $ == $4e4c

    assert $ == $4e4c
; Use the native one-pixel fall, catch band and Vaus extents.
DropFrame:
    ld a,(Mode)
    or a
    jp z,LaserService
    ld a,(Pill)
    or a
    ret z
    ; Use Classic's eight frames, variable dwell, fall, miss and
    ; catch window. Only dispatch after a catch differs.
    jp $5329
    defs $4e5e-$,$ff
CaughtDrop:
    ld a,(Mode)
    or a
    jp z,CheckTriple
    call ClearPill
    ld a,($c663)           ; stable base even when caught mid-spin
    jp TakePill
    defs $4e71-$,$ff

; Right-facing red L, multiplication sign, four decimal digits.
DrawAmmo:
    call ReadStock
    ld (Shots),a
    jp z,HideAmmo
    ld hl,(NextFaces+6)
    ld ($e47e),hl
    dec h
    ld ($e43e),hl
    ld a,($e2bf)           ; untouched floor between ammo and NEXT
    call FloorInk
    ld hl,$e3fe
    jp AmmoNumber
    assert $ <= $4e90
    if $ < $4e90
        defs $4e90-$,0
    endif
; Round 15 in the native tile order. ExpandGrid decodes the copy spans.
Packed15:
    db $00,$cd,$01,$09,$01,$ff,$09,$09,$09,$0a,$83,$04,$ff,$01,$09,$09
    db $01,$1d,$ff,$09,$0a,$0a,$0a,$09,$ff,$0d,$85,$0d,$83,$0e,$84,$0c
    db $86,$0d,$83,$0e,$02,$ff,$0d,$89,$0d,$1d,$01,$0d,$87,$0d,$1e,$87
    db $0d,$0e,$90,$0d,$03,$84,$1a,$02,$84,$1a,$03,$83,$56,$84,$0e,$02
    db $84,$0c,$0a,$84,$6e,$03,$85,$1a,$03,$09,$83,$7d,$85,$0e,$02,$84
    db $0c,$88,$0e,$02,$86,$18,$7f
    defs 3,$ff
    assert $ == $4eea

; Check page 0 before scanning for metal bricks.
MetalTask:
    rst $20    ; yield one frame
    xor a
    ld ($c569),a
    ld hl,$0000
    ld bc,$1000
    ld a,($c569)
    add a,(hl)
    ld ($c569),a
    inc hl
    dec bc
    ld a,b
    or c
    jr nz,$4ef5
    ld a,($c569)
    ld hl,$14d3
    cp (hl)
    jr z,$4f31
    ld ($ed84),a
    cpl
    ld ($ed80),a
    jr z,$4f31
    ld a,$e9
    ld i,a
    rst $20    ; yield one frame
    ld a,$ea
    ld i,a
    rst $20    ; yield one frame
    ld a,$eb
    ld i,a
    rst $20    ; yield one frame
    ld a,$ec
    ld i,a
    rst $20    ; yield one frame
    ld a,$ed
    ld i,a
    rst $20    ; yield one frame
    ld a,$ee
    ld i,a
    rst $20    ; yield one frame
    ld hl,$c56e
    ld de,$c56f
    ld bc,$00e9
    ld (hl),$00
    ldir
    rst $20    ; yield one frame
    ld ix,$c56a
    ld (ix+$00),$00
    ld (ix+$01),$00
    ld (ix+$02),$00
    ld (ix+$03),$00
    call $4fd0
    assert $ == $4f57
    jp MetalCycle
    db $f5,$4f,$21,$6e,$c5,$cd ; 4f5a
    db $50,$20,$7e,$a7,$c4,$88,$4f,$f1,$3c,$10,$ef,$f5,$e7,$f1,$06,$6f ; 4f60
    db $f5,$4f,$21,$6e,$c5,$cd,$50,$20,$7e,$a7,$c4,$88,$4f,$f1,$3c,$10 ; 4f70
    db $ef,$f5,$3e,$03,$df,$f1,$18,$cf,$e5,$f5,$2a,$88,$ed,$79,$cd,$50 ; 4f80
    db $20,$7e,$a7,$20,$05,$f1,$e1,$36,$00,$c9,$f1,$fe,$05,$28,$12,$79 ; 4f90
    db $c5,$cd,$ca,$5a,$c1,$23,$34,$34,$cd,$03,$21,$23,$34,$34,$e1,$34 ; 4fa0
    db $c9,$21,$f0,$0a,$cd,$d1,$20,$3e,$10,$85,$f5,$79,$c5,$cd,$ca,$5a ; 4fb0
    db $c1,$23,$f1,$f5,$77,$cd,$03,$21,$23,$f1,$3c,$77,$e1,$36,$00,$c9 ; 4fc0
    db $e7,$dd,$34,$00,$dd,$7e,$00,$fe,$03,$20,$f5,$af,$dd,$77,$00,$dd ; 4fd0
    db $77,$03,$06,$e9,$dd,$7e,$03,$2a,$88,$ed,$cd,$50,$20,$7e,$e6,$03 ; 4fe0
    db $fe,$03,$20,$39,$dd,$7e,$02,$fe,$05,$28,$13,$dd,$7e,$03,$c5,$cd ; 4ff0
    db $ca,$5a,$c1,$23,$34,$34,$cd,$03,$21,$23,$34,$34,$18,$1f,$21,$f0 ; 5000
    db $0a,$cd,$d1,$20,$3e,$10,$85,$f5,$dd,$7e,$03,$c5,$cd,$ca,$5a,$c1 ; 5010
    db $23,$f1,$f5,$77,$cd,$03,$21,$23,$f1,$3c,$77,$18,$00,$dd,$34,$03 ; 5020
    db $10,$b2,$dd,$34,$02,$dd,$7e,$02,$fe,$06,$c2,$d0,$4f,$dd,$36,$02 ; 5030
    db $00,$c9 ; 5040

    assert $ == $5042
; The explosion uses slots 0-8. Keep the white notice in 9-15
; through the pause. The native transition clears them before READY.
DeathNotice:
    ld a,(Race)
    or a
    jr z,.normal
    call DeathCost
    ld hl,$c4a1
    ld bc,$0748
    ld a,$e6
.pair:
    ld (hl),176
    inc l
    ld (hl),c
    inc l
    ld (hl),3
    inc l
    ld (hl),a
    inc l
    inc a
    ld d,a
    ld a,c
    add a,16
    ld c,a
    ld a,d
    djnz .pair
.normal:
    ld hl,$10a0
    ret
DebrisSize:
    ld bc,$40
    ld a,(Race)
    or a
    ret z
    ld c,35
    ret
    defs $5077-$,$ff
    assert $ == $5077
TakePill:
    cp $f0
    jr z,.reduce
    cp $f8
    jr z,TakeFreeze
    ; Recheck on catch. A missed ball may have freed any of the three
    ; slots while D was falling. Preserve both surviving trajectories.
    call BallCount
    cp 3
    ret nc
    ; A split starts a normal five-return interval. An active Freeze
    ; owns the countdown until its forced drop resets ExtraHits.
    ld a,MultiLimit
    ld (ExtraHits),a
    jp RefillBalls
SaveBalls:
    call BallCount
    or a
    ret z                 ; hatch already saved the pre-exit count
    ld (LaunchCount),a
    ret
    assert $ == $5096
TakePill.reduce:
    ; A pill that was already falling can outlive a board refill.
    ld a,(Returns)
    sub RankCut
    jr nc,.save
    xor a
.save:
    call SetRank
    ld a,6                 ; laser shot at 51C0
    jp $67ae
SetRank:
    ld (Returns),a
    cp FastCount
    jp nc,RankSpeed
    cp MidCount
    ld a,SlowSpeed
    jr c,.save
    ld a,MidSpeed
.save:
    ld ($c462),a
    ret
TakeFreeze:
    ld a,FreezeLimit
    ld (FreezeHits),a
    ld a,$16               ; gold brick hit at 58D8
    jp $67ae
    defs $50c6-$,$ff
; Draw after all the balls have completed their movement.
FinishReturns:
    ld hl,PendingRows
    ld a,(hl)
    or a
    jr z,.done
    dec (hl)
    call SoloMarch
.done:
    ld hl,LastScroll
    ret
    assert $ <= $50d6
    if $ < $50d6
        defs $50d6-$,$ff
    endif
; Round 16 in the native tile order. ExpandGrid decodes the copy spans.
Packed16:
    db $00,$b9,$01,$ff,$8a,$3b,$02,$02,$83,$03,$88,$0b,$83,$1a,$84,$12
    db $86,$0b,$06,$06,$83,$03,$88,$0b,$83,$34,$84,$12,$86,$0b,$1e,$1e
    db $83,$03,$88,$0b,$83,$4e,$84,$12,$86,$0b,$0e,$0e,$83,$03,$88,$0b
    db $83,$68,$84,$12,$86,$0b,$12,$12,$83,$03,$88,$0b,$83,$82,$84,$12
    db $86,$0b,$16,$16,$83,$03,$88,$0b,$83,$d4,$84,$12,$88,$0b,$87,$0f
    db $7f
    defs 5,$ff
    assert $ == $512c
    db $cd,$40,$51,$3a

    db $58,$c6,$cb,$7f,$c2,$29,$53,$47,$3a,$59,$c6,$b8,$c2,$7f,$52,$c9 ; 5130
    db $3a,$59,$c6,$fe,$01,$c0,$21,$65,$c6,$fd,$21,$b9,$c4,$cd,$5b,$51 ; 5140
    db $21,$67,$c6,$fd,$21,$85,$c4,$cd,$5b,$51,$c9,$cb,$76,$c2,$5d,$52 ; 5150
    db $cb,$7e,$20,$62
    assert $ == $5164
    jp LaserGate
    db $fe,$01,$c0,$3a,$6f,$ed,$cb,$4f,$28
    db $1a,$3a,$ff,$bf,$fe,$76,$20,$13,$3a,$c1,$c4,$cb,$7f,$28,$0c,$3a ; 5170
    db $c0,$c4,$cb,$57,$c0,$cb,$d7,$cb,$87,$18,$10,$3a,$66,$ef,$a7,$20 ; 5180
    db $06,$3a,$c0,$c4,$cb,$47,$c0,$cb,$c7,$cb,$97
    assert $ == $519b
    call CountShot
    db $cb,$fe
    db $23,$36,$e8,$3a,$3a,$c4,$d6,$08,$fd,$77,$01,$fd,$36,$00,$e3,$21 ; 51a0
    db $b0,$1b,$cd,$ba,$20,$3e,$c8,$23,$23,$b4,$fd,$77,$02,$fd,$75,$03 ; 51b0
    db $3e,$06,$cd,$ae,$67,$c9,$fd,$35,$00,$fd,$35,$00,$fd,$35,$00,$fd ; 51c0
    db $35,$00,$fd,$35,$00,$fd,$7e,$00,$fe,$18,$30,$06,$cb,$f6,$23,$36 ; 51d0
    db $00,$c9,$11,$fe,$c4,$cd,$2e,$52,$11,$01,$c5,$cd,$2e,$52,$11,$04 ; 51e0
    db $c5,$cd,$2e,$52,$e5,$af,$32,$69,$c6,$fd,$66,$01,$fd,$6e,$00,$cd ; 51f0
    db $d7,$46,$cd,$54,$58,$38,$05,$3e,$ff,$32,$69,$c6,$fd,$7e,$01,$fd ; 5200
    db $6e,$00,$c6,$0c,$67,$cd,$d7,$46,$cd,$54,$58,$38,$05,$3e,$ff,$32 ; 5210
    db $69,$c6,$e1,$3a,$69,$c6,$a7,$c8,$cb,$f6,$23,$36,$00,$c9,$1a,$cb ; 5220
    db $47,$c8,$13,$1a,$d6,$06,$fd,$be,$01,$d0,$c6,$18,$fd,$be,$01,$d8 ; 5230
    db $13,$1a,$d6,$03,$fd,$be,$00,$d0,$c6,$10,$fd,$be,$00,$d8,$1b,$1b ; 5240
    db $1a,$cb,$e7,$cb,$ef,$12,$cb,$f6,$23,$36,$00,$2b,$c9,$23,$34,$7e ; 5250
    db $fe,$01,$20,$04,$fd,$35,$03,$c9,$fe,$06,$20,$04,$fd,$35,$03,$c9 ; 5260
    db $fe,$0b,$c0,$fd,$36,$00,$00,$fd,$36,$01,$00,$2b,$36,$00,$c9,$3a ; 5270
    db $59,$c6,$fe,$01,$28,$12,$fe,$02,$28,$0e,$21,$85,$c4,$22,$5d,$c6 ; 5280
    db $21,$a1,$c4,$22,$5b,$c6,$18,$0c,$21,$a9,$c4,$22,$5d,$c6,$21,$ad ; 5290
    db $c4,$22,$5b,$c6,$21,$19,$53,$3a,$58,$c6,$cb,$ff
    assert $ == $52ac
    ld ($c658),a
    assert $ == $52af
    db $3d
    db $cb,$27,$cd,$56,$20,$7b,$cb,$27,$cb,$27,$cb,$27,$32,$60,$c6,$21 ; 52b0
    db $00,$18,$cd,$ba,$20,$7a,$cd,$50,$20,$e5,$3a,$5a,$c6,$cd,$ca,$5a ; 52c0
    db $c1,$cb,$22,$cb,$22,$cb,$22,$cb,$23,$cb,$23,$cb,$23,$cb,$23,$3e ; 52d0
    db $18,$82,$57,$3e,$18,$83,$5f,$2a,$5b,$c6,$72,$23,$73,$23,$3a,$60 ; 52e0
    db $c6,$b0,$77,$23,$71,$e5,$21,$63,$c6,$23,$77,$2b,$71,$e1,$14,$14 ; 52f0
    db $1c,$1c,$2a,$5d,$c6,$72,$23,$73,$23,$3e,$40,$b0,$77,$23,$71,$3e ; 5300
    db $0a,$32,$61,$c6,$af,$32,$62,$c6,$c9,$13,$10,$13,$18,$14,$08,$14 ; 5310
    db $00,$15,$28,$15,$20,$0c,$30,$00,$00,$3a,$61,$c6,$3d,$32,$61,$c6 ; 5320
    db $20,$30,$3a,$62,$c6,$3c,$32,$62,$c6,$06,$07,$fe,$05,$20,$02,$06 ; 5330
    db $0f,$f5,$78,$32,$61,$c6,$f1,$fe,$08,$20,$04,$af,$32,$62,$c6,$2a ; 5340
    db $5b,$c6,$23,$23,$eb,$2a,$63,$c6,$3a,$62,$c6,$cd,$50,$20,$eb,$72 ; 5350
    db $23,$73,$2a,$5d,$c6,$34,$2a,$5b,$c6,$34,$7e,$fe,$f8,$d2,$eb,$53 ; 5360
    db $7e,$fe,$e2,$d8,$fe,$ec,$d0,$23,$3a,$3a,$c4,$c6,$04,$96,$d8,$3a ; 5370
    db $3b,$c4,$d6,$04,$96,$d0,$af
    assert $ == $5387
    jp CaughtDrop
    db $2a,$5d,$c6,$cd,$6b,$54
    db $2a,$5b,$c6,$cd,$6b,$54,$3a,$59,$c6,$fe,$01,$20,$2b,$cd,$e4,$53 ; 5390
    db $fd,$21,$b9,$c4,$fd,$36,$00,$00,$fd,$36,$01,$00,$fd,$36,$02,$00 ; 53a0
    db $fd,$36,$03,$00,$fd,$21,$85,$c4,$fd,$36,$00,$00,$fd,$36,$01,$00 ; 53b0
    db $fd,$36,$02,$00,$fd,$36,$03,$00,$3a,$58,$c6,$cb,$bf,$32,$58,$c6 ; 53c0
    db $32,$59,$c6
    assert $ == $53d3
    jp PickupPolicy
    db $21,$74,$54,$cd,$56,$20,$eb,$11,$00,$01
    db $cd,$23,$27,$e9,$21,$65,$c6,$cd,$6b,$54,$c9,$af,$2a,$5d,$c6,$cd ; 53e0
    db $6b,$54,$2a,$5b,$c6,$cd,$6b,$54,$3a,$59,$c6,$32,$58,$c6,$c9,$cd ; 53f0
    db $e4,$53,$3e,$00,$32,$69,$c4,$3e,$01,$32,$63,$c4,$c9,$3e,$00,$32 ; 5400
    db $69,$c4,$3e,$02,$32,$63,$c4,$c9,$3e,$00,$32,$69,$c4,$3e,$03,$32 ; 5410
    db $63,$c4,$c9,$3e,$00,$32,$69,$c4,$32,$63,$c4,$3a,$62,$c4,$d6,$02 ; 5420
    db $d8,$c8,$32,$62,$c4,$c9,$3e,$00,$32,$63,$c4,$3e,$00,$32,$69,$c4 ; 5430
    db $3e,$01,$32,$ce,$c4,$c9,$3e,$00,$32,$63,$c4,$3e,$02,$32,$69,$c4 ; 5440
    db $c9
    ld a,$10
    call $67ae
    ld a,($ed71)
    inc a
    ld ($ed71),a
    call $2270
    ld a,$00
    ld ($c463),a
    ld a,$00
    ld ($c469),a
    ret
    db $af,$77,$23,$77,$23 ; 546b
    db $77,$23,$77,$c9,$ff,$53,$0d,$54,$18,$54,$23,$54,$36,$54,$46,$54 ; 5470
    db $51,$54
    xor a
    ld ($c658),a
    ld ($c659),a
    ret
    assert $ == $548a
; Shared decimal balance. In Speed Mode it holds remaining volleys.
; In Breakanoid it holds only permanent extra points per brick.
ReadStock:
    ld hl,Stock
    call PlayerByte
    ld e,(hl)
    inc l
    inc l
    ld d,(hl)
    ld a,d
    or e
    ret
    defs $549a-$,$ff
; Speed Mode keeps a separate four-digit ammunition limit.
ChangeStock:
    call ReadStock
    ld a,e
    add a,c
    daa
    ld e,a
    ld a,d
    adc a,b
    daa
    jr nc,.save
    inc b                  ; 9999 adds minus one in four decimal places
    dec b
    jr nz,.save
    ld a,$99               ; never wrap a full balance to zero
    ld e,$99
.save:
    ld (hl),a
    dec l
    dec l
    ld (hl),e
    ret
PreviewStartAmmo:
    call DrawAmmo
    jp PreviewFrame
ServeHatch:
    call RestorePower
    ld a,($ed72)
    ret
    assert $ <= $54c2
    if $ < $54c2
        defs $54c2-$,$ff
    endif
    assert $ == $54c2
; The last real hit sees ED83=2 before 59D4 removes the brick.
; One cell is the MCU reserve. March and drain cleanup never enter.
ClearedCount:
    ld a,(Mode)
    or a
    jr z,.read
    ld a,($ed83)
    cp 2
    jr nz,.read
    call EarnLife
    call $67ae
    call ClearOwner
    ld (hl),1
.read:
    ld a,($ed83)
    ret
    defs $54e0-$,0
; Per tile: first rank, maximum fill index, lit palette, graphic list.
; The same art is grey before the first rank and ice blue during F.
    assert $ == $54e0
MeterSteps:
    ; One hue per speed. Only the three speed boundaries get a tick.
    db 1,3,$8f,low HalfSpan, MidCount,7,$a7,low TickSpan
    db 13,7,$a7,low FullSpan, 21,7,$a7,low IceSpan
    db FastCount,5,$4f,low FastSpan, 35,5,$4f,low SixSpan
    db 41,4,$4f,low RankSpan, TopCount,6,$87,low TopSpan
    assert $ == $5500

; Each ball spends one return. The last one moves the wall without
; raising rank, even if the ordinary threshold was further away.
CountReturn:
    ld hl,FreezeHits
    ld a,(hl)
    or a
    jp z,AdvanceCounter
    dec (hl)
    ret nz
    jr ForceDrop
QueueMarch:
    ld a,d
    call SetRank           ; price the new interval at the new rank
ForceDrop:
    ld hl,PendingRows
    inc (hl)
; No additional wait for one ball. Two get at least four returns.
RefillWait:
    call BallCount
    dec a
    jr z,.store
    dec a
    ld a,MultiLimit
    call z,TwoWait
.store:
    ld (ExtraHits),a
    ret
    assert $ <= $5526
    if $ < $5526
        defs $5526-$,$ff
    endif
; Round 17 in the native tile order. ExpandGrid decodes the copy spans.
Packed17:
    db $00,$b9,$01,$03,$89,$3b,$15,$15,$16,$03,$0e,$0d,$0d,$88,$0c,$01
    db $01,$01,$0d,$0d,$0e,$84,$59,$84,$0c,$02,$01,$01,$0e,$0d,$85,$0c
    db $15,$01,$01,$83,$0f,$0d,$84,$29,$16,$15,$15,$01,$84,$1b,$85,$0d
    db $15,$84,$0d,$02,$87,$35,$03,$84,$59,$03,$85,$07,$8d,$68,$9f,$0d
    db $ff,$00,$ff,$8b,$0d,$ff,$8b,$0d,$89,$19,$7f
    defs 3,$ff
    assert $ == $5574
    db $11

; Paint the round background before counting bricks.
DrawStage:
    cp $ff
    jr nz,$557e
    ld a,$01
    ld ($c673),a
    sla a
    sla a
    ld hl,$5629
    call $2050
    ld e,(hl)
    ld d,$00
    inc hl
    push hl
    ld hl,$0c30
    call $20d1
    add hl,de
    ex de,hl
    pop hl
    ld b,(hl)
    ld c,b
    inc hl
    ld a,(hl)
    ld ($c671),a
    ld ($c66b),a
    ld hl,$e0c6
    push de
    call $55f6
    push de
    ld de,$0040
    add hl,de
    pop de
    ld a,$04
    call $204a
    djnz $55a4
    ld b,c
    push hl
    ld de,$e7c6
    sbc hl,de
    pop hl
    pop de
    jr c,$55a3
    ld hl,$e706
    ld b,$1d
    ld a,(hl)
    and $07
    ld (hl),a
    ld a,($c66b)
    sub $b8
    or (hl)
    ld (hl),a
    inc hl
    inc hl
    djnz $55c4
    ld a,($c673)
    and a
    jr nz,$55ee
    ld iy,$ed83
    ld (iy+$00),$00
    ld b,$ea
    xor a
    push af
    push bc
    call DrawCell
    pop bc
    pop af
    inc a
    djnz $55e4
    xor a
    ld ($c671),a
    ld ($c673),a
    ret
    push hl
    push de
    push bc
    ld b,$1d
    ld a,e
    add a,$04
    push af
    ld a,($c671)
    sub $b8
    jr nc,$5608
    add a,$b8
    or d
    ld (hl),a
    pop af
    inc hl
    ld (hl),e
    inc hl
    inc e
    dec b
    push af
    ld a,($c671)
    or d
    ld (hl),a
    pop af
    inc hl
    ld (hl),e
    inc hl
    inc e
    cp e
    jr nz,$5623
    push af
    sub $04
    ld e,a
    pop af
    djnz $5610
    pop bc
    pop de
    pop hl
    ret
    db $00,$03,$e0,$00,$0c,$04,$e8 ; 5629
    db $00,$1c,$04,$e8,$00,$2c,$04,$f0,$00 ; 5630

; Low bits 01 normal, 10 capsule-capable, 11 metal.
DrawCell:
    push af
    ld de,($ed88)
    call $204a
    ld a,(de)
    and a
    jr z,$56aa
    cp $ff
    jr z,$564c
    inc (iy+$00)
    and $03
    jr z,$56aa
    cp $03
    jr nz,$5661
    ld a,(de)
    ld de,$56bc
    cp $ff
    jr nz,$566c
    ld de,$56be
    jr $566c
    ld a,(de)
    srl a
    and $0e
    ld de,$56ac
    call $204a
    ld hl,$0af0
    call $20d1
    ld a,(de)
    add a,l
    ld l,a
    jr nc,$5678
    inc h
    inc de
    ld a,(de)
    or h
    ld h,a
    ex de,hl
    pop af
    push af
    push de
    call GridToVideo
    pop de
    ld (hl),d
    inc hl
    ld (hl),e
    inc de
    call $2103
    ld (hl),d
    inc hl
    ld (hl),e
    inc hl
    ld a,(hl)
    and $07
    ld d,a
    ld a,($c66b)
    sub $b8
    add a,d
    ld (hl),a
    inc hl
    call $2103
    ld a,(hl)
    and $07
    ld d,a
    ld a,($c66b)
    sub $b8
    add a,d
    ld (hl),a
    inc hl
    pop af
    ret
    db $00,$c0,$02,$c0 ; 56ac
    db $04,$c0,$06,$c0,$08,$c0,$0a,$c0,$0c,$c8,$0e,$c8,$10,$c8,$10,$d8 ; 56b0
    ld e,$00
    call $56db
    jp LowDispatch
    ld a,e
    cp $03
    jp z,$5795
    bit 0,e
    jp nz,$5765
    bit 1,e
    jp nz,$573b
    jp $583f
    ld a,(ix+$07)
    ld l,a
    and $f8
    ld c,a
    ld a,(ix+$09)
    and $f8
    cp c
    jr z,$56fc
    set 0,e
    bit 0,(ix+$00)
    jr z,$56f8
    ld a,c
    add a,$08
    ld l,a
    jr $56fc
    ld a,c
    sub $03
    ld l,a
    ld (ix+$09),l
    ret
    db $dd,$7e,$08,$67,$e6,$f8,$28,$2f,$fe,$f8,$28,$2b,$47,$dd,$7e,$0a ; 5700
    db $e6,$f8,$b8,$28,$22,$e6,$18,$c5,$f5,$78,$e6,$18,$47,$f1,$a8,$c1 ; 5710
    db $fe,$18,$28,$13,$60,$cb,$cb,$dd,$cb,$00,$4e,$28,$06,$78,$c6,$08 ; 5720
    db $67,$18,$04,$78,$d6,$02,$67,$dd,$74,$0a,$c9,$d9,$dd,$6e,$07,$dd ; 5730
    db $66,$08,$cd,$d7,$46,$cd,$54,$58,$d9,$da,$3f,$58,$fd,$7e,$00,$dd ; 5740
    db $77,$09,$dd,$7e,$0a,$fd,$77,$01,$dd,$7e,$03,$2f,$3c,$e6,$1f,$dd ; 5750
    db $77,$03,$c3,$3a,$58,$d9,$dd,$6e,$07,$dd,$66,$08,$cd,$d7,$46,$cd ; 5760
    db $54,$58,$d9,$da,$3f,$58,$dd,$7e,$09,$fd,$77,$00,$fd,$7e,$01,$dd ; 5770
    db $77,$0a,$dd,$7e,$03,$f5,$2f,$3c,$e6,$0f,$5f,$f1,$e6,$10,$b3,$dd ; 5780
    db $77,$03,$c3,$3a,$58,$d9,$dd,$6e,$07,$dd,$66,$08,$cd,$d7,$46,$d9 ; 5790
    db $da,$3f,$58,$57,$dd,$7e,$03,$cb,$3f,$cb,$3f,$e6,$06,$21,$4c,$58 ; 57a0
    db $cd,$50,$20,$1e,$00,$7e,$82,$fe,$ea,$3f,$f5,$38,$0d,$ed,$4b,$88 ; 57b0
    db $ed,$cd,$44,$20,$0a,$a7,$28,$02,$cb,$cb,$23,$7e,$82,$fe,$ea,$3f ; 57c0
    db $f5,$38,$0d,$ed,$4b,$88,$ed,$cd,$44,$20,$0a,$a7,$28,$02,$cb,$c3 ; 57d0
    db $7b,$a7,$28,$2e,$fe,$03,$20,$0c,$d9,$f1,$cd,$54,$58,$f1,$cd,$54 ; 57e0
    db $58,$d9,$18,$2a,$cb,$43,$28,$0d,$f1,$d9,$c1,$cd,$54,$58,$d9,$da ; 57f0
    db $3f,$58,$c3,$76,$57,$f1,$f1,$d9,$cd,$54,$58,$d9,$da,$3f,$58,$c3 ; 5800
    db $4c,$57,$f1,$f1,$7a,$d9,$a7,$cd,$54,$58,$d9,$da,$3f,$58,$dd,$7e ; 5810
    db $03,$2f,$e6,$10,$5f,$dd,$7e,$03,$e6,$0f,$b3,$dd,$77,$03,$dd,$7e ; 5820
    db $09,$fd,$77,$00,$dd,$7e,$0a,$fd,$77,$01,$dd,$cb,$06,$be,$c9 ; 5830
    assert $ == $583f
    jp YellowFoot
    assert $ == $5842
    db $dd,$77,$09,$dd,$7e,$08,$dd,$77,$0a,$c9,$0d,$ff,$f3,$ff ; 5842
    db $f3,$01,$0d,$01 ; 5850

; MCU resolves the cell address. Empty cells return carry.
BrickContact:
    ret c
    push ix
    push af
    ld a,($c4c4)
    ld ($c674),a
    xor a
    ld ($c4c4),a
    ld hl,$d00b
    inc hl
    ld a,($c4c7)
    inc a
    ld ($c4c7),a
    push hl
    ld hl,$7e98
    call $2050
    ld a,$48
    add a,(hl)
    pop hl
    bit 6,(hl)
    jr z,$5878
    ld ($d018),a
    bit 6,(hl)
    jr z,$587f
    pop af
    push af
    ld ($d018),a
    ld a,($d00c)
    bit 7,a
    jr nz,$5888
    push de
    ld a,($c66a)
    ld e,a
    ld a,($c66c)
    ld d,a
    call AddScore
    ld hl,($c471)
    ld a,(hl)
    ld l,a
    push hl
    ld a,($d00c)
    bit 7,a
    jr nz,$58a1
    ld a,($c433)
    ld e,a
    ld a,($c434)
    ld d,a
    call AddScore
    ld hl,($c471)
    ld a,(hl)
    pop hl
    ld h,a
    pop de
    ld a,($c674)
    ld ($c4c4),a
    ld a,(hl)
    and a
    jp z,$59e4
    cp $ff
    jr nz,$58e0
    pop af
    push af
    ld hl,$c56e
    call $2050
    ld a,(hl)
    and a
    jp nz,$59d8
    ld (hl),$01
    ld a,$16
    call $67ae
    jp $59d8
    cp $e2
    jr nz,$58ec
    ld a,$01
    ld ($c4ce),a
    jp $5994
    ld a,(hl)
    and $03
    cp $03
    jr nz,$5916
    ld e,a
    pop af
    push af
    push hl
    ld hl,$c56e
    call $2050
    ld a,(hl)
    and a
    jr nz,$5903
    ld (hl),$01
    pop hl
    ld a,(hl)
    and $fc
    sub $04
    jp c,$5994
    or e
    ld (hl),a
    ld a,$16
    call $67ae
    jp $59d8
    assert $ == $5916
    jp ColorGate
    nop
    ld a,($c469)
    cp $02
    jr z,$5994
    ld a,($c658)
    bit 7,a
    jr nz,$5994
    push hl
    ld a,($ed6f)
    ld hl,$c4d9
    bit 1,a
    jr z,$5936
    ld hl,$c4dd
    ld a,($c658)
    ld b,a
    ld a,($ef66)
    and a
    ld a,r
    jr nz,$5943
    ld a,(hl)
    pop hl
    and $07
    jr z,$5994
    cp b
    jr nz,$594d
    ld a,$06
    cp $05
    jr z,$5955
    cp $07
    jr nz,$598c
    push hl
    ld a,($ed6f)
    ld hl,$c4d9
    bit 1,a
    jr z,$5963
    ld hl,$c4dd
    ld a,(hl)
    pop hl
    srl a
    srl a
    srl a
    srl a
    and $07
    jr z,$5994
    cp b
    jr nz,$5978
    ld a,$06
    jr $598c
    cp $07
    jr nz,$598c
    ld a,($c474)
    cp $07
    jr nz,$5987
    ld a,$02
    jr $598c
    ld a,$07
    ld ($c474),a
    ld ($c658),a
    pop af
    ld ($c65a),a
    push af
    assert $ == $5994
    jp BrokenCell
    nop
    nop
    ld a,(hl)

; Award a destroyed brick. HL still points to its grid cell.
HitAward:
    assert $ == $599a
    call ContactSpeed
    assert $ == $599d
    xor a
    ld ($c672),a
    ld (hl),a
    pop af
    push af
    call GridToVideo
    ld a,e
    and a
    ld a,$01
    jr nz,$59b0
    ld ($c672),a
    pop af
    push af
    call $5aee
    push hl
    call TextureRow
    pop hl
    ld ix,$c66d
    call $59e9
    call $2103
    call $59e9
    inc hl
    call $5a2c
    call $2103
    call $5a2c
    call ClearedCount
    dec a
    ld ($ed83),a
    pop af
    pop ix
    ld a,($ef63)
    inc a
    ld ($ef63),a
    and a
    ret
    pop af
    pop ix
    scf
    ret
    assert $ == $59e9
    call EraseBounds
    db $38,$47,$3a,$72
    db $c6,$a7,$20,$04,$cb,$41,$28,$1d,$eb,$21,$30,$0c,$cd,$d1,$20,$dd ; 59f0
    db $7e,$00,$cd,$50,$20,$eb,$3a,$6b,$c6,$d6,$b8,$b2,$77,$23,$73,$af ; 5a00
    db $32,$72,$c6,$18,$21,$eb,$21,$30,$0c,$cd,$d1,$20,$dd,$7e,$00,$cd ; 5a10
    db $50,$20,$eb,$3a,$6b,$c6,$b2,$77,$23,$73,$18,$0a ; 5a20
    assert $ == $5a2c
    call ShadowGuard
    db $38
    db $04,$cb,$41,$28,$e0,$23,$dd,$23,$cb,$39,$c9
    exx
    push af
    and $03
    cp $03
    jr nz,$5a50
    pop af
    ld a,($ed72)
    add a,a
    ld hl,$5a73
    call $2050
    jr $5a5b
    pop af
    srl a
    and $0e
    ld hl,$5a63
    call $2050
    ld e,(hl)
    inc hl
    ld d,(hl)
    call AddScore
    exx
    ret
    db $05,$00,$06,$00,$07,$00,$08,$00,$09,$00,$10,$00,$11 ; 5a63
    db $00,$12,$00,$05,$00,$10,$00,$15,$00,$20,$00,$25,$00,$30,$00,$35 ; 5a70
    db $00,$40,$00,$45,$00,$50,$00,$55,$00,$60,$00,$65,$00,$70,$00,$75 ; 5a80
    db $00,$80,$00,$85,$00,$90,$00,$95,$00,$00,$01,$05,$01,$10,$01,$15 ; 5a90
    db $01,$20,$01,$25,$01,$30,$01,$35,$01,$40,$01,$45,$01,$50,$01,$55 ; 5aa0
    db $01,$60,$01,$75,$01,$80,$01,$d5,$eb,$a7,$21,$40,$e7,$ed,$52,$38 ; 5ab0
    db $06,$21,$c6,$e0,$ed,$52,$3f,$eb,$d1,$c9 ; 5ac0

; Thirteen cells per row. Row step 2, brick step -128.
GridToVideo:
    push af
    push bc
    ld c,a
    ld bc,$00ff
    inc c
    sub $0d
    jr nc,$5ad0
    add a,$0d
    ld e,a
    ld d,c
    srl a
    rr b
    sla c
    ld l,c
    ld c,b
    ld b,a
    ld a,l
    ld hl,$e706
    call $2050
    sbc hl,bc
    pop bc
    pop af
    ret
    push de
    ld bc,$0400
    ld de,($ed88)
    sub $0e
    push af
    call $204a
    pop af
    push af
    call $5b39
    srl c
    inc de
    pop af
    push af
    call $5b39
    pop af
    srl c
    ld b,$1b
    add a,b
    cp $ea
    jr nc,$5b16
    ccf
    jr $5b17
    scf
    ld de,($ed88)
    push af
    call $204a
    pop af
    push af
    call $5b39
    srl c
    inc de
    pop af
    call $5b39
    pop de
    ld a,e
    and a
    jr nz,$5b32
    res 0,c
    cp $0c
    jr nz,$5b38
    res 3,c
    ret
    ret c
    ld a,(de)
    and a
    ret z
    set 3,c
    ret
    db $c5 ; 5b40
    assert $ == $5b41
    call TextureStage
    assert $ == $5b44
    db $e6,$03,$01,$04,$04,$20,$03,$01,$03,$04,$cd,$9c ; 5b44
    db $5b,$e5,$28,$04,$0e,$10,$18,$02,$0e,$0c,$dd,$21,$6d,$c6,$cd,$7d ; 5b50
    db $5b,$dd,$23,$dd,$23,$7b,$e6,$03,$fe,$03,$7b,$20,$02,$d6,$04,$d6 ; 5b60
    db $03,$cb,$7f,$28,$01,$81,$5f,$cd,$7d,$5b,$e1,$c1,$c9,$d5,$7b,$d6 ; 5b70
    db $04,$30,$01,$81,$57,$21,$bb,$5b ; 5b80
    assert $ == $5b88
    call TextureStage
    assert $ == $5b8b
    db $e6,$03,$cd,$50,$20 ; 5b8b
    db $7e,$83,$dd,$77,$00,$7e,$82,$dd,$77,$01,$d1,$c9,$f5,$7a,$cd,$b6 ; 5b90
    db $5b,$57,$3e,$0c,$93,$cb,$27,$3c,$41,$cd,$b6,$5b,$cb,$27,$cb,$27 ; 5ba0
    db $82,$5f,$16,$00,$f1,$c9,$90,$30,$fd,$80,$c9,$00,$0c,$1c,$2c,$00 ; 5bb0
    assert $ == $5bc0
; The E pickup at $0b71 requests effect 09. Its two AY periods fall
; by $10 each tick for 24 ticks. Run the original driver for priority,
; mixer, level, register flags and cutoff. Reverse only the two periods.
ShrinkSweep:
    ld a,(Mode)
    or a
    jp z,$627b
    call $627b
    ld a,($e883)
    cp 9
    ret nz
    ld a,($e880)
    bit 1,a
    ret z
    ; Remaining ticks 24..1 select periods $05d0..$0740 and $05e0..$0750.
    ld a,($e893)
    ld b,a
    ld a,$75
    sub b
    ld l,a
    ld h,0
    add hl,hl
    add hl,hl
    add hl,hl
    add hl,hl
    ld ($e894),hl
    ld de,$10
    add hl,de
    ld ($e896),hl
    ret
    assert $ <= $5bf0
    if $ < $5bf0
        defs $5bf0-$,$ff
    endif

    assert $ == $5bf0
; After DetectDrain, cap only unspent protection. A ball loss never
; counts as a paddle hit. Freeze owns its independent counter.
DropCost:
    ld a,(ExtraHits)
    cp 2
    ret c
    call BallCount
    cp 3
    ret nc
    ld c,a
    jp LossLimit
; Ranks 29-45 use speed 7. Rank 46 and above uses speed 8.
RankSpeed:
    cp TopCount
    ld a,TopSpeed
    sbc a,0
    ld ($c462),a
    ret
    defs $5c0b-$,$ff

; Update only on a Speed pickup or an accepted two-beam volley.
; Keep the stock firing and pickup register contracts intact.

RefreshAmmo:
    push af
    push hl
    push de
    push bc
    ld a,(PreviewBase)
    or a
    call nz,DrawAmmo
    pop bc
    pop de
    pop hl
    pop af
    ret

StatTile:
    add a,c
    ld (hl),b
    inc hl
    ld (hl),a
    jp $2103
SpareNumber:
    ld a,($ed71)
    dec a
    cp 10
    jp c,StatTile
    jp StatNumber
    defs $5c2f-$,$ff
    assert $ == $5c2f

ClearPill:
    ld hl,PillShadow
    call $546b
    ld hl,Pill
    jp $546b

; MetalTask still runs its page test and setup. Once Breakanoid is in
; play there are no metal cells to animate. Yield both scan passes to
; leave room for three simultaneous returns and a full wall move.
MetalCycle:
    ld a,(Mode)
    or a
    jr z,.classic
    ld a,(InRally)
    or a
    jr z,.classic
    rst $20
    jr MetalCycle
.classic:
    xor a
    ld b,$7b
    jp $4f5a
    assert $ <= $5c53
    if $ < $5c53
        defs $5c53-$,$ff
    endif
; Round 18 in the native tile order. ExpandGrid decodes the copy spans.
Packed18:
    db $00,$b3,$01,$05,$00,$ff,$1e,$86,$01,$ff,$00,$05,$83,$0d,$ff,$1d
    db $84,$01,$ff,$83,$0d,$06,$00,$ff,$00,$ff,$84,$0c,$83,$08,$06,$84
    db $0d,$19,$ff,$1e,$ff,$09,$88,$0d,$1a,$00,$03,$00,$0a,$8a,$0d,$0e
    db $8c,$0d,$0d,$a0,$1a,$05,$ff,$ff,$ff,$19,$83,$34,$09,$83,$08,$05
    db $b4,$b6,$7f
; Enter at the attribute, return at the tile ID. The carry flag
; permits only real floor tiles. Bank 7 holds the rank meter.
IsFloor:
    ld a,(hl)
    inc l
    and 4
    ret nz
    ld a,(hl)
    sub $86
    cp $3c
    ret
ProgressSecondLine:
    ld a,e                ; shift right three columns from the first line
    add a,$44             ; C8 -> 0C or DC -> 20, including one blank row
    ld e,a
    jp $a40d
    defs $5ca9-$,0
    assert $ == $5ca9
    db $17,$46,$52,$49,$2c,$20,$20

    db $36,$20,$4a,$55,$4e,$20,$31,$39,$38,$36,$2c,$20,$31,$35,$3a,$34 ; 5cb0
    db $39 ; 5cc0
    assert $ == $5cc1
; The title traverses tile IDs 070-105. Reclaimed blanks hold
; white sprite letters and menu borders. Select the original blank space at those positions
; without changing the title loop's DE counter. E=00/01 means 100/101.
TitleTile:
    jp MaskVariety
; Append the HUD to the native lives draw before the prompt and music.
ReadyStats:
    call $2270
    ld a,(Mode)
    or a
    ret z
    xor a
    jp ResetStats
    defs $5cd1-$,$ff
    assert $ == $5cd1
; BC is a positive multiple of thirteen. Copy complete grid rows.
ShiftGrid:
    dup 13
        ldd
    edup
    jp pe,ShiftGrid
    ret
    assert $ <= $5cf2
    if $ < $5cf2
        defs $5cf2-$,$ff
    endif
    assert $ == $5cf2
; The score and the HUD both use the combined bonus, in tens.
BrickBonus:
    call BrickExtra
    or a
    ret z
    rlca
    rlca
    rlca
    rlca
    ld e,a
    ld hl,$e1fe           ; columns 21-25, immediately after the countdown
    ld a,$4c
.tile:
    ld (hl),$9f
    inc hl
    ld (hl),a
    call $2103
    inc a
    cp $4f
    jr nz,.tile
    jp StockDigits.low

; Stock keeps only all-clear credit. A short Vaus can use the headroom
; up to nine tens, without changing the next full-size paddle's award.
BrickExtra:
    ld hl,Stock
    call PlayerByte
    ld a,(hl)
    rrca
    rrca
    rrca
    rrca
    ld e,a
    ld a,(ShortBat)
    add a,e               ; one extra ten while the Vaus is short
    cp 10
    ret c
    ld a,9
    ret
    defs $5d27-$,$ff

; At cell 13 the native neighbor scan borrows when subtracting 14.
; Its next lookup still has carry set and misses the first brick.
FirstShadow:
    ld a,l
    xor 8                  ; row 1 at E708, E is the column
    or e
    jr nz,.done
    ld a,($e707)
    rlca
    jr c,.done
    set 1,c
.done:
    jp OfferDrop
IconBase:
    ld a,c
    rrca
    rrca
    add a,$ac             ; 72C or 75C, matching the floor palette
    ret
HudSymbol:
    push af
    ld a,b
    or 7
    ld (hl),a
    pop af
    inc hl
    ld (hl),a
    jp $2103
Packed19:
    db $00,$b5,$01,$ff,$88,$01,$84,$3f,$0e,$11,$16,$19,$ff,$19,$16,$11
    db $0e,$a2,$0d,$1e,$84,$27,$a7,$34,$8e,$68,$c2,$01,$7f
    assert $ <= $5d68
    if $ < $5d68
        defs $5d68-$,$ff
    endif
    assert $ == $5d68
; Shift lower storage before releasing the last native row. Count only
; falling-off bricks and new arrivals. An empty board retains its reserve.
March:
    call ShiftLower
    call CurrentPhase
    ld a,(hl)
    inc (hl)
    and 4
    jr z,.insert
    ld hl,$ed83
    ld a,(hl)
    add a,13
    ld (hl),a
    ld a,Blue
.insert:
    ld (NewRow),a
    ld hl,($ed88)
    ld de,220
    add hl,de
    push hl
    pop de
    ld bc,13
    ex de,hl
    add hl,bc
    ex de,hl
    ld c,221              ; B is still zero from BC=13
    call ShiftGrid
    ld b,13
    ld a,(NewRow)
.fill:
    ld (de),a
    dec de
    djnz .fill
    ; Only three rows cross a value boundary on any given move.
    ld hl,($ed88)
    ld de,52
    add hl,de
    ld a,Orange
    call .tint
    ld a,Green
    call .tint
    ld a,Yellow
    call .tint
    jp SlideTiles
.tint:
    ld b,13
    ld c,a
.next:
    ld a,(hl)
    or a
    jr z,.hole
    ld (hl),c
.hole:
    inc hl
    djnz .next
    ld de,39
    add hl,de
    ret
; HL addresses the leftmost attribute of this row. C is the logical
; pattern row, including the current wall offset.
PaintRow:
    ld de,ColumnBase
    ld b,26
.loop:
    call PaintBackground
    inc de
    ld a,l
    sub 64
    ld l,a
    jr nc,.same
    dec h
.same:
    djnz .loop
    ret
    assert $ <= $5dda
    if $ < $5dda
        defs $5dda-$,$ff
    endif
    dw SUM5
    assert $ == $5ddc

    assert $ == $5ddc
; Only the live serve owns the preview. The interrupt also runs during
; story and credits, so keep all preview drawing out of DisplayHUD.
; Save the actual floor under both indicators, including their gaps.
StartPreview:
    call ParkBall
    ld a,(Race)
    or a
    ret z
    call ServeHatch
    cp 32                  ; boss starts bare, no NEXT or ammo
    ret nc
    and 3
    add a,a
    add a,a
    add a,$10              ; four floor-matched letters per scene
    ld c,a
    ld hl,$e47e
    ld de,PreviewBase
    ld b,15
.save:
    ld a,(hl)
    ld (de),a
    inc de
    inc hl
    ld a,(hl)
    ld (de),a
    inc de
    call $2103
    djnz .save
    ld hl,$e27e
    ld b,4
.letter:
    ld a,($c66b)
    ld (hl),a
    inc hl
    ld (hl),c
    inc c
    call $2103
    djnz .letter
    jp PreviewStartAmmo
    assert $ <= $5e19
    if $ < $5e19
        defs $5e19-$,0
    endif
; Round 20 in the native tile order. ExpandGrid decodes the copy spans.
Packed20:
    db $00,$b3,$01,$ff,$02,$ff,$06,$ff,$0a,$ff,$0e,$ff,$12,$ff,$16,$ff
    db $ff,$1a,$ff,$03,$87,$02,$1e,$ff,$8d,$4e,$83,$1a,$00,$89,$02,$ff
    db $83,$0f,$8b,$0d,$8b,$0f,$87,$25,$1a,$87,$27,$8a,$0f,$8c,$4e,$1a
    db $00,$00,$89,$1a,$84,$66,$8d,$25,$87,$4e,$88,$32,$86,$77,$89,$37
    db $88,$48,$7f
; The meter uses free bank 7 tiles. IsFloor checks the bank too,
; since some IceSpan IDs also occur in the scrolling floor banks.
FullSpan:
    db $28,$58,$5f,$60,$64,$67,$68,$7c
HalfSpan:
    db $a0,$bc,$bd,$be
TickSpan:
    db $2d,$2c,$85,$c4,$c5,$c6,$c7,$5c
IceSpan:
    db $da,$8c,$8d,$8e,$8f,$90,$94,$95
FastSpan:
    db $2d,$85,$98,$9c,$9e,$9f
SixSpan:
    db $28,$5f,$60,$64,$68,$7c
RankSpan:
    db $db,$dc,$dd,$de,$df
TopSpan:
    db $84,$86,$87,$88,$96,$97,$c8
    assert high FullSpan == high ($-1)
    defs $5e95-$,$ff
    assert $ == $5e95
    db $21,$00,$d0,$11,$94,$e8,$dd,$21,$80,$e8,$cd

    db $14,$5f,$11,$9f,$e8,$cd,$3a,$5f,$dd,$cb,$00,$4e,$28,$07,$3e,$01 ; 5ea0
    db $32,$94,$e9,$18,$23,$3a,$94,$e9,$a7,$28,$0d,$97,$32,$94,$e9,$3d ; 5eb0
    db $32,$11,$e9,$3e,$03,$32,$12,$e9,$11,$14,$e9,$dd,$21,$00,$e9,$cd ; 5ec0
    db $14,$5f,$11,$1f,$e9,$cd,$3a,$5f,$dd,$21,$80,$e8,$21,$80,$e8,$22 ; 5ed0
    db $92,$e9,$cb,$46,$c4,$67,$5f,$dd,$cb,$00,$4e,$28,$09,$dd,$35,$13 ; 5ee0
    db $cc,$3a,$60 ; 5ef0
    assert $ == $5ef3
    call ShrinkSweep
    db $dd,$21,$00,$e9,$21,$00,$e9,$22,$92,$e9 ; 5ef6
    db $cb,$46,$c4,$67,$5f,$dd,$cb,$00,$4e,$c8,$dd,$35,$13,$cc,$3a,$60 ; 5f00
    db $cd,$7b,$62,$c9,$dd,$4e,$11,$97,$dd,$77,$11,$47,$cd,$4f,$5f,$cd ; 5f10
    db $4f,$5f,$cd,$4f,$5f,$79,$a7,$c8,$18,$02,$04,$13,$1f,$30,$fb,$4f ; 5f20
    db $70,$1a,$23,$77,$2b,$79,$a7,$20,$f1,$c9,$dd,$4e,$12,$dd,$36,$12 ; 5f30
    db $00,$06,$0b,$cd,$4f,$5f,$cb,$39,$d0,$70,$1a,$23,$77,$2b,$c9,$cb ; 5f40
    db $39,$30,$0f,$70,$1a,$23,$77,$2b,$04,$13,$70,$1a,$23,$77,$2b,$04 ; 5f50
    db $13,$c9,$04,$04,$13,$13,$c9,$36,$02,$23,$5e,$23,$56,$1a,$23,$23 ; 5f60
    db $77,$13,$1a,$e6,$0f,$20,$02,$3e,$10,$23,$23,$77,$13,$1a,$23,$77 ; 5f70
    db $13,$1a,$23,$77,$13,$dd,$73,$0d,$dd,$72,$0e,$cd,$95,$5f,$2a,$92 ; 5f80
    db $e9,$cd,$ac,$5f,$c9,$1a,$e6,$f0,$dd,$77,$05,$1a,$e6,$0f,$dd,$77 ; 5f90
    db $0a,$13,$1a,$dd,$77,$0b,$13,$1a,$dd,$77,$0c,$c9,$11,$10,$00,$19 ; 5fa0
    db $97,$77,$23,$36,$ff,$23,$36,$03,$23,$36,$01,$23,$06,$0e,$77,$23 ; 5fb0
    db $10,$fc,$3e,$3f,$f6,$00,$dd,$77,$1b,$11,$0b,$00,$06,$07,$97,$77 ; 5fc0
    db $19,$10,$fc,$c9,$dd,$7e,$0a,$a7,$28,$06,$3d,$28,$18,$dd,$77,$0a ; 5fd0
    db $dd,$5e,$0d,$dd,$56,$0e,$13,$1a,$dd,$77,$0b,$13,$1a,$dd,$77,$0c ; 5fe0
    db $dd,$36,$13,$01,$c9,$dd,$35,$07,$28,$17,$dd,$5e,$0d,$dd,$56,$0e ; 5ff0
    db $13,$13,$13,$dd,$73,$0d,$dd,$72,$0e,$cd,$95,$5f,$dd,$36,$13,$01 ; 6000
    db $c9,$dd,$35,$06,$20,$09,$cb,$8e,$cd,$ac,$5f,$cd,$9f,$66,$c9,$dd ; 6010
    db $5e,$01,$dd,$56,$02,$13,$13,$1a,$dd,$77,$07,$13,$13,$dd,$73,$0d ; 6020
    db $dd,$72,$0e,$cd,$95,$5f,$cd,$ac,$5f,$c9,$dd,$4e,$0b,$dd,$46,$0c ; 6030
    db $0a,$fe,$f0,$20,$02,$03,$0a,$a7,$20,$04,$cd,$d4,$5f,$c9,$dd,$77 ; 6040
    db $13,$cd,$5b,$60,$dd,$71,$0b,$dd,$70,$0c,$c9,$03,$0a,$e6,$c0,$c8 ; 6050
    db $0a,$e6,$f0,$d6,$40,$0f,$0f,$0f,$5f,$16,$00,$21,$10,$61,$19,$5e ; 6060
    db $23,$56,$eb,$0a,$e6,$0f,$e9,$dd,$77,$15,$03,$0a,$dd,$77,$14,$11 ; 6070
    db $01,$00,$c3,$ff,$60,$dd,$77,$17,$03,$0a,$dd,$77,$16,$11,$02,$00 ; 6080
    db $18,$6d,$dd,$77,$19,$03,$0a,$dd,$77,$18,$11,$04,$00,$18,$60,$07 ; 6090
    db $07,$07,$07,$dd,$77,$1f,$03,$0a,$dd,$77,$20,$11,$00,$03,$18,$4f ; 60a0
    db $dd,$77,$1c,$11,$20,$00,$7b,$2f,$dd,$a6,$10,$dd,$77,$10,$18,$3f ; 60b0
    db $dd,$77,$1d,$11,$40,$00,$7b,$2f,$dd,$a6,$10,$dd,$77,$10,$18,$2f ; 60c0
    db $dd,$77,$1e,$11,$80,$00,$7b,$2f,$dd,$a6,$10,$dd,$77,$10,$18,$1f ; 60d0
    db $11,$00,$00,$18,$1a,$11,$00,$00,$18,$15,$11,$00,$00,$18,$10,$11 ; 60e0
    db $00,$00,$18,$0b,$cd,$28,$61,$7a,$b3,$ca,$5b,$60,$cb,$7a,$c0,$dd ; 60f0
    db $7e,$11,$b3,$dd,$77,$11,$dd,$7e,$12,$b2,$dd,$77,$12,$c3,$5b,$60 ; 6100
    db $77,$60,$85,$60,$92,$60,$9f,$60,$b0,$60,$c0,$60,$d0,$60,$e0,$60 ; 6110
    db $e5,$60,$ea,$60,$ef,$60,$f4,$60,$87,$87,$5f,$16,$00,$21,$dd,$61 ; 6120
    db $19,$5e,$23,$56,$d5,$23,$5e,$23,$56,$03,$0a,$c9,$0b,$c9,$e6,$1f ; 6130
    db $dd,$77,$1a,$c9,$21,$2f,$6a,$cd,$2d,$62,$fd,$cb,$00,$ce,$11,$00 ; 6140
    db $00,$c9,$e6,$07,$f6,$08,$dd,$77,$21,$0a,$07,$38,$0f,$07,$38,$06 ; 6150
    db $dd,$36,$0f,$00,$18,$13,$dd,$36,$0f,$01,$18,$0d,$07,$38,$06,$dd ; 6160
    db $36,$0f,$02,$18,$04,$dd,$36,$0f,$04,$e6,$e0,$dd,$77,$10,$07,$30 ; 6170
    db $0a,$dd,$36,$1e,$10,$dd,$36,$64,$00,$cb,$fb,$07,$30,$0a,$dd,$36 ; 6180
    db $1d,$10,$dd,$36,$59,$00,$cb,$f3,$07,$30,$0a,$dd,$36,$1c,$10,$dd ; 6190
    db $36,$4e,$00,$cb,$eb,$c9,$21,$47,$6a,$cd,$2d,$62,$11,$00,$00,$c9 ; 61a0
    db $e6,$3f,$f6,$00,$dd,$77,$1b,$c9,$21,$2f,$6a,$cd,$2d,$62,$11,$00 ; 61b0
    db $00,$c9,$e6,$f0,$20,$14,$0a,$e6,$0f,$5f,$16,$00,$21,$1d,$62,$19 ; 61c0
    db $7e,$a7,$28,$06,$2a,$92,$e9,$5f,$19,$72,$5a,$c9,$c9,$3c,$61,$00 ; 61d0
    db $80,$3e,$61,$08,$00,$44,$61,$43,$00,$52,$61,$00,$02,$a6,$61,$22 ; 61e0
    db $00,$a6,$61,$2d,$00,$a6,$61,$38,$00,$b0,$61,$10,$00,$b8,$61,$4e ; 61f0
    db $00,$b8,$61,$59,$00,$b8,$61,$64,$00,$dc,$61,$00,$00,$dc,$61,$00 ; 6200
    db $00,$dc,$61,$00,$00,$dc,$61,$00,$00,$c2,$61,$00,$00,$00,$00,$43 ; 6210
    db $00,$22,$2d,$38,$00,$4e,$59,$64,$00,$00,$00,$00,$00,$fd,$2a,$92 ; 6220
    db $e9,$fd,$19,$16,$c1,$cb,$7f,$28,$02,$cb,$ea,$fd,$72,$00,$e6,$7f ; 6230
    db $fd,$77,$09,$5f,$03,$0a,$fd,$77,$01,$fd,$77,$0a,$cb,$6a,$28,$01 ; 6240
    db $97,$fd,$77,$02,$e5,$16,$00,$62,$6b,$29,$29,$19,$d1,$19,$7e,$fd ; 6250
    db $77,$03,$23,$7e,$fd,$77,$07,$23,$7e,$fd,$77,$08,$23,$5e,$fd,$73 ; 6260
    db $04,$23,$56,$fd,$72,$05,$fd,$36,$06,$00,$c9,$dd,$7e,$0f,$dd,$a6 ; 6270
    db $11,$28,$04,$dd,$cb,$12,$ce,$fd,$2a,$92,$e9,$11,$22,$00,$fd,$19 ; 6280
    db $11,$14,$01,$cd,$e5,$62,$11,$0b,$00,$fd,$19,$11,$16,$02,$cd,$e5 ; 6290
    db $62,$11,$0b,$00,$fd,$19,$11,$18,$04,$cd,$e5,$62,$11,$0b,$00,$fd ; 62a0
    db $19,$11,$08,$00,$21,$1a,$00,$cd,$c1,$63,$11,$0b,$00,$fd,$19,$11 ; 62b0
    db $20,$00,$21,$1c,$00,$cd,$c1,$63,$11,$0b,$00,$fd,$19,$11,$40,$00 ; 62c0
    db $21,$1d,$00,$cd,$c1,$63,$11,$0b,$00,$fd,$19,$11,$80,$00,$21,$1e ; 62d0
    db $00,$cd,$c1,$63,$c9,$d5,$fd,$e5,$e1,$cb,$46,$cb,$86,$c2,$bf,$63 ; 62e0
    db $dd,$7e,$11,$a2,$28,$23,$cb,$76,$ca,$bf,$63,$fd,$5e,$09,$fd,$7e ; 62f0
    db $0a,$fd,$77,$01,$cb,$6e,$28,$01,$97,$fd,$77,$02,$21,$47,$6a,$cd ; 6300
    db $54,$62,$fd,$cb,$00,$fe,$c3,$bf,$63,$cb,$7e,$ca,$bf,$63,$cb,$6e ; 6310
    db $28,$14,$fd,$7e,$0a,$a7,$28,$0a,$23,$7e,$23,$86,$77,$38,$0d,$c3 ; 6320
    db $bf,$63,$23,$23,$18,$06,$23,$23,$35,$c2,$bf,$63,$23,$23,$5e,$23 ; 6330
    db $56,$23,$7e,$34,$26,$00,$6f,$19,$4e,$23,$7e,$a7,$20,$40,$fd,$7e ; 6340
    db $07,$a7,$28,$32,$fd,$35,$07,$20,$2d,$fd,$5e,$08,$cb,$7b,$20,$20 ; 6350
    db $fd,$7e,$0a,$fd,$77,$01,$fd,$cb,$00,$6e,$28,$01,$97,$fd,$77,$02 ; 6360
    db $21,$47,$6a,$cd,$54,$62,$fd,$36,$06,$01,$eb,$4e,$23,$7e,$18,$0e ; 6370
    db $fd,$cb,$00,$be,$18,$39,$fd,$36,$06,$01,$eb,$4e,$23,$7e,$06,$00 ; 6380
    db $91,$4f,$f2,$96,$63,$05,$2a,$92,$e9,$d1,$7a,$16,$00,$19,$5e,$23 ; 6390
    db $56,$eb,$09,$eb,$72,$2b,$73,$dd,$b6,$11,$dd,$77,$11,$fd,$7e,$03 ; 63a0
    db $fd,$86,$01,$fd,$77,$01,$fd,$cb,$00,$6e,$c0,$fd,$77,$02,$c9,$d1 ; 63b0
    db $c9,$d5,$e5,$fd,$e5,$e1,$cb,$46,$28,$0e,$cb,$86,$dd,$7e,$10,$a3 ; 63c0
    db $ca,$c6,$64,$36,$00,$c3,$c6,$64,$dd,$7e,$11,$a3,$20,$06,$dd,$7e ; 63d0
    db $12,$a2,$28,$27,$cb,$76,$ca,$c6,$64,$fd,$5e,$09,$fd,$7e,$0a,$fd ; 63e0
    db $77,$01,$cb,$6e,$28,$01,$97,$fd,$77,$02,$21,$2f,$6a,$cd,$54,$62 ; 63f0
    db $fd,$cb,$00,$fe,$fd,$cb,$00,$9e,$c3,$c6,$64,$cb,$7e,$ca,$c6,$64 ; 6400
    db $cb,$6e,$28,$14,$fd,$7e,$0a,$a7,$28,$0a,$23,$7e,$23,$86,$77,$38 ; 6410
    db $0d,$c3,$c6,$64,$23,$23,$18,$06,$23,$23,$35,$c2,$c6,$64,$23,$23 ; 6420
    db $5e,$23,$56,$23,$6e,$26,$00,$19,$cd,$c9,$64,$30,$44,$fd,$7e,$07 ; 6430
    db $a7,$28,$32,$fd,$35,$07,$20,$2d,$fd,$5e,$08,$cb,$7b,$20,$20,$fd ; 6440
    db $7e,$0a,$fd,$77,$01,$fd,$cb,$00,$6e,$28,$01,$97,$fd,$77,$02,$21 ; 6450
    db $2f,$6a,$cd,$54,$62,$fd,$cb,$00,$9e,$eb,$cd,$c9,$64,$18,$12,$fd ; 6460
    db $cb,$00,$be,$18,$51,$fd,$36,$06,$00,$fd,$cb,$00,$9e,$eb,$cd,$c9 ; 6470
    db $64,$90,$47,$2a,$92,$e9,$d1,$19,$7e,$80,$f2,$90,$64,$97,$18,$14 ; 6480
    db $fe,$10,$38,$10,$fd,$cb,$00,$4e,$28,$08,$fe,$20,$38,$06,$3e,$1f ; 6490
    db $18,$02,$3e,$0f,$77,$d1,$dd,$7e,$11,$b3,$dd,$77,$11,$dd,$7e,$12 ; 64a0
    db $b2,$dd,$77,$12,$fd,$7e,$03,$fd,$86,$01,$fd,$77,$01,$fd,$cb,$00 ; 64b0
    db $6e,$c0,$fd,$77,$02,$c9,$e1,$d1,$c9,$7e,$fd,$cb,$00,$5e,$20,$11 ; 64c0
    db $fd,$cb,$00,$de,$e6,$f0,$0f,$0f,$0f,$0f,$47,$7e,$e6,$0f,$28,$16 ; 64d0
    db $c9,$fd,$cb,$00,$9e,$e6,$0f,$47,$fd,$34,$06,$23,$7e,$e6,$f0,$28 ; 64e0
    db $05,$0f,$0f,$0f,$0f,$c9,$37,$c9 ; 64f0
    assert $ == $64f8
; Stock is packed 00, 30, 60 or 90. Each clear still changes the
; background once. The temporary short-paddle bonus never enters Stock.
ClearScene:
    call ReadStock
    ld a,d
    or a
    ld a,3
    ret nz
    ld a,e
    ld e,0
.count:
    sub $30
    jr c,.done
    inc e
    jr .count
.done:
    ld a,e
    ret
    defs $650d-$,0
; On a new serve the native draw pass can paint the destination directly.
DrawScene:
    ld b,a
    ld a,(Mode)
    or a
    ld a,b
    jp z,$5575
    xor a
    ld (WipeLeft),a
    ld (LastScroll),a
    call LoadScene
    ld a,(Scene)
    jp $5575
    assert $ <= $652d
    if $ < $652d
        defs $652d-$,0
    endif
    assert $ == $652d
; Return PlayState's Z condition to RaceFrame even when the boss
; has no preview. Show the effective drop after the multiball skip.
PreviewFrame:
    call PlayState
    ret z
    ld a,(PreviewBase)
    or a
    jr z,.live
    call NextPill
    ld hl,NextFaces
    ld a,c
    add a,a
    call $2050
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld ($e13e),hl
    dec h
    ld ($e0fe),hl
.live:
    ld a,1
    or a
    ret
; The interrupt can stop a cleared round before BallFrame returns.
; Disarm first so restoring the saved strip is idempotent.
HidePreview:
    xor a
    ld (Timing),a
    ld de,PreviewBase
    ld a,(de)
    or a
    ret z
    ld hl,$e47e
    ld b,15
    call RestoreStrip
    xor a
    ld (PreviewBase),a
    ret
; ChooseLives enters with A=0 and initializes both players once.
ResetClears:
    ld (Phase2),a
    ld (ClearP1),a
    ld (ClearP2),a
    ret
    assert $ <= $6572
    if $ < $6572
        defs $6572-$,0
    endif
; Round 21 in the native tile order. ExpandGrid decodes the copy spans.
Packed21:
    db $00,$b4,$01,$ff,$06,$88,$01,$ff,$83,$0d,$89,$43,$85,$0d,$ff,$86
    db $01,$85,$0d,$87,$1c,$96,$0d,$12,$12,$12,$8a,$1a,$0e,$0e,$0e,$8a
    db $27,$16,$16,$16,$8a,$34,$02,$02,$02,$96,$41,$0a,$84,$01,$ff,$00
    db $8c,$82,$92,$0d,$8a,$01,$00,$7f
; Use the four RANK columns for the snowflake and a separate
; remaining-return count. Restore the label on the first unfrozen frame.
StatusLabel:
    ld a,(FreezeHits)
    or a
    jp z,ShowRank
    ld d,a
    ld hl,$e5fe
    ld a,11
    call StatTile
    ld a,d
    call StatNumber
    jp SpareDigit
; Exposing a hole on the top row always reveals the ceiling shadow.
; Keep the other two neighbor bits for the native shadow pass.
CeilingShade:
    ld a,d
    or a
    jp nz,FirstShadow
    ld a,c
    or 3
    ld c,a
    jp OfferDrop
; Require a released sample on entry and after each selection.
FreshStart:
    ld hl,LastStart
    ld b,(hl)
    ld a,($d00c)
    and 3
    ld (hl),a
    dec b
    dec b
    dec b
    ret z
    ld a,3
    ret
    defs $65df-$,$ff
    defs $65e2-$,$ff
    assert $ == $65e2
    db $8b,$3a,$80,$e9,$47,$3a,$81,$e9,$b8,$c8,$3c,$e6,$0f,$32

    db $81,$e9,$4f,$06,$00,$21,$82,$e9,$09,$7e,$fe,$e0,$30,$07 ; 65f0
    assert $ == $65fe
    jp EffectGate
    assert $ == $6601
    db $cd,$0c,$66,$c9,$fe,$f0,$d0,$cd,$8c,$66,$c9,$6f,$26,$00,$29 ; 6600
    db $11,$23,$69,$19,$4e,$23,$46,$57,$0a,$a7,$c8,$fe,$08,$38,$04,$cd ; 6610
    db $38,$66,$c9,$5f,$60,$69,$23,$4e,$23,$46,$0a,$cb,$7f,$28,$05,$e5 ; 6620
    db $cd,$38,$66,$e1,$1d,$20,$ef,$c9,$6f,$3a,$95,$e9,$a7,$c0,$7d,$d5 ; 6630
    db $e6,$fe,$fe,$84,$11,$80,$e8,$28,$22,$fe,$86,$11,$00,$e9,$28,$1b ; 6640
    db $fe,$f0,$20,$36,$03,$0a,$fe,$84,$dd,$21,$80,$e8,$28,$08,$fe,$86 ; 6650
    db $dd,$21,$00,$e9,$20,$24,$cd,$5b,$60,$18,$1f,$1a,$cb,$4f,$28,$0f ; 6660
    db $21,$05,$00,$19,$6e,$03,$0a,$0b,$e6,$f0,$67,$7d,$bc,$38,$0b,$eb ; 6670
    db $36,$01,$23,$71,$23,$70,$23,$d1,$72,$c9,$d1,$c9,$fe,$ee,$d8,$fe ; 6680
    db $ee,$20,$06,$3e,$ff,$32,$95,$e9,$c9,$3e,$00,$32,$95,$e9,$c9,$dd ; 6690
    db $7e,$08,$cd,$ae,$67,$38,$00,$c9 ; 66a0
    assert $ == $66a8
; Use the native offset, repeat width and lit color at $5629.
; Cache the top tile IDs from right to left for scrolling and row updates.
LoadScene:
    call ClearScene
    ld (Scene),a
    add a,a
    add a,a
    ld hl,$5629
    call $2050
    ld a,(hl)
    add a,$86
    ld d,a
    inc hl
    ld e,(hl)
    inc hl
    ld a,(hl)
    ld ($c66b),a
    ld hl,ColumnBase+25
    ld b,26
.repeat:
    ld c,e
    ld a,d
.column:
    ld (hl),a
    dec hl
    dec b
    ret z
    add a,4
    dec c
    jr nz,.column
    jr .repeat
; The lives byte allows up to 254 spares. Draw the first two
; digits together and leave the final digit in E.
SpareHundreds:
    push de
    call StatNumber
    pop de
    ret
    assert $ <= $66da
    if $ < $66da
        defs $66da-$,$ff
    endif
    dw SUM6
    assert $ == $66dc
; Draw a two-column menu with a wide final row. Each panel
; supplies its own height, illustration columns and label lines.
Card:
    push af
    ld l,(ix+0)
    ld h,(ix+1)
    ld d,$b8
    or a
    jr nz,.dim
    ld d,$c0
.dim:
    push hl
    ld e,2
    call Rim
    ld b,(ix+2)
.middle:
    ld e,7
    call Rim
    djnz .middle
    call Rim
    pop hl
    push hl
    ld bc,-190
    add hl,bc
    ld a,d
    or 6
    ld d,a
    ld a,(ix+2)
    push af
    ld bc,4
    add ix,bc
    ld b,6
    call CardArt
    pop af
    pop hl
    call CardLabel
    pop af
    dec a
    ret
Rim:
    ld c,(ix+3)
    jp TallColumn
    defs $6728-$,0
TileColumn:
    push hl
.next:
    ld (hl),d
    inc hl
    ld (hl),e
    inc e
    inc hl
    dec c
    jr nz,.next
    pop hl
    inc hl
    jp $2103
Heading:
    ld hl,$e586
    ld de,$a811
    ld b,14
.loop:
    ld c,1
    call TileColumn
    djnz .loop
    ret
    assert $ == $6746
IntervalStarts:
    db 5,13,31,51,255
    defs $674e-$,$ff
; Only the type is random. Use bits 2-5 of the generator and reject
; 12-15 here, without waiting for another hit. The caller shifts down
; to 0-11 for equal thirds with one or two balls, halves with three.
RollType:
    ld hl,DropSeed
.retry:
    ld a,(hl)
    ld b,a
    add a,a
    add a,a
    add a,b
    add a,83
    ld (hl),a
    and $3c
    cp $30
    jr nc,.retry
    ret
    assert $ <= $6760
    if $ < $6760
        defs $6760-$,0
    endif
; Round 22 in the native tile order. ExpandGrid decodes the copy spans.
Packed22:
    db $00,$b3,$01,$1d,$8c,$01,$1e,$8c,$01,$8d,$4e,$11,$11,$ff,$00,$ff
    db $12,$11,$12,$85,$06,$86,$0d,$12,$93,$0d,$8d,$27,$8d,$8f,$01,$99
    db $01,$b4,$b6,$7f
; Two balls stop at four. One ball follows the full interval for
; the current rank, even if the next threshold is closer.
LossLimit:
    ld b,MultiLimit
    ld hl,IntervalStarts
    ld a,(Returns)
    jp ScanLimit
    defs $6792-$,$ff
    assert $ == $6792
    db $cd,$95,$5e,$cd,$e3,$65,$c9,$c5,$e5,$47,$18,$09,$78,$cd

    db $2d,$e0,$0e,$20,$cd,$0c,$e0,$78,$cd,$ae,$67,$e1,$c1,$c9,$fe,$f0 ; 67a0
    db $30,$27,$e5,$c5,$47,$3a,$81,$e9,$4f,$3a,$80,$e9,$3c,$e6,$0f,$b9 ; 67b0
    db $20,$01,$0c,$6f,$26,$00,$32,$80,$e9,$79,$e6,$0f,$32,$81,$e9,$78 ; 67c0
    db $01,$82,$e9,$09,$77,$a7,$c1,$e1,$c9,$37,$c9,$21,$00,$20,$01,$00 ; 67d0
    db $10,$af,$32,$95,$e9,$3a,$95,$e9,$86,$32,$95,$e9,$23,$0b,$78,$b1 ; 67e0
    db $20,$f3,$3a,$95,$e9,$21,$46,$35,$be,$28,$1c,$af,$32,$95,$e9,$3a ; 67f0
    db $c7,$c4,$3c,$32,$c7,$c4,$21,$98,$7e,$cd,$50,$20,$3e,$33,$86,$32 ; 6800
    db $18,$d0,$3e,$ef,$ed,$47,$c9,$3e,$ff,$32,$95,$e9,$3e,$ff,$32,$91 ; 6810
    db $e8,$3e,$03,$32,$92,$e8,$3e,$3f,$f6,$00,$32,$9b,$e8,$32,$1b,$e9 ; 6820
    db $3e,$01,$32,$93,$e8,$32,$13,$e9,$c9 ; 6830
    assert $ == $6839
; End of the ball updates. A march uses most of its frame.
; Skip one tick when the wall moved and resume with its new phase.
WipeFrame:
    ld a,(Mode)
    or a
    jp z,$0b34
    call UpdateStats
    ld a,(Texture)
    cp (hl)
    ld (hl),a
    jp nz,$0b34
    ld a,(WipeLeft)
    or a
    call nz,WipeStep
    jp $0b34

; Only the return that restores the opening bands starts a wipe.
NextScene:
    ld a,(Scene)
    cp 3
    ret nc
    call LoadScene
    ld a,29               ; one count per complete tile row
    ld (WipeLeft),a
    ret
; The panel order is independent of the record bank order.
PanelBank:
    jp PickPanel
    assert $ <= $686d
    if $ < $686d
        defs $686d-$,$ff
    endif
    assert $ == $686d
; Only the title uses the originally empty character slots. Replace
; them with a blank space while streaming the native logo in every mode.
MenuTile:
    ; MaskVariety has already excluded the subtitle. Hide GE and T here.
    ld (hl),$b0
    ld a,e
    and $fa
    cp $70
    ld a,32
    ret z
    ld a,d
    or $b0
    ld (hl),a
    ld a,e
    ret
RestoreBank:
    ld hl,$c47b
    res 5,(hl)
    jp ResetStock
RevealTip:
    ld de,(TipDest)
    ld hl,(TipPos)
    ld a,(hl)
    or a
    ret z
    dec a
    jp PutTip
    defs $6895-$,$ff
; Space retained ahead of the timer entry.
    defs 6,0
; Keep the timing latch armed at the limit. Losing a life does
; not reset a capped lap. Only RoundLife starts a new one.
TickPair:
    call LapLimit
    ret nc
    call TickClock
    call BelowCap
    jr nc,.cap
    call PlayerClock
    jp TickClock
.cap:
    call CapLap
    jp OpenHatch
LapLimit:
    call PlayerLap
BelowCap:
    inc hl
    ld a,(hl)
    dec hl
    cp $c0
    ret
; Two passes of eleven tile pairs. LDD sets P/V while BC is nonzero.
; Avoid the LDDR repeat cost so the extra floor work fits the same frame.
CopyWall:
    dup WallRows-1
        ldd
    edup
    jp pe,CopyWall
    ret
ClearOwner:
    ld hl,ClearP1
    jp PlayerByte
LowOccupied:
    call LowerBase
    ld b,LowCells
    xor a
.check:
    or (hl)
    inc hl
    djnz .check
    ret
    assert $ <= $68fe
    if $ < $68fe
        defs $68fe-$,$ff
    endif
; Round 23 in the native tile order. ExpandGrid decodes the copy spans.
Packed23:
    db $00,$b3,$01,$0a,$8c,$01,$8f,$41,$03,$03,$03,$88,$04,$83,$0d,$0e
    db $03,$88,$04,$8d,$1a,$9c,$33,$12,$03,$87,$04,$aa,$33,$16,$03,$87
    db $04,$9c,$66,$00,$7f
    assert $ == $6923
    db $5f,$69,$64,$69,$6b,$69,$72,$69,$87,$69,$8e,$69,$95

    db $69,$9c,$69,$aa,$69,$b1,$69,$bf,$69,$c6,$69,$d4,$69,$db,$69,$e2 ; 6930
    db $69,$e9,$69,$f0,$69,$f7,$69,$fe,$69,$05,$6a,$1a,$6a,$21,$6a,$a3 ; 6940
    db $69,$28,$6a,$79,$69,$80,$69,$b8,$69,$0c,$6a,$13,$6a,$cd,$69,$02 ; 6950
    db $64,$69,$6b,$69,$84,$01,$01,$ff,$01,$b1,$6a,$86,$01,$01,$ff,$01 ; 6960
    db $b1,$6a,$84,$81,$01,$ff,$81,$b8,$6a,$84,$71,$01,$ff,$71,$1a,$6c ; 6970
    db $84,$81,$01,$ff,$81,$38,$6c,$84,$81,$01,$ff,$81,$c5,$6a,$84,$31 ; 6980
    db $01,$ff,$31,$d2,$6a,$84,$71,$01,$ff,$71,$21,$6b,$84,$91,$01,$ff ; 6990
    db $91,$db,$6b,$84,$81,$01,$ff,$81,$a4,$6b,$84,$61,$01,$ff,$61,$d2 ; 69a0
    db $6a,$84,$61,$01,$ff,$61,$0a,$6c,$84,$51,$01,$ff,$51,$f2,$6a,$86 ; 69b0
    db $81,$01,$ff,$81,$8b,$6c,$84,$01,$01,$1d,$01,$b1,$6a,$86,$81,$01 ; 69c0
    db $ff,$81,$79,$6d,$84,$21,$01,$ff,$21,$08,$6e,$86,$81,$01,$ff,$81 ; 69d0
    db $ed,$6e,$86,$71,$01,$ff,$71,$3e,$6f,$86,$8f,$01,$ff,$7f,$95,$6f ; 69e0
    db $84,$41,$01,$ff,$41,$d4,$72,$84,$81,$01,$ff,$81,$b1,$6b,$84,$81 ; 69f0
    db $01,$ff,$81,$c5,$6a,$84,$81,$01,$ff,$81,$46,$6b,$84,$81,$01,$ff ; 6a00
    db $81,$3f,$6c,$84,$81,$01,$ff,$81,$5f,$6c,$84,$71,$01,$ff,$71,$6d ; 6a10
    db $6b,$86,$91,$01,$ff,$91,$8c,$6b,$84,$81,$01,$ff,$81,$08,$73,$00 ; 6a20
    db $00,$ff,$3e,$6a,$00,$00,$ff,$43,$6a,$00,$00,$ff,$45,$6a,$fa,$c8 ; 6a30
    db $63,$10,$00,$21,$00,$12,$00,$00,$00,$ff,$83,$6a,$00,$00,$ff,$87 ; 6a40
    db $6a,$00,$00,$ff,$8a,$6a,$00,$00,$ff,$8d,$6a,$00,$00,$ff,$90,$6a ; 6a50
    db $00,$00,$ff,$98,$6a,$00,$00,$ff,$9c,$6a,$00,$00,$ff,$9f,$6a,$00 ; 6a60
    db $00,$ff,$a3,$6a,$00,$00,$ff,$a7,$6a,$00,$00,$ff,$ab,$6a,$00,$00 ; 6a70
    db $ff,$ae,$6a,$80,$81,$80,$00,$80,$ff,$00,$80,$b0,$00,$f0,$e0,$00 ; 6a80
    db $80,$7c,$85,$7f,$81,$7f,$80,$00,$f0,$f1,$f0,$00,$80,$d0,$00,$f0 ; 6a90
    db $d0,$f0,$00,$f0,$90,$f0,$00,$f0,$b0,$f0,$00,$80,$b0,$00,$b0,$80 ; 6aa0
    db $00,$01,$80,$90,$a0,$f7,$ff,$00,$3f,$40,$60,$8f,$f4,$08,$02,$f8 ; 6ab0
    db $01,$05,$f7,$fe,$00,$3f,$40,$40,$8f,$f4,$09,$02,$f8,$01,$06,$f7 ; 6ac0
    db $fe,$00,$18,$40,$20,$8e,$50,$24,$f7,$fc,$9e,$f4,$01,$01,$f5,$01 ; 6ad0
    db $01,$f8,$01,$18,$f9,$01,$18,$18,$40,$20,$50,$24,$18,$40,$20,$50 ; 6ae0
    db $24,$00,$10,$40,$00,$8f,$50,$10,$f7,$fc,$9f,$f4,$01,$01,$f5,$01 ; 6af0
    db $01,$f8,$01,$0c,$f9,$01,$0c,$10,$40,$00,$50,$10,$10,$40,$00,$50 ; 6b00
    db $10,$10,$40,$00,$50,$10,$10,$40,$00,$50,$10,$10,$40,$00,$50,$10 ; 6b10
    db $00,$08,$40,$60,$8e,$50,$50,$f7,$fc,$9e,$f4,$02,$01,$f5,$02,$01 ; 6b20
    db $f8,$01,$07,$f9,$01,$07,$08,$40,$60,$50,$50,$08,$40,$60,$50,$50 ; 6b30
    db $08,$40,$60,$50,$50,$00,$05,$40,$10,$50,$12,$60,$14,$8e,$9e,$ae ; 6b40
    db $f4,$04,$01,$f5,$04,$01,$f6,$04,$01,$f8,$01,$06,$f9,$01,$06,$fa ; 6b50
    db $01,$06,$f7,$f8,$f0,$34,$40,$20,$50,$22,$60,$24,$00,$1c,$41,$80 ; 6b60
    db $51,$84,$8e,$9e,$f7,$f8,$f4,$06,$01,$f5,$06,$01,$60,$85,$f6,$06 ; 6b70
    db $01,$ae,$f8,$01,$07,$f9,$01,$07,$fa,$01,$07,$00,$22,$46,$80,$56 ; 6b80
    db $90,$80,$90,$f7,$fc,$f8,$02,$02,$f9,$02,$02,$3f,$f8,$01,$07,$f9 ; 6b90
    db $01,$07,$20,$00,$3f,$40,$30,$8f,$f4,$05,$02,$f8,$01,$04,$f7,$fe ; 6ba0
    db $00,$08,$40,$60,$8e,$50,$50,$f7,$fc,$9e,$f4,$02,$01,$f5,$02,$01 ; 6bb0
    db $f8,$01,$06,$f9,$01,$06,$09,$40,$60,$50,$50,$08,$40,$60,$50,$50 ; 6bc0
    db $08,$40,$60,$50,$50,$08,$40,$60,$50,$50,$00,$08,$40,$00,$8e,$50 ; 6bd0
    db $10,$f7,$fc,$9e,$f4,$01,$01,$f5,$01,$01,$f8,$01,$06,$f9,$01,$06 ; 6be0
    db $09,$40,$00,$50,$10,$08,$40,$00,$50,$10,$08,$40,$00,$50,$10,$08 ; 6bf0
    db $40,$00,$50,$10,$08,$40,$00,$50,$10,$00,$18,$47,$40,$8f,$57,$50 ; 6c00
    db $f7,$fc,$9f,$f4,$03,$01,$f5,$03,$01,$00,$3f,$40,$10,$50,$13,$8e ; 6c10
    db $9e,$f7,$fc,$f4,$0a,$01,$f5,$0a,$01,$14,$f8,$01,$04,$f9,$01,$04 ; 6c20
    db $f4,$0b,$01,$f5,$0b,$01,$29,$00,$01,$40,$60,$8e,$f7,$fe,$00,$3f ; 6c30
    db $40,$10,$50,$14,$60,$24,$8e,$9e,$ae,$f4,$04,$01,$f5,$04,$01,$f6 ; 6c40
    db $04,$01,$f8,$01,$05,$f9,$01,$05,$f7,$f8,$fa,$01,$05,$3f,$00,$3f ; 6c50
    db $40,$10,$50,$14,$60,$24,$80,$90,$a0,$f4,$04,$01,$f5,$04,$01,$f6 ; 6c60
    db $04,$01,$f8,$02,$04,$f9,$02,$04,$fa,$02,$04,$f7,$f8,$3f,$3f,$f8 ; 6c70
    db $01,$17,$f9,$01,$17,$fa,$01,$17,$f0,$a0,$00,$0c,$f7,$f8,$8e,$9e ; 6c80
    db $ae,$f8,$00,$05,$f9,$00,$05,$fa,$00,$05,$41,$66,$51,$de,$62,$cd ; 6c90
    db $f4,$00,$08,$f5,$00,$08,$06,$f7,$fc,$41,$66,$51,$de,$8e,$9e,$12 ; 6ca0
    db $f7,$f8,$8e,$9e,$ae,$40,$ef,$51,$66,$63,$bd,$12,$f7,$fb,$ae,$62 ; 6cb0
    db $cd,$06,$f7,$f8,$8e,$9e,$ae,$40,$fd,$51,$2d,$63,$bd,$06,$f7,$fc ; 6cc0
    db $8e,$9e,$40,$ef,$51,$1c,$06,$f3,$39,$8d,$9d,$40,$d5,$51,$0c,$12 ; 6cd0
    db $f7,$f8,$40,$ef,$51,$1c,$62,$cd,$8e,$9e,$ae,$f8,$00,$06,$f9,$00 ; 6ce0
    db $06,$fa,$00,$06,$12,$ae,$63,$bd,$f8,$00,$05,$f9,$00,$05,$fa,$00 ; 6cf0
    db $05,$09,$ae,$62,$cd,$09,$ae,$63,$bd,$09,$ae,$63,$54,$09,$ae,$62 ; 6d00
    db $f7,$0c,$8d,$9d,$ae,$41,$66,$51,$de,$62,$cd,$06,$8e,$9e,$41,$66 ; 6d10
    db $51,$de,$12,$8e,$9e,$ae,$40,$ef,$51,$66,$63,$bd,$f8,$00,$06,$f9 ; 6d20
    db $00,$06,$fa,$00,$06,$12,$ae,$62,$cd,$ae,$fa,$00,$05,$04,$8e,$9e ; 6d30
    db $ae,$f8,$00,$05,$f9,$00,$05,$fa,$00,$05,$40,$d5,$51,$0c,$63,$bd ; 6d40
    db $05,$8e,$9e,$40,$ef,$51,$1c,$05,$8e,$9e,$40,$fd,$51,$2d,$05,$8e ; 6d50
    db $9e,$40,$d5,$51,$0c,$36,$8e,$9e,$ae,$40,$ef,$51,$1c,$62,$cd,$f8 ; 6d60
    db $00,$08,$f9,$00,$08,$fa,$00,$08,$00,$0c,$f7,$f8,$8e,$9e,$40,$ef ; 6d70
    db $50,$ec,$f8,$00,$04,$f9,$00,$04,$06,$8e,$9e,$40,$ef,$50,$ec,$06 ; 6d80
    db $8f,$9f,$ae,$40,$c9,$50,$c7,$64,$b5,$f8,$00,$07,$f9,$00,$07,$fa ; 6d90
    db $00,$04,$06,$ae,$64,$b5,$06,$ae,$64,$b5,$12,$ae,$64,$b5,$09,$8e ; 6da0
    db $9e,$af,$f8,$00,$08,$f9,$00,$08,$40,$d5,$50,$d3,$64,$32,$fa,$00 ; 6db0
    db $06,$09,$8e,$9e,$40,$ef,$50,$ec,$09,$8e,$9e,$af,$41,$0c,$51,$0a ; 6dc0
    db $63,$54,$09,$8e,$9e,$40,$d5,$50,$d3,$09,$f7,$f8,$8f,$9f,$af,$f4 ; 6dd0
    db $00,$04,$f9,$00,$04,$f8,$00,$0f,$f9,$00,$0f,$fa,$00,$04,$40,$ef ; 6de0
    db $50,$ec,$62,$cd,$09,$af,$63,$bd,$09,$af,$62,$cd,$09,$af,$63,$bd ; 6df0
    db $24,$af,$62,$cd,$fa,$00,$04,$00,$0a,$f7,$f8,$f3,$39,$70,$20,$41 ; 6e00
    db $66,$50,$ef,$65,$99,$0a,$f3,$39,$50,$fd,$62,$cd,$0a,$f3,$39,$51 ; 6e10
    db $2d,$65,$99,$0a,$f3,$39,$52,$19,$61,$0c,$0a,$65,$99,$0a,$f3,$39 ; 6e20
    db $50,$fd,$62,$cd,$0a,$f3,$39,$50,$ef,$65,$99,$0a,$62,$cd,$0a,$f3 ; 6e30
    db $39,$50,$fd,$64,$b5,$0a,$f3,$39,$62,$5b,$0a,$64,$b5,$0a,$f3,$39 ; 6e40
    db $62,$5b,$0a,$f3,$39,$64,$b5,$0a,$62,$5b,$0a,$f3,$39,$64,$b5,$0a ; 6e50
    db $f3,$39,$62,$5b,$0a,$05,$f7,$f8,$8c,$9c,$ac,$40,$7f,$50,$7c,$60 ; 6e60
    db $7a,$05,$41,$2d,$51,$2b,$61,$2a,$05,$41,$66,$51,$64,$61,$62,$05 ; 6e70
    db $41,$aa,$51,$a8,$61,$a6,$05,$41,$fb,$51,$f9,$61,$f8,$05,$42,$5b ; 6e80
    db $52,$59,$62,$58,$05,$42,$cd,$52,$ca,$62,$c8,$05,$43,$54,$53,$52 ; 6e90
    db $63,$50,$05,$43,$f6,$53,$f4,$63,$f2,$05,$43,$54,$53,$52,$63,$50 ; 6ea0
    db $05,$42,$cd,$52,$cb,$62,$ca,$05,$42,$5b,$52,$59,$62,$57,$05,$41 ; 6eb0
    db $fb,$51,$f9,$61,$f7,$05,$41,$aa,$51,$a8,$61,$a6,$05,$41,$66,$51 ; 6ec0
    db $64,$61,$62,$05,$41,$2d,$51,$2b,$61,$29,$05,$f7,$f8,$f3,$39,$70 ; 6ed0
    db $10,$41,$66,$50,$fd,$63,$f6,$20,$f3,$39,$70,$10,$00,$08,$f7,$f8 ; 6ee0
    db $8f,$9f,$af,$40,$b3,$f8,$00,$07,$08,$50,$a9,$f9,$00,$07,$9f,$08 ; 6ef0
    db $60,$97,$fa,$00,$07,$af,$08,$40,$86,$f8,$00,$07,$8f,$08,$50,$7f ; 6f00
    db $f9,$00,$07,$9f,$08,$60,$71,$fa,$00,$07,$af,$08,$40,$65,$f8,$00 ; 6f10
    db $07,$8f,$08,$50,$5f,$f9,$00,$07,$9f,$08,$60,$5a,$fa,$00,$07,$af ; 6f20
    db $f0,$20,$40,$55,$8f,$f0,$48,$57,$eb,$9f,$67,$e0,$af,$00,$08,$f7 ; 6f30
    db $f8,$8f,$9f,$af,$40,$c9,$f8,$00,$07,$08,$50,$fd,$f9,$00,$07,$08 ; 6f40
    db $60,$ef,$fa,$00,$07,$08,$41,$3f,$f8,$00,$07,$8f,$08,$51,$0c,$f9 ; 6f50
    db $00,$07,$9f,$08,$61,$52,$fa,$00,$07,$af,$08,$41,$3f,$f8,$00,$07 ; 6f60
    db $8f,$08,$51,$92,$f9,$00,$07,$9f,$08,$61,$de,$fa,$00,$03,$af,$08 ; 6f70
    db $41,$dd,$f8,$00,$03,$8f,$08,$51,$dc,$f9,$00,$05,$9f,$38,$61,$de ; 6f80
    db $fa,$00,$07,$af,$00,$08,$f7,$f8,$f3,$21,$70,$0a,$8d,$9d,$40,$ef ; 6f90
    db $50,$ec,$63,$bd,$08,$f3,$21,$63,$bd,$08,$f3,$21,$40,$d5,$50,$d3 ; 6fa0
    db $61,$de,$08,$f3,$21,$40,$c9,$50,$c7,$08,$f3,$21,$40,$d5,$50,$d3 ; 6fb0
    db $63,$bd,$8e,$9e,$08,$f3,$21,$80,$90,$08,$f3,$21,$40,$ef,$50,$ec ; 6fc0
    db $61,$de,$8d,$9d,$08,$f3,$21,$80,$90,$08,$f3,$21,$40,$d5,$50,$d3 ; 6fd0
    db $64,$32,$8d,$9d,$08,$f3,$21,$80,$90,$08,$f3,$21,$40,$a0,$50,$9d ; 6fe0
    db $62,$19,$8d,$9d,$08,$f3,$21,$80,$90,$08,$f3,$21,$40,$d5,$50,$d3 ; 6ff0
    db $64,$32,$8d,$9d,$08,$f3,$21,$08,$f3,$21,$62,$19,$08,$f3,$21,$80 ; 7000
    db $90,$08,$f3,$21,$40,$ef,$50,$ec,$64,$b5,$8d,$9d,$08,$f3,$21,$08 ; 7010
    db $f3,$21,$40,$d5,$50,$d3,$62,$5b,$08,$f3,$21,$40,$c9,$50,$c7,$08 ; 7020
    db $f3,$21,$40,$d5,$50,$d3,$64,$b5,$08,$f3,$21,$80,$90,$08,$f3,$21 ; 7030
    db $40,$ef,$50,$ec,$62,$5b,$8d,$9d,$08,$f3,$21,$80,$90,$08,$f3,$21 ; 7040
    db $40,$ef,$50,$ec,$64,$fd,$8d,$9d,$08,$f3,$21,$08,$f3,$21,$40,$fd ; 7050
    db $50,$fb,$62,$7e,$08,$f3,$21,$08,$f3,$21,$40,$ef,$50,$ec,$64,$fd ; 7060
    db $08,$f3,$21,$08,$f3,$21,$40,$d5,$50,$d3,$62,$7e,$08,$f3,$21,$08 ; 7070
    db $f7,$f8,$f3,$21,$70,$0a,$8d,$9d,$40,$ef,$50,$ec,$63,$bd,$08,$f3 ; 7080
    db $21,$63,$bd,$08,$f3,$21,$40,$d5,$50,$d3,$61,$de,$08,$f3,$21,$40 ; 7090
    db $c9,$50,$c7,$08,$f3,$21,$40,$d5,$50,$d3,$63,$bd,$8e,$9e,$08,$f3 ; 70a0
    db $21,$80,$90,$08,$f3,$21,$40,$ef,$50,$ec,$61,$de,$8d,$9d,$08,$f3 ; 70b0
    db $21,$80,$90,$08,$f3,$21,$40,$d5,$50,$d3,$64,$32,$8d,$9d,$08,$f3 ; 70c0
    db $21,$80,$90,$08,$f3,$21,$40,$a0,$50,$9d,$62,$19,$8d,$9d,$08,$f3 ; 70d0
    db $21,$80,$90,$08,$f3,$21,$40,$d5,$50,$d3,$64,$32,$8d,$9d,$08,$f3 ; 70e0
    db $21,$08,$f3,$21,$62,$19,$08,$f3,$21,$80,$90,$08,$f3,$21,$40,$c9 ; 70f0
    db $50,$c7,$64,$b5,$8d,$9d,$08,$f3,$21,$08,$f3,$21,$40,$b3,$50,$b0 ; 7100
    db $62,$5b,$08,$f3,$21,$40,$a0,$50,$9e,$08,$f3,$21,$40,$b3,$50,$b0 ; 7110
    db $64,$b5,$08,$f3,$21,$80,$90,$08,$f3,$21,$40,$c9,$50,$c7,$62,$5b ; 7120
    db $8d,$9d,$08,$f3,$21,$80,$90,$08,$f3,$21,$40,$b3,$50,$b0,$64,$32 ; 7130
    db $8d,$9d,$08,$f3,$21,$80,$90,$08,$f3,$21,$40,$86,$50,$84,$62,$19 ; 7140
    db $8d,$9d,$08,$f3,$21,$80,$90,$08,$f3,$21,$40,$b3,$50,$b0,$64,$32 ; 7150
    db $8d,$9d,$08,$f3,$21,$08,$f3,$21,$62,$19,$80,$90,$08,$f3,$21,$08 ; 7160
    db $f7,$f8,$f3,$39,$70,$0b,$40,$6a,$50,$00,$63,$bd,$f4,$00,$03,$08 ; 7170
    db $f3,$39,$08,$f3,$21,$80,$90,$61,$de,$08,$f3,$21,$08,$f3,$39,$40 ; 7180
    db $6a,$50,$00,$63,$bd,$08,$f3,$39,$08,$f3,$21,$80,$90,$61,$de,$08 ; 7190
    db $f3,$21,$08,$f3,$39,$40,$6a,$50,$00,$64,$32,$08,$f3,$39,$08,$f3 ; 71a0
    db $21,$80,$90,$62,$19,$08,$f3,$21,$08,$f3,$21,$40,$6a,$50,$00,$64 ; 71b0
    db $32,$8d,$9d,$ff,$04,$08,$f3,$21,$40,$78,$50,$76,$08,$f3,$21,$40 ; 71c0
    db $86,$50,$84,$62,$19,$08,$f3,$21,$40,$b3,$50,$b0,$08,$f3,$21,$40 ; 71d0
    db $a0,$50,$9d,$64,$b5,$08,$f3,$21,$08,$f3,$21,$62,$5b,$08,$f3,$21 ; 71e0
    db $08,$f3,$21,$64,$b5,$08,$f3,$21,$08,$f3,$21,$62,$5b,$08,$f3,$21 ; 71f0
    db $08,$f3,$21,$64,$fd,$08,$f3,$21,$08,$f3,$21,$62,$7e,$08,$f3,$21 ; 7200
    db $08,$f3,$21,$64,$fd,$80,$90,$08,$f3,$21,$08,$f3,$21,$62,$7e,$08 ; 7210
    db $f3,$21,$08,$f3,$39,$70,$0a,$40,$6a,$50,$00,$63,$bd,$f4,$00,$03 ; 7220
    db $08,$f3,$39,$08,$f3,$21,$80,$90,$61,$de,$08,$f3,$21,$08,$f3,$39 ; 7230
    db $40,$6a,$50,$00,$63,$bd,$08,$f3,$39,$08,$f3,$21,$80,$90,$61,$de ; 7240
    db $08,$f3,$21,$08,$f3,$39,$40,$6a,$50,$00,$64,$32,$08,$f3,$39,$08 ; 7250
    db $f3,$21,$80,$90,$62,$19,$08,$f3,$21,$08,$f3,$21,$40,$6a,$50,$00 ; 7260
    db $64,$32,$8d,$9d,$ff,$04,$08,$f3,$21,$40,$78,$50,$76,$08,$f3,$21 ; 7270
    db $40,$86,$50,$84,$62,$19,$08,$f3,$21,$40,$b3,$50,$b0,$08,$f3,$21 ; 7280
    db $40,$a0,$50,$9d,$64,$b5,$08,$f3,$21,$08,$f3,$21,$62,$5b,$08,$f3 ; 7290
    db $21,$08,$f3,$21,$64,$b5,$08,$f3,$21,$08,$f3,$21,$62,$5b,$08,$f3 ; 72a0
    db $21,$08,$f3,$21,$64,$fd,$08,$f3,$21,$08,$f3,$21,$62,$7e,$08,$f3 ; 72b0
    db $21,$08,$f3,$21,$64,$fd,$80,$90,$08,$f3,$21,$08,$f3,$21,$62,$7e ; 72c0
    db $07,$f3,$21,$00,$07,$f7,$f8,$8f,$9f,$af,$40,$ef,$f8,$00,$07,$07 ; 72d0
    db $50,$a9,$f9,$00,$07,$07,$60,$a0,$fa,$00,$07,$07,$40,$86,$8f,$f8 ; 72e0
    db $00,$07,$07,$50,$78,$9f,$f9,$00,$07,$07,$60,$5f,$fa,$00,$07,$af ; 72f0
    db $0e,$40,$50,$f8,$00,$07,$8f,$00,$05,$f7,$f8,$8d,$9d,$ad,$f8,$00 ; 7300
    db $02,$f9,$00,$02,$fa,$00,$03,$40,$ef,$50,$77,$05,$8d,$9d,$40,$ef ; 7310
    db $50,$77,$14,$8d,$9d,$ad,$40,$ef,$50,$77,$62,$cd,$f8,$00,$05,$f9 ; 7320
    db $00,$05,$fa,$00,$03,$14,$8d,$9d,$ad,$40,$b3,$50,$59,$63,$bd,$14 ; 7330
    db $8d,$9d,$ad,$40,$be,$50,$5e,$62,$cd,$14,$8d,$9d,$ad,$40,$a0,$50 ; 7340
    db $4f,$63,$bd,$14,$8d,$9d,$ad,$40,$b3,$50,$59,$62,$cd,$05,$8d,$9d ; 7350
    db $ad,$f8,$00,$08,$f9,$00,$02,$fa,$00,$03,$40,$ef,$50,$47,$63,$bd ; 7360
    db $05,$9d,$50,$47,$0a,$9d,$50,$47,$05,$9d,$ad,$50,$43,$62,$cd,$05 ; 7370
    db $9d,$50,$43,$0a,$9d,$50,$43,$05,$9d,$ad,$50,$47,$63,$bd,$05,$9d ; 7380
    db $50,$47,$05,$8d,$9d,$f8,$00,$02,$f9,$00,$02,$fa,$00,$03,$40,$ef ; 7390
    db $50,$47,$05,$8d,$9d,$40,$ef,$50,$77,$14,$8d,$9d,$ad,$f8,$00,$05 ; 73a0
    db $f9,$00,$05,$fa,$00,$03,$40,$ef,$50,$77,$62,$cd,$14,$8d,$9d,$ad ; 73b0
    db $40,$b3,$50,$59,$63,$bd,$14,$8d,$9d,$ad,$40,$be,$50,$5e,$62,$cd ; 73c0
    db $14,$8d,$9d,$ad,$40,$a0,$50,$4f,$63,$bd,$0e,$8d,$9d,$ad,$40,$b3 ; 73d0
    db $50,$8e,$62,$cd,$06,$8d,$9d,$ad,$40,$be,$50,$a0,$63,$bd,$f0,$30 ; 73e0
    db $8d,$9d,$ad,$40,$8f,$50,$b3,$62,$cd,$f8,$00,$06,$f9,$00,$06,$fa ; 73f0
    db $00,$06,$00,$00 ; 7400
    assert $ == $7404
; Move every column down one tile, including the pattern behind the
; Vaus. Rebuild the first row below the wall instead of copying a brick
; out of play. Only the life icons stay fixed in the bottom row.
SlideTiles:
    ld hl,Texture
    dec (hl)
    ld hl,$e73f           ; row 28 ID, leftmost playable column
    ld de,ColumnBase
    ld c,26
    jp ScrollFloor
ScrollWall:
    ld bc,2*(WallRows-1)
    call CopyWall
    ex de,hl
    dec l
    pop bc
    ld a,b
    call PaintTop
    ; Row 12 ID to row 28 ID in the adjacent column.
    ld de,-32
    add hl,de
    pop de
    inc de
    dec c
    jp nz,ScrollFloor
    ; One native enemy explosion per completed advance. Same command as
    ; $3c9b, without the enemy's score or animation. Tail-call the queue.
AdvanceSound:
    ld a,$14
    jp $67ae
ClassicTip:
    db " 33 ROUNDS. BEAT DOH. ",0
    assert $ == $7446
; Called only when the full size Vaus first touches the ceiling via the ball.
LatchShrink:
    ld (ShortBat),a
    ld ($e5fe),a           ; repaint the bonus with the new paddle
    ld a,9
    jp $67ae
    defs $7453-$,$ff

RankLetters:
    ld (hl),d
    inc hl
    ld (hl),a
    call $2103
    inc a
    dec e
    jr nz,RankLetters
    jp SpareDigit
    assert $ <= $7460
    if $ < $7460
        defs $7460-$,0
    endif
    assert $ == $7460
CycleRanks:
    ld a,(ScoreBank)
    inc a
    cp 5
    jr c,.next
    xor a
.next:
    push af
    call SelectBanks
    pop af
    or a
    jp nz,$3205
    jp $30f7
ClockName:
    db 20,"TOTAL    1UP     LAP"
ClockName2:
    db 20,"TOTAL    2UP     LAP"
BestTitle:
    db 10," BEST TIME"
; Mix the refresh register into the unused angle each waiting frame.
; On World older both turns use the active-low bit 0 edge at $1125.
AwaitServe:
    ld a,r
    xor (ix+3)
    rrca
    ld (ix+3),a
    ld hl,$c4c0
    bit 0,(hl)
    jp nz,$0997
    set 0,(hl)
    ld a,3
    call $67ae
    jp DropBall
    assert $ <= $74c6
    if $ < $74c6
        defs $74c6-$,$ff
    endif
; Round 24 in the native tile order. ExpandGrid decodes the copy spans.
Packed24:
    db $00,$df,$01,$02,$02,$02,$9a,$0d,$8b,$26,$8b,$28,$02,$15,$83,$02
    db $89,$0c,$83,$0d,$88,$0e,$15,$86,$01,$86,$0c,$88,$01,$8d,$0d,$85
    db $25,$8a,$1b,$15,$8c,$01,$7f
    assert $ == $74ed
    db $00

    assert $ == $74ee
; A is the record kind from TableDispatch. Preserve it across the
; native heading draw. B is six on entry, otherwise the attract count.
RankHead:
    push af
    ld a,b
    cp 6
    jr z,.entry
    pop af
    or a
    jp z,$a41d
    dec b                 ; replace only the last attract line
    push af
    call $a41d
    pop af
    dec a
    ld hl,TourCaption
    ld de,$e698
    jp nz,RankPrint
    ld hl,ProgressFighters
    ld de,$e518
    call RankPrint
    ld de,$e5dc           ; rows 14 and 16, above the score columns
    jp ProgressRank
.entry:
    call $a41d
    pop af
    or a
    jp SelectTitle
    assert $ <= $7520
    if $ < $7520
        defs $7520-$,0
    endif
    assert $ == $7520

    assert $ == $7520
; A miss in multiball is harmless until DetectDrain reports no balls.
; Keep the cleanup at physical row 23. Higher rows survive a loss.
; The native board draw recounts survivors on the next turn.
RallyDrain:
    call SoloDrain
    ld a,(Mode)
    or a
    ret z
    ld a,($ef62)
    or a
    jp z,DropCost
    ; If the last ball missed a pending refill, prepare this player's
    ; starting grid now. DrawScene selects the earned scene next turn.
    call ClearOwner
    ld a,(hl)
    or a
    jr z,.normal
    ld (hl),0
    call CurrentPhase
    ld (hl),0
    call PlainBricks
    jp ClearPill
.normal:
    call LowerBase
    ld de,LastLowRow
    add hl,de
    ld b,13
    ld de,$ed83
.next:
    ld a,(hl)
    or a
    jr z,.skip
    ld (hl),0
    ld a,(de)
    dec a
    ld (de),a
.skip:
    inc hl
    djnz .next
    jp ClearPill

NewRally:
    ld (FreezeHits),a
    ld (ExtraHits),a
    ld (PendingRows),a
    ld a,r
    ld (DropSeed),a
    ld a,PillInterval
    ld (PillLeft),a
    ld a,SlowSpeed
    ld ($c462),a
    ret
; Repaint on a change in rank or Freeze state.
MeterChanged:
    ld hl,LastMeter
    ld a,(FreezeHits)
    or a
    ld a,(Returns)
    jr z,.key
    or $80
.key:
    ld c,a
    cp (hl)
    ld (hl),a
    ret
; The stock frame timeout must not precede a timed escape.
AutoHatch:
    ld a,(Race)
    or a
    ret nz
    inc a
    ld ($c4ce),a
    ret
; Round 25 in the native tile order. ExpandGrid decodes the copy spans.
Packed25:
    db $00,$b3,$01,$11,$12,$12,$11,$84,$02,$11,$84,$04,$0d,$0e,$0e,$85
    db $03,$0d,$84,$03,$15,$16,$16,$15,$84,$02,$15,$84,$04,$ff,$84,$01
    db $03,$03,$03,$ff,$85,$09,$83,$2e,$ff,$83,$6d,$ff,$83,$1c,$8f,$0d
    db $8b,$83,$92,$0d,$ff,$0d,$0d,$0d,$ff,$90,$0d,$85,$57,$89,$5f,$a7
    db $c3,$7f
    defs $75d7-$,$ff
    assert $ == $75d7
    db $52

    assert $ == $75d8
AmmoNumber:
    call IconBase
    add a,2
    call HudSymbol
StockDigits:
    ld a,d
    call DecimalPair
.low:
    ld a,e
DecimalPair:
    push af
    rrca
    rrca
    rrca
    rrca
    and 15
    call StatTile
    pop af
    and 15
    jp StatTile
    assert $ <= $75f8
    if $ < $75f8
        defs $75f8-$,$ff
    endif
EntryColumns:
    db 17,"   SCORE     NAME"
    assert $ <= $760c
    if $ < $760c
        defs $760c-$,$ff
    endif
    assert $ == $760c
; Return 0=R, 1=F, 2=D or >=3 to wait. A blocked roll consumes no seed.
PillPool:
    call BallCount
    ld c,a
    ld a,(Returns)
    cp SupportMin
    jr nc,.roll
    ; A live brick contact implies at least one ball and a nonzero
    ; rally flag. Only one ball + normal rally (1) returns D (2).
    ld a,(InRally)
    add a,c                ; two balls or waiting for a drop yields >=3
    ret
    defs $761e-$,0
.roll:
    call RollType
    rrca
    rrca
    ld b,a                 ; uniform 0..11
    ld a,c
    cp 3
    ld a,b
    jr c,.thirds
    and 1
    ret
.thirds:
    cp 3
    ret c
    sub 3
    jr .thirds
RestorePower:
    ld a,($c43a)
    ld (PreviousBat),a
    ld hl,NextPower
    ld a,($ed72)
    jp EquipPower
    assert $ == $7643
Packed26:
    db $00,$b5,$01,$ff,$03,$03,$03,$ff,$88,$0c,$8e,$06,$0a,$0a,$0a,$83
    db $20,$86,$19,$0e,$84,$01,$88,$0d,$16,$84,$01,$88,$1a,$00,$1a,$1a
    db $1a,$8e,$3b,$89,$4f,$84,$01,$00,$d3,$01,$7f

    assert $ == $766e
; New top tile, then the cells that just crossed rows 4, 8 and 12.
PaintTop:
    ld e,a
    ld a,(Texture)
    and 3
    add a,e
    ld d,a
    ld a,(NewRow)
    or a
    jr nz,.brick
    ; Do not drag the ceiling's shadow down through an empty row.
    ; Leave the left border and actual bricks alone.
    ld a,c
    cp 26
    ld a,($c66b)
    inc a
    ; INC preserves carry from CP. The left border is column 26.
    jr nc,.ceiling
    inc l
    inc l
    bit 7,(hl)
    jr nz,.keep
    ld (hl),a
.keep:
    dec l
    dec l
.ceiling:
    sub $b8
    jr .top
.brick:
    ld a,c
    and 1
    add a,$68
    ld d,a
    ld a,$c1
.top:
    ld (hl),a
    inc l
    ld (hl),d
    ; Each surviving half crosses 68/69 -> 60/61 -> 64/65 -> 6C/6D.
    ; All backgrounds have bit 7 set. Keep bit 0 (the left/right half)
    ; and update just the changing bit at each boundary. Inlining saves
    ; three calls per column on simultaneous three-ball returns.
    ld d,8
    ld a,l
    add a,d
    ld l,a
    bit 7,(hl)
    jr nz,.green
    res 3,(hl)
.green:
    ld a,l
    add a,d
    ld l,a
    bit 7,(hl)
    jr nz,.yellow
    set 2,(hl)
.yellow:
    ld a,l
    add a,d
    ld l,a
    bit 7,(hl)
    ret nz
    set 3,(hl)
    dec l
    ld (hl),$c9
    inc l
    ret
    assert $ <= $76be
    if $ < $76be
        defs $76be-$,0
    endif
    assert $ == $76be
    db $00,$00 ; 76be
    db $00,$00,$06,$e7,$dd,$79,$06,$e7,$09,$7a,$06,$e7,$67,$7a,$06,$e7 ; 76c0
    db $a3,$7a,$06,$e7,$04,$7b,$06,$e7,$38,$7b,$88,$e4,$81,$7b,$50,$e7 ; 76d0
    db $88,$7b,$af,$32,$00,$ec,$32,$04,$ec,$e7,$26,$d0,$2e,$0c,$cb,$76 ; 76e0
    db $28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21,$98,$7e,$cd,$50,$20 ; 76f0
    db $7e,$e1,$32,$18,$d0,$3a,$00,$ec,$a7,$28,$de,$f5,$e6,$c0,$fe,$40 ; 7700
    db $ca,$c4,$77,$f1,$fe,$87,$20,$08,$3e,$08,$32,$04,$ec,$3a,$00,$ec ; 7710
    db $cb,$7f,$0e,$00,$20,$05,$3d,$28,$02,$0e,$ff,$3a,$00,$ec,$21,$c2 ; 7720
    db $76,$e6,$0f,$3d,$cb,$41,$28,$01,$3d,$cb,$27,$cb,$27,$cd,$56,$20 ; 7730
    db $ed,$53,$02,$ec,$af,$23,$cd,$56,$20,$2a,$02,$ec,$3e,$02,$32,$01 ; 7740
    db $ec,$1a,$47,$13,$1a,$13,$fe,$40,$20,$10,$2a,$02,$ec,$23,$23,$23 ; 7750
    db $23,$22,$02,$ec,$cb,$41,$20,$41,$18,$1e,$cb,$41,$28,$0f,$36,$e3 ; 7760
    db $23,$36,$38,$cd,$03,$21,$10,$dc,$0e,$00,$c3,$2b,$77,$f5,$3a,$04 ; 7770
    db $ec,$77,$23,$f1,$77,$cd,$03,$21,$3a,$01,$ec,$df,$e5,$26,$d0,$2e ; 7780
    db $0c,$cb,$76,$28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21,$98,$7e ; 7790
    db $cd,$50,$20,$7e,$e1,$e1,$32,$18,$d0,$10,$a9,$c3,$e2,$76,$20,$39 ; 77a0
    db $e0,$3a,$a0,$3c,$40,$70,$00,$72,$c0,$73,$80,$75,$40,$77,$00,$79 ; 77b0
    db $c0,$7a,$80,$7c,$f1,$af,$32,$05,$ec,$3e,$01,$32,$06,$ec,$cd,$17 ; 77c0
    db $21,$21,$a0,$e4,$11,$47,$7c,$af,$cd,$b1,$79,$3e,$3c,$df,$cd,$17 ; 77d0
    db $21,$3e,$ff,$3a,$7b,$c4,$cb,$af,$cb,$b7,$32,$7b,$c4,$21,$0c,$e4 ; 77e0
    db $af,$cd,$98,$79,$21,$e4,$e3,$11,$4f,$7c,$af,$cd,$b1,$79,$21,$2e ; 77f0
    db $e3,$11,$69,$7c,$af,$cd,$b1,$79,$3e,$96,$df,$cd,$17,$21,$3e,$ff ; 7800
    db $21,$24,$e4,$3e,$01,$cd,$98,$79,$21,$10,$e6,$11,$72,$7c,$af,$cd ; 7810
    db $b1,$79,$21,$5a,$e4,$11,$97,$7c,$af,$cd,$b1,$79,$3e,$96,$df,$cd ; 7820
    db $17,$21,$3e,$ff,$21,$4c,$e1,$3e,$02,$cd,$98,$79,$21,$26,$e7,$11 ; 7830
    db $a0,$7c,$af,$cd,$b1,$79,$21,$6c,$e5,$11,$b5,$7c,$af,$cd,$b1,$79 ; 7840
    db $3e,$96,$df,$cd,$17,$21,$3e,$ff,$3a,$7b,$c4,$cb,$ef,$32,$7b,$c4 ; 7850
    db $21,$64,$e1,$3e,$03,$cd,$98,$79,$21,$12,$e7,$11,$bc,$7c,$af,$cd ; 7860
    db $b1,$79,$21,$1a,$e6,$11,$cd,$7c,$af,$cd,$b1,$79,$3e,$96,$df,$cd ; 7870
    db $17,$21,$3e,$ff,$21,$4c,$e1,$3e,$04,$cd,$98,$79,$21,$0c,$e7,$11 ; 7880
    db $d7,$7c,$af,$cd,$b1,$79,$21,$d6,$e6,$11,$e6,$7c,$af,$cd,$b1,$79 ; 7890
    db $3e,$32,$df,$21,$24,$e4,$3e,$05,$cd,$98,$79,$21,$a8,$e2,$11,$ee ; 78a0
    db $7c,$af,$cd,$b1,$79,$21,$32,$e3,$11,$fc,$7c,$af,$cd,$b1,$79,$3e ; 78b0
    db $64,$df,$cd,$17,$21,$3e,$ff,$21,$0c,$e4,$3e,$06,$cd,$98,$79,$21 ; 78c0
    db $8a,$e2,$11,$07,$7d,$af,$cd,$b1,$79,$21,$56,$e2,$11,$18,$7d,$af ; 78d0
    db $cd,$b1,$79,$3e,$32,$df,$21,$64,$e1,$3e,$07,$cd,$98,$79,$21,$28 ; 78e0
    db $e7,$11,$1f,$7d,$af,$cd,$b1,$79,$21,$32,$e7,$11,$31,$7d,$af,$cd ; 78f0
    db $b1,$79,$3e,$64,$df,$cd,$17,$21,$3e,$ff,$21,$4c,$e1,$3e,$09,$cd ; 7900
    db $98,$79,$21,$0c,$e7,$11,$57,$7d,$af,$cd,$b1,$79,$21,$16,$e7,$11 ; 7910
    db $6b,$7d,$af,$cd,$b1,$79,$3e,$32,$df,$21,$24,$e4,$3e,$08,$cd,$98 ; 7920
    db $79,$21,$28,$e3,$11,$3a,$7d,$af,$cd,$b1,$79,$21,$b2,$e2,$11,$4f ; 7930
    db $7d,$af,$cd,$b1,$79,$3e,$64,$df,$cd,$17,$21,$3e,$ff,$21,$0c,$e4 ; 7940
    db $3e,$0a,$cd,$98,$79,$21,$a6,$e4,$11,$77,$7d,$af,$cd,$b1,$79,$21 ; 7950
    db $6c,$e3,$11,$88,$7d,$af,$cd,$b1,$79,$3e,$c8,$df,$cd,$17,$21,$3a ; 7960
    db $7b,$c4,$cb,$af,$32,$7b,$c4,$21,$32,$e5,$11,$90,$7d,$af,$cd,$b1 ; 7970
    db $79,$21,$f8,$e5,$11,$9c,$7d,$af,$cd,$b1,$79,$3e,$fa,$df,$cd,$17 ; 7980
    db $21,$af,$32,$00,$ec,$c3,$e2,$76,$e5,$e6,$0f,$cb,$27,$21,$ae,$77 ; 7990
    db $cd,$56,$20,$e1,$01,$07,$08,$eb,$cd,$d1,$20,$3e,$b8,$cd,$55,$22 ; 79a0
    db $c9,$32,$04,$ec,$1a,$47,$13,$22,$02,$ec,$1a,$13,$fe,$40,$20,$0c ; 79b0
    db $2a,$02,$ec,$23,$23,$23,$23,$22,$02,$ec,$18,$0b,$f5,$3a,$04,$ec ; 79c0
    db $77,$23,$f1,$77,$cd,$03,$21,$3e,$02,$df,$10,$de,$c9,$2b,$54,$48 ; 79d0
    db $45,$20,$45,$52,$41,$20,$41,$4e,$44,$20,$54,$49,$4d,$45,$20,$4f ; 79e0
    db $46,$20,$40,$54,$48,$49,$53,$20,$53,$54,$4f,$52,$59,$20,$49,$53 ; 79f0
    db $20,$55,$4e,$4b,$4e,$4f,$57,$4e,$2e,$5d,$41,$46,$54,$45,$52,$20 ; 7a00
    db $54,$48,$45,$20,$4d,$4f,$54,$48,$45,$52,$53,$48,$49,$50,$20,$40 ; 7a10
    db $22,$41,$52,$4b,$41,$4e,$4f,$49,$44,$22,$20,$57,$41,$53,$20,$44 ; 7a20
    db $45,$53,$54,$52,$4f,$59,$45,$44,$2c,$20,$40,$41,$20,$53,$50,$41 ; 7a30
    db $43,$45,$43,$52,$41,$46,$54,$20,$22,$56,$41,$55,$53,$22,$20,$40 ; 7a40
    db $53,$43,$52,$41,$4d,$42,$4c,$45,$44,$20,$41,$57,$41,$59,$20,$46 ; 7a50
    db $52,$4f,$4d,$20,$49,$54,$2e,$3b,$42,$55,$54,$20,$4f,$4e,$4c,$59 ; 7a60
    db $20,$54,$4f,$20,$42,$45,$20,$40,$54,$52,$41,$50,$50,$45,$44,$20 ; 7a70
    db $49,$4e,$20,$53,$50,$41,$43,$45,$20,$57,$41,$52,$50,$45,$44,$20 ; 7a80
    db $40,$42,$59,$20,$53,$4f,$4d,$45,$4f,$4e,$45,$2e,$2e,$2e,$2e,$2e ; 7a90
    db $2e,$2e,$2e,$60,$44,$49,$4d,$45,$4e,$53,$49,$4f,$4e,$2d,$43,$4f ; 7aa0
    db $4e,$54,$52,$4f,$4c,$4c,$49,$4e,$47,$20,$46,$4f,$52,$54,$20,$40 ; 7ab0
    db $22,$44,$4f,$48,$22,$20,$48,$41,$53,$20,$4e,$4f,$57,$20,$42,$45 ; 7ac0
    db $45,$4e,$20,$40,$44,$45,$4d,$4f,$4c,$49,$53,$48,$45,$44,$2c,$20 ; 7ad0
    db $41,$4e,$44,$20,$54,$49,$4d,$45,$20,$40,$53,$54,$41,$52,$54,$45 ; 7ae0
    db $44,$20,$46,$4c,$4f,$57,$49,$4e,$47,$20,$52,$45,$56,$45,$52,$53 ; 7af0
    db $45,$4c,$59,$2e,$33,$22,$56,$41,$55,$53,$22,$20,$4d,$41,$4e,$41 ; 7b00
    db $47,$45,$44,$20,$54,$4f,$20,$45,$53,$43,$41,$50,$45,$20,$40,$46 ; 7b10
    db $52,$4f,$4d,$20,$54,$48,$45,$20,$44,$49,$53,$54,$4f,$52,$54,$45 ; 7b20
    db $44,$20,$53,$50,$41,$43,$45,$2e,$48,$42,$55,$54,$20,$54,$48,$45 ; 7b30
    db $20,$52,$45,$41,$4c,$20,$56,$4f,$59,$41,$47,$45,$20,$4f,$46,$20 ; 7b40
    db $40,$22,$41,$52,$4b,$41,$4e,$4f,$49,$44,$22,$20,$49,$4e,$20,$54 ; 7b50
    db $48,$45,$20,$47,$41,$4c,$41,$58,$59,$20,$40,$48,$41,$53,$20,$4f ; 7b60
    db $4e,$4c,$59,$20,$53,$54,$41,$52,$54,$45,$44,$2e,$2e,$2e,$2e,$2e ; 7b70
    db $2e,$06,$4e,$4f,$54,$49,$43,$45,$be,$54,$48,$49,$53,$20,$47,$41 ; 7b80
    db $4d,$45,$20,$49,$53,$20,$46,$4f,$52,$20,$55,$53,$45,$20,$49,$4e ; 7b90
    db $20,$40,$4a,$41,$50,$41,$4e,$20,$4f,$4e,$4c,$59,$2e,$40,$53,$41 ; 7ba0
    db $4c,$45,$53,$2c,$20,$45,$58,$50,$4f,$52,$54,$2c,$20,$4f,$52,$20 ; 7bb0
    db $4f,$50,$45,$52,$41,$54,$49,$4f,$4e,$40,$4f,$55,$54,$53,$49,$44 ; 7bc0
    db $45,$20,$54,$48,$49,$53,$20,$54,$45,$52,$52,$49,$54,$4f,$52,$59 ; 7bd0
    db $20,$40,$4d,$41,$59,$20,$56,$49,$4f,$4c,$41,$54,$45,$20,$49,$4e ; 7be0
    db $54,$45,$52,$4e,$41,$54,$49,$4f,$4e,$41,$4c,$40,$43,$4f,$50,$59 ; 7bf0
    db $52,$49,$47,$48,$54,$20,$41,$4e,$44,$20,$54,$52,$41,$44,$45,$4d ; 7c00
    db $41,$52,$4b,$40,$4c,$41,$57,$53,$20,$41,$4e,$44,$20,$54,$48,$45 ; 7c10
    db $20,$56,$49,$4f,$4c,$41,$54,$4f,$52,$20,$40,$53,$55,$42,$4a,$45 ; 7c20
    db $43,$54,$20,$54,$4f,$20,$53,$45,$56,$45,$52,$45,$20,$50,$45,$4e ; 7c30
    db $41,$4c,$54,$49,$45,$53,$2e,$07,$43,$52,$45,$44,$49,$54,$53,$19 ; 7c40
    db $44,$49,$52,$45,$43,$54,$45,$44,$20,$26,$20,$40,$50,$52,$4f,$47 ; 7c50
    db $52,$41,$4d,$4d,$45,$44,$20,$42,$59,$08,$59,$2e,$53,$41,$53,$41 ; 7c60
    db $42,$45,$24,$44,$49,$52,$45,$43,$54,$45,$52,$20,$4f,$46,$20,$48 ; 7c70
    db $41,$52,$44,$57,$41,$52,$45,$20,$26,$40,$43,$4f,$2d,$50,$52,$4f ; 7c80
    db $47,$52,$41,$4d,$4d,$45,$52,$08,$54,$2e,$53,$41,$4e,$41,$44,$41 ; 7c90
    db $14,$41,$53,$53,$49,$53,$54,$41,$4e,$54,$20,$50,$52,$4f,$47,$52 ; 7ca0
    db $41,$4d,$4d,$45,$52,$06,$54,$4f,$52,$55,$2e,$54,$10,$47,$52,$41 ; 7cb0
    db $50,$48,$49,$43,$20,$44,$45,$53,$49,$47,$4e,$45,$52,$09,$4f,$4e ; 7cc0
    db $49,$4a,$55,$53,$54,$2e,$48,$0e,$53,$4f,$55,$4e,$44,$40,$43,$4f ; 7cd0
    db $4d,$50,$4f,$53,$45,$52,$07,$48,$2e,$4f,$47,$55,$52,$41,$0d,$53 ; 7ce0
    db $4f,$55,$4e,$44,$40,$45,$46,$46,$45,$43,$54,$53,$0a,$54,$2e,$4b ; 7cf0
    db $49,$4d,$49,$4a,$49,$4d,$41,$10,$50,$41,$54,$54,$45,$52,$4e,$40 ; 7d00
    db $44,$45,$53,$49,$47,$4e,$45,$52,$06,$41,$2e,$49,$57,$41,$49,$11 ; 7d10
    db $53,$4f,$46,$54,$57,$41,$52,$45,$40,$41,$4e,$41,$4c,$59,$5a,$45 ; 7d20
    db $52,$08,$48,$49,$44,$45,$47,$4f,$4e,$53,$14,$50,$55,$42,$4c,$49 ; 7d30
    db $43,$49,$54,$59,$40,$53,$55,$50,$45,$52,$56,$49,$53,$4f,$52,$07 ; 7d40
    db $56,$41,$52,$49,$53,$2e,$49,$13,$4d,$45,$43,$48,$41,$4e,$49,$43 ; 7d50
    db $41,$4c,$40,$45,$4e,$47,$49,$4e,$45,$45,$52,$0b,$48,$2e,$59,$41 ; 7d60
    db $4d,$41,$47,$55,$43,$48,$49,$10,$47,$41,$4d,$45,$20,$44,$45,$53 ; 7d70
    db $49,$47,$4e,$45,$44,$20,$42,$59,$07,$41,$4b,$49,$52,$41,$2e,$46 ; 7d80
    db $0b,$50,$52,$4f,$44,$55,$43,$45,$44,$20,$42,$59,$11,$54,$41,$49 ; 7d90
    db $54,$4f,$20,$43,$4f,$52,$50,$4f,$52,$41,$54,$49,$4f,$4e,$00,$00 ; 7da0
    assert $ == $7db0
; Choice survives game over. Only a paid start leaves this loop.
ShowMenu:
    ld a,1
    ld ($c4c4),a
Changed:
    ld a,12
    ld (DialDelay),a
    xor a
    ld (LastStart),a
    call ClearLanding
    call Heading
    ld de,TurnDial
    ld hl,$e6fa
    ld a,3
    call DrawText
    call PlayerHint
    call MenuScores
    call ResetTip
    jp ModeLabels
MenuInput:
    call PlayerHint
    call RevealTip
    ld a,($c47c)
    ld b,a
    ld hl,DialDelay
    ld a,(hl)
    or a
    jr z,.free
    dec (hl)
.remember:
    ld a,b
    ld (PrevDial),a
    ret
.free:
    ; Signed modular travel from a stable baseline, including dial wrap.
    ld a,(PrevDial)
    sub b
    ld c,a
    add a,DialStep-1
    cp DialStep*2-1
    ret c
    ld hl,Choice
    bit 7,c
    jr z,.left
    ld a,(hl)
    cp 4
    jr z,.remember
    inc (hl)
    jr Changed
.left:
    ld a,(hl)
    or a
    jr z,.remember
    dec (hl)
    jr Changed
SaveLimit:
    ld hl,ExtraHits
    ld a,b
    cp (hl)
    ret nc
    ld (hl),a
    ret
    defs $7e1b-$,$ff
; Match the Progressive serve limits. Initialize the displayed and
; previous contact positions together, independent of the Vaus.
DropBall:
    ld a,(ix+3)
    cp 32
    jr nc,.left
    ld a,32
.left:
    cp 225
    jr c,.right
    ld a,224
.right:
    ld h,a
    ld l,128
    ld ($c4a5),hl
    ld ($c446),hl
    jp ServeAngle
    assert $ <= $7e36
    if $ < $7e36
        defs $7e36-$,0
    endif
    dw SUM7
    assert $ == $7e38

    assert $ == $7e38
; Both native laser slots pass this gate only when idle. Keep the
; last volleys moving until their impact animations have ended.
LaserGate:
    ld a,(Race)
    or a
    jr z,.armed
    ld a,(Shots)
    or a
    ret z
.armed:
    ld a,($c465)
    jp $5167
LaserService:
    ; Fire must release the parked serve before a carried laser can
    ; consume a button edge or break a brick with the lap clock stopped.
    assert Timing == Race+1
    ld hl,(Race)
    ld a,l
    or a
    jr z,.fall
    ld a,h
    or a
    ret z
    ld a,($c659)
    dec a
    jr nz,.fall
    ld a,(Shots)
    ld hl,$c665
    or (hl)
    inc hl
    inc hl
    or (hl)
    jr nz,.fall
    ld ($c463),a
    ld hl,$c659
    ld (hl),a
    dec l
    bit 7,(hl)
    jr nz,.fall
    ld (hl),a
.fall:
    jp $512c

; The first rebound after a last hit replaces a normal return, even
; during Freeze. Other balls arriving in that frame cannot advance it.
BoardReturn:
    call ClearOwner
    ld a,(hl)
    or a
    jp z,CountReturn
    ld (hl),2
    ret
    assert $ <= $7e81
    if $ < $7e81
        defs $7e81-$,$ff
    endif
; Round 27 in the native tile order. ExpandGrid decodes the copy spans.
Packed27:
    db $00,$90,$01,$fe,$11,$03,$8c,$01,$1e,$1d,$8a,$01,$1e,$8d,$1a,$9a
    db $34,$12,$8c,$01,$8d,$4e,$7f
    assert $ == $7e98
    db $18,$c7,$00,$1b,$c6,$00,$1b,$c7

    db $00,$10,$15,$02,$b6,$00,$14,$02,$ae,$ff,$bf,$04,$cb,$00,$1a,$24 ; 7ea0
    db $02,$3c,$10,$b7,$00,$17,$02,$16,$02,$03,$02,$fd,$c6,$00,$10,$b7 ; 7eb0
    db $00,$17,$02,$16,$02,$03,$02,$fd,$80,$01,$02,$fd,$2f,$fb,$15,$02 ; 7ec0
    db $b6,$00,$14,$02,$97,$47,$cb,$00,$17,$c7,$00,$19,$01,$02,$fd,$2f ; 7ed0
    db $fb,$15,$02,$b6,$00,$14,$02,$4d,$27,$0a,$c7,$00,$17,$cb,$00,$10 ; 7ee0
    db $97,$c7,$00,$16,$01,$02,$fd,$2f,$fb,$15,$02,$b6,$00,$14,$02,$c7 ; 7ef0
    db $00,$1a,$01,$02,$fd,$2f,$fb,$15,$a6,$ff,$b7,$02,$a6,$fc,$b7,$06 ; 7f00
    db $a6,$00,$b7,$05,$ae,$80,$3f,$10,$f6,$cb,$00,$10,$c7,$00,$10,$5c ; 7f10
    db $26,$f6,$a6,$ff,$b7,$04,$c6,$00,$10,$b7,$00,$17,$02,$16,$02,$03 ; 7f20
    db $02,$fd,$ae,$13,$7f,$a6,$c0,$e7,$01,$3f,$11,$3f,$12,$3f,$15,$3f ; 7f30
    db $16,$3f,$17,$12,$11,$9a,$02,$11,$fd,$9b,$a6,$ff,$b7,$04,$a6,$55 ; 7f40
    db $b7,$00,$17,$02,$16,$02,$03,$02,$fd,$4f,$b7,$00,$17,$02,$16,$02 ; 7f50
    db $03,$02,$fd,$9a,$21,$fe,$20,$fc,$01,$02,$fd,$2f,$fb,$15,$02,$b6 ; 7f60
    db $00,$14,$02,$97,$a6,$ff,$b7,$04,$c6,$00,$16,$ca,$00,$17,$27,$08 ; 7f70
    db $c6,$00,$18,$c7,$00,$19,$20,$0a,$02,$03,$02,$fd,$c6,$00,$10,$a4 ; 7f80
    db $0f,$97,$d6,$03,$5d,$b7,$00,$17 ; 7f90
    assert $ == $7f98
; The native lower-bound test at 5AB7 excludes E0C6 itself. That
; address is the right half of the top-right brick. Only include the
; endpoint for Breakanoid's two foreground writes, never its shadows.
EraseBounds:
    ld a,(Mode)
    or a
    jp z,$5ab7
    ld a,h
    cp $e0
    jp nz,$5ab7
    ld a,l
    cp $c6
    ret
    defs $7fab-$,$ff
TextureStage:
    ld a,(Mode)
    or a
    ld a,($ed72)
    ret z
    ld a,(Scene)
    ret
ErasePattern:
    add a,d
    and 3
    ld d,a
    jp $5b40
    assert $ <= $7fbf
    if $ < $7fbf
        defs $7fbf-$,$ff
    endif
    assert $ == $7fbf

    assert $ == $7fbf
; Enter after the stock catch has cleared the previous shots, updated
; C659 and removed the sprites. Paddle type and multiball are independent.
PickupPolicy:
    ld b,a
    ld a,(Race)
    or a
    ld a,b
    jr nz,.speed
    dec a
    sla a
    jp $53d6
.speed:
    ; Speed ranks by time. Skip the native 100-point pickup award.
    xor a
    ld ($c454),a         ; release held balls when switching powers
    ld ($c460),a
    ld a,($c659)
    ld ($c463),a
    dec a
    ret nz
    call AddVolleys
    call RefreshAmmo
    jp $53e4
ProgressRank:
    ld hl,ProgressTitle
    call RankPrint        ; HL now points to PROGRESSIVE, C keeps its color
    ld d,$e5              ; center 11 letters at column 9
    jp ProgressSecondLine
    assert $ == $7ff0

; Held balls follow the dial from their own X, including after a
; slot move. The native launch offset is shared by all three balls.
TrackPaddle:
    ld a,(Race)
    or a
    jr z,.update
    ld a,($c43a)
    ld (PreviousBat),a
.update:
    jp UpdatePaddle
    defs $8001-$,$ff
HeldOffset:
    ld a,(Race)
    or a
    jr z,.native
    ld a,($c659)
    cp 3
    jr nz,.native
    ld a,(PreviousBat)
    inc hl
    sub (hl)
    dec hl
    ret
.native:
    ld a,($c47a)
    ret
; L credits ten paired volleys in packed decimal, independently of AddStock.
AddVolleys:
    ld bc,$0010
    jp ChangeStock
    assert $ <= $801f
    if $ < $801f
        defs $801f-$,0
    endif
; Round 28 in the native tile order. ExpandGrid decodes the copy spans.
Packed28:
    db $00,$a6,$01,$15,$86,$01,$16,$86,$08,$ff,$83,$01,$19,$ff,$19,$84
    db $07,$83,$0d,$89,$43,$84,$0d,$19,$87,$51,$19,$ff,$16,$83,$0d,$1a
    db $85,$5f,$1a,$19,$84,$27,$1a,$1a,$84,$0e,$83,$06,$ff,$15,$00,$85
    db $0e,$87,$0c,$00,$85,$0e,$19,$84,$18,$85,$8d,$16,$ff,$1a,$19,$87
    db $0c,$85,$1c,$83,$3d,$8a,$87,$1a,$15,$8c,$95,$00,$ac,$01,$7f
ResetTip:
    push af
    ld hl,Tips
    add a,a
    call $2056
    ld (TipPos),de
    ld hl,$e6b1
    ld (TipDest),hl
    pop af
    ret
    db $cd,$17,$21,$cd,$d0,$21,$21,$7d,$c4,$11,$7e,$c4,$01,$40

    db $00,$36,$00,$ed,$b0,$3e,$00,$32,$d5,$c4,$3a,$11,$ec,$a7,$20,$10 ; 8090
    db $2a,$88,$ed,$e5,$d1,$13,$01,$ea,$00,$3e,$01,$77,$ed,$b0,$18,$0f ; 80a0
    db $21,$12,$ec,$ed,$5b,$88,$ed,$06,$ea,$7e,$12,$23,$13,$10,$fa,$e7 ; 80b0
    db $fd,$21,$0a,$ec,$fd,$36,$00,$00,$06,$ea,$af,$f5,$c5,$cd,$40,$84 ; 80c0
    db $c1,$f1,$3c,$10,$f6,$21,$02,$e6,$11,$4d,$86,$af,$cd,$f1,$21,$21 ; 80d0
    db $2a,$e7,$11,$61,$86,$af,$cd,$f1,$21,$21,$2e,$e7,$11,$79,$86,$af ; 80e0
    db $cd,$f1,$21,$21,$32,$e7,$11,$8f,$86,$af,$cd,$f1,$21,$21,$36,$e7 ; 80f0
    db $11,$a5,$86,$af,$cd,$f1,$21,$21,$3a,$e7,$11,$c0,$86,$af,$cd,$f1 ; 8100
    db $21,$21,$3e,$e7,$11,$d6,$86,$af,$cd,$f1,$21,$3a,$7b,$c4,$cb,$97 ; 8110
    db $32,$08,$d0,$3a,$7c,$c4,$cb,$3f,$cb,$3f,$cb,$3f,$cb,$3f,$32,$07 ; 8120
    db $ec,$3e,$00,$32,$09,$ec,$32,$0d,$ec,$3e,$01,$32,$0c,$ec,$e7,$3a ; 8130
    db $0c,$d0,$cb,$57,$20,$1a,$cd,$17,$21,$21,$12,$ec,$ed,$5b,$88,$ed ; 8140
    db $06,$ea,$1a,$77,$13,$23,$10,$fa,$3e,$ff,$32,$11,$ec,$3e,$00,$d7 ; 8150
    db $cd,$ed,$82,$3a,$07,$ec,$47,$4f,$3a,$7c,$c4,$cb,$3f,$cb,$3f,$cb ; 8160
    db $3f,$cb,$3f,$b8,$ca,$0c,$82,$32,$07,$ec,$30,$48,$f5,$c5,$cd,$78 ; 8170
    db $83,$c1,$f1,$90,$2f,$3c,$e6,$0f,$cb,$5f,$20,$30,$47,$3a,$09,$ec ; 8180
    db $3d,$fe,$ff,$20,$02,$3e,$ea,$32,$09,$ec,$c5,$cd,$3f,$83,$c1,$3e ; 8190
    db $01,$df,$3a,$09,$ec,$fe,$ea,$28,$07,$c5,$cd,$40,$84,$c1,$18,$05 ; 81a0
    db $c5,$cd,$a9,$83,$c1,$10,$d9,$cd,$be,$83,$18,$50,$3a,$07,$ec,$91 ; 81b0
    db $e6,$0f,$18,$0e,$f5,$c5,$cd,$78,$83,$c1,$f1,$90,$e6,$0f,$cb,$5f ; 81c0
    db $20,$30,$47,$3a,$09,$ec,$3c,$fe,$eb,$20,$02,$3e,$00,$32,$09,$ec ; 81d0
    db $c5,$cd,$3f,$83,$c1,$3e,$01,$df,$3a,$09,$ec,$fe,$ea,$28,$07,$c5 ; 81e0
    db $cd,$40,$84,$c1,$18,$05,$c5,$cd,$a9,$83,$c1,$10,$d6,$cd,$be,$83 ; 81f0
    db $18,$0a,$3a,$07,$ec,$91,$2f,$3c,$e6,$0f,$18,$80,$3a,$0c,$d0,$cb ; 8200
    db $47,$20,$3c,$3a,$0d,$ec,$cb,$47,$20,$3d,$cb,$c7,$32,$0d,$ec,$3a ; 8210
    db $09,$ec,$fe,$ea,$28,$17,$3a,$0c,$ec,$3c,$32,$0c,$ec,$fe,$14,$20 ; 8220
    db $05,$3e,$00,$32,$0c,$ec,$21,$24,$86,$cd,$a8,$3d,$e9,$3a,$72,$ed ; 8230
    db $3c,$fe,$21,$20,$02,$3e,$00,$32,$72,$ed,$cd,$a9,$83,$18,$08,$3a ; 8240
    db $0d,$ec,$e6,$fe,$32,$0d,$ec,$3a,$0c,$d0,$cb,$4f,$20,$3c,$3a,$0d ; 8250
    db $ec,$cb,$4f,$20,$3d,$cb,$cf,$32,$0d,$ec,$3a,$09,$ec,$fe,$ea,$28 ; 8260
    db $17,$3a,$0c,$ec,$3d,$32,$0c,$ec,$fe,$ff,$20,$05,$3e,$13,$32,$0c ; 8270
    db $ec,$21,$24,$86,$cd,$a8,$3d,$e9,$3a,$72,$ed,$3d,$fe,$ff,$20,$02 ; 8280
    db $3e,$20,$32,$72,$ed,$cd,$a9,$83,$18,$08,$3a,$0d,$ec,$e6,$fd,$32 ; 8290
    db $0d,$ec,$3a,$10,$d0,$cb,$47,$c2,$e2,$82,$3a,$0d,$ec,$cb,$57,$c2 ; 82a0
    db $3e,$81,$cb,$d7,$32,$0d,$ec,$cd,$78,$83,$cd,$d2,$84,$46,$3a,$09 ; 82b0
    db $ec,$3c,$fe,$ea,$28,$16,$fe,$eb,$20,$02,$3e,$00,$f5,$c5,$cd,$be ; 82c0
    db $83,$c1,$f1,$f5,$2a,$88,$ed,$cd,$50,$20,$70,$f1,$32,$09,$ec,$c3 ; 82d0
    db $3e,$81,$3a,$0d,$ec,$e6,$fb,$32,$0d,$ec,$c3,$3e,$81,$3a,$08,$ec ; 82e0
    db $3c,$32,$08,$ec,$e6,$0f,$c0,$3a,$08,$ec,$cb,$7f,$28,$41,$af,$32 ; 82f0
    db $08,$ec,$3a,$09,$ec,$fe,$ea,$ca,$a9,$83,$fd,$21,$0a,$ec,$3a,$09 ; 8300
    db $ec,$cd,$40,$84,$cd,$be,$83,$c9,$11,$10,$86,$21,$f0,$0a,$cd,$d1 ; 8310
    db $20,$1a,$85,$6f,$30,$01,$24,$13,$1a,$b4,$67,$eb,$3a,$09,$ec,$d5 ; 8320
    db $cd,$ca,$5a,$d1,$72,$23,$73,$13,$cd,$03,$21,$72,$23,$73,$c9,$af ; 8330
    db $cb,$ff,$32,$08,$ec,$3a,$09,$ec,$fe,$ea,$28,$22,$cd,$d2,$84,$7e ; 8340
    db $a7,$20,$05,$cd,$18,$83,$18,$0c,$3a,$09,$ec,$cd,$ca,$5a,$11,$4c ; 8350
    db $86,$cd,$1c,$22,$11,$e8,$86,$21,$7a,$e3,$cd,$1c,$22,$c9,$21,$7e ; 8360
    db $e3,$11,$4c,$86,$cd,$1c,$22,$c9,$3a,$09,$ec,$fe,$ea,$28,$2a,$2a ; 8370
    db $88,$ed,$cd,$50,$20,$7e,$a7,$28,$0f,$fd,$21,$0a,$ec,$3a,$09,$ec ; 8380
    db $cd,$40,$84,$af,$32,$08,$ec,$c9,$3a,$09,$ec,$cd,$ca,$5a,$11,$4c ; 8390
    db $86,$cd,$1c,$22,$af,$32,$08,$ec,$c9,$3a,$72,$ed,$3c,$11,$0e,$ec ; 83a0
    db $cd,$a2,$84,$21,$7e,$e3,$11,$0e,$ec,$af,$cd,$f1,$21,$c9,$cd,$d2 ; 83b0
    db $84,$7e,$e6,$e3,$21,$2e,$84,$11,$34,$84,$be,$28,$05,$23,$13,$13 ; 83c0
    db $18,$f8,$eb,$5e,$23,$56,$eb,$e9,$11,$e8,$86,$cd,$dc,$84,$af,$32 ; 83d0
    db $0c,$ec,$c9,$11,$f1,$86,$cd,$dc,$84,$cd,$d2,$84,$7e,$cb,$3f,$cb ; 83e0
    db $3f,$3c,$32,$0c,$ec,$c9,$11,$fa,$86,$cd,$dc,$84,$cd,$d2,$84,$7e ; 83f0
    db $cb,$3f,$cb,$3f,$c6,$09,$32,$0c,$ec,$c9,$11,$0c,$87,$cd,$dc,$84 ; 8400
    db $3e,$12,$32,$0c,$ec,$c9,$11,$03,$87,$cd,$dc,$84,$3e,$11,$32,$0c ; 8410
    db $ec,$c9,$11,$15,$87,$cd,$dc,$84,$3e,$13,$32,$0c,$ec,$c9,$00,$01 ; 8420
    db $02,$03,$e3,$e2,$d8,$83,$e3,$83,$f6,$83,$0a,$84,$16,$84,$22,$84 ; 8430
    db $f5,$ed,$5b,$88,$ed,$cd,$4a,$20,$1a,$a7,$28,$4b,$fe,$ff,$28,$03 ; 8440
    db $fd,$34,$00,$e6,$03,$28,$3e,$fe,$03,$20,$0d,$1a,$11,$20,$86,$fe ; 8450
    db $ff,$20,$10,$11,$22,$86,$18,$0b,$1a,$cb,$3f,$e6,$0e,$11,$10,$86 ; 8460
    db $cd,$4a,$20,$21,$f0,$0a,$cd,$d1,$20,$1a,$85,$6f,$30,$01,$24,$13 ; 8470
    db $1a,$b4,$67,$eb,$f1,$f5,$d5,$cd,$ca,$5a,$d1,$72,$23,$73,$13,$cd ; 8480
    db $03,$21,$72,$23,$73,$f1,$c9,$f1,$cd,$ca,$5a,$11,$4c,$86,$cd,$1c ; 8490
    db $22,$c9,$06,$00,$fe,$0a,$38,$05,$04,$d6,$0a,$18,$f7,$cb,$20,$cb ; 84a0
    db $20,$cb,$20,$cb,$20,$80,$f5,$3e,$02,$12,$f1,$f5,$e6,$f0,$cb,$3f ; 84b0
    db $cb,$3f,$cb,$3f,$cb,$3f,$c6,$30,$13,$12,$f1,$e6,$0f,$c6,$30,$13 ; 84c0
    db $12,$c9,$3a,$09,$ec,$2a,$88,$ed,$cd,$50,$20,$c9,$21,$7a,$e3,$af ; 84d0
    db $cd,$f1,$21,$c9,$cd,$d2,$84,$3e,$00,$77,$11,$e8,$86,$cd,$dc,$84 ; 84e0
    db $c3,$a2,$82,$cd,$d2,$84,$3e,$01,$77,$11,$f1,$86,$cd,$dc,$84,$c3 ; 84f0
    db $a2,$82,$cd,$d2,$84,$3e,$05,$77,$11,$f1,$86,$cd,$dc,$84,$c3,$a2 ; 8500
    db $82,$cd,$d2,$84,$3e,$09,$77,$11,$f1,$86,$cd,$dc,$84,$c3,$a2,$82 ; 8510
    db $cd,$d2,$84,$3e,$0d,$77,$11,$f1,$86,$cd,$dc,$84,$c3,$a2,$82,$cd ; 8520
    db $d2,$84,$3e,$11,$77,$11,$f1,$86,$cd,$dc,$84,$c3,$a2,$82,$cd,$d2 ; 8530
    db $84,$3e,$15,$77,$11,$f1,$86,$cd,$dc,$84,$c3,$a2,$82,$cd,$d2,$84 ; 8540
    db $3e,$19,$77,$11,$f1,$86,$cd,$dc,$84,$c3,$a2,$82,$cd,$d2,$84,$3e ; 8550
    db $1d,$77,$11,$f1,$86,$cd,$dc,$84,$c3,$a2,$82,$cd,$d2,$84,$3e,$02 ; 8560
    db $77,$11,$fa,$86,$cd,$dc,$84,$c3,$a2,$82,$cd,$d2,$84,$3e,$06,$77 ; 8570
    db $11,$fa,$86,$cd,$dc,$84,$c3,$a2,$82,$cd,$d2,$84,$3e,$0a,$77,$11 ; 8580
    db $fa,$86,$cd,$dc,$84,$c3,$a2,$82,$cd,$d2,$84,$3e,$0e,$77,$11,$fa ; 8590
    db $86,$cd,$dc,$84,$c3,$a2,$82,$cd,$d2,$84,$3e,$12,$77,$11,$fa,$86 ; 85a0
    db $cd,$dc,$84,$c3,$a2,$82,$cd,$d2,$84,$3e,$16,$77,$11,$fa,$86,$cd ; 85b0
    db $dc,$84,$c3,$a2,$82,$cd,$d2,$84,$3e,$1a,$77,$11,$fa,$86,$cd,$dc ; 85c0
    db $84,$c3,$a2,$82,$cd,$d2,$84,$3e,$1e,$77,$11,$fa,$86,$cd,$dc,$84 ; 85d0
    db $c3,$a2,$82,$cd,$d2,$84,$3e,$ff,$77,$11,$03,$87,$cd,$dc,$84,$c3 ; 85e0
    db $a2,$82,$cd,$d2,$84,$3e,$03,$77,$11,$0c,$87,$cd,$dc,$84,$c3,$a2 ; 85f0
    db $82,$cd,$d2,$84,$3e,$e2,$77,$11,$15,$87,$cd,$dc,$84,$c3,$a2,$82 ; 8600
    db $00,$c0,$02,$c0,$04,$c0,$06,$c0,$08,$c0,$0a,$c0,$0c,$c8,$0e,$c8 ; 8610
    db $10,$c8,$10,$d8,$e4,$84,$f3,$84,$02,$85,$11,$85,$20,$85,$2f,$85 ; 8620
    db $3e,$85,$4d,$85,$5c,$85,$6b,$85,$7a,$85,$89,$85,$98,$85,$a7,$85 ; 8630
    db $b6,$85,$c5,$85,$d4,$85,$e3,$85,$f2,$85,$01,$86,$02,$13,$43,$41 ; 8640
    db $4e,$20,$59,$4f,$55,$20,$44,$4f,$20,$42,$45,$54,$54,$45,$52,$20 ; 8650
    db $3f,$17,$43,$4f,$4e,$54,$52,$4f,$4c,$4c,$45,$52,$2e,$2e,$2e,$2e ; 8660
    db $2e,$50,$4f,$53,$49,$54,$49,$4f,$4e,$15,$31,$50,$2d,$32,$50,$20 ; 8670
    db $42,$55,$54,$54,$4f,$4e,$2e,$2e,$2e,$43,$48,$4f,$49,$43,$45,$15 ; 8680
    db $53,$48,$4f,$54,$20,$42,$55,$54,$54,$4f,$4e,$2e,$2e,$2e,$2e,$52 ; 8690
    db $45,$47,$49,$53,$54,$1a,$53,$45,$52,$56,$49,$43,$45,$20,$53,$57 ; 86a0
    db $2e,$2e,$2e,$2e,$2e,$45,$4e,$44,$20,$4f,$46,$20,$45,$44,$49,$54 ; 86b0
    db $15,$42,$4c,$4f,$43,$4b,$20,$4b,$49,$4e,$44,$2e,$2e,$2e,$2e,$2e ; 86c0
    db $4e,$4f,$52,$4d,$41,$4c,$11,$52,$4f,$55,$4e,$44,$2e,$2e,$2e,$2e ; 86d0
    db $2e,$2e,$2e,$2e,$2e,$2e,$30,$31,$08,$42,$4c,$41,$4e,$4b,$20,$20 ; 86e0
    db $20,$08,$4e,$4f,$52,$4d,$41,$4c,$20,$20,$08,$49,$54,$45,$4d,$20 ; 86f0
    db $20,$20,$20,$08,$49,$4d,$4f,$54,$41,$52,$54,$59,$08,$48,$41,$52 ; 8700
    db $44,$20,$20,$20,$20,$08,$4b,$45,$59,$20,$20,$20,$20,$20 ; 8710
    assert $ == $871e
; Sweep two full rows per update behind the ball sprites, even when
; a ball is trapped between bands. The bottom HUD row finishes alone.
WipeStep:
    call .row
    ret z
.row:
    ld hl,WipeLeft
    ld a,29
    sub (hl)
    ld c,a
    add a,a
    add a,6
    ld l,a
    ld h,$e7
    ld a,(Texture)
    add a,c
    ld c,a
    call PaintRow
    ld hl,WipeLeft
    dec (hl)
    ret
    defs $8741-$,0
RestoreStrip:
    ld a,(de)
    ld (hl),a
    inc de
    inc hl
    ld a,(de)
    ld (hl),a
    inc de
    call $2103
    djnz RestoreStrip
    ret
    assert $ <= $8750
    if $ < $8750
        defs $8750-$,$ff
    endif
    dw SUM8
    assert $ == $8752
CapLap:
    inc hl
CapSeconds:
    ld (hl),$c0            ; precisely 03:00.00
    inc hl
    xor a
    ld (hl),a
    inc hl
    ld (hl),a
    inc hl
    ld (hl),a
    call RestoreStart
    jp AddThree
; After a capped death, arm the replacement serve before launch.
CheckHatch:
    call LapLimit
    ret c
    jp OpenHatch
Packed29:
    db $00,$b3,$01,$1d,$84,$01,$ff,$00,$ff,$85,$08,$19,$84,$01,$83,$0d
    db $86,$08,$ff,$02,$ff,$ff,$83,$1a,$85,$08,$15,$84,$01,$ff,$00,$86
    db $08,$11,$84,$01,$83,$34,$85,$08,$0d,$84,$01,$83,$41,$85,$08,$03
    db $03,$02,$03,$03,$83,$4e,$85,$08,$09,$84,$01,$83,$5b,$85,$08,$05
    db $84,$01,$83,$68,$85,$08,$01,$84,$01,$83,$75,$85,$08,$b4,$b6,$7f
PlayerHint:
    ld a,($c432)
    cp 1
    ld de,Solo
    jr z,.draw
    ld de,Duo
.draw:
    ld hl,$e3ba
    ld a,3
    jp DrawText
    assert $ == $87ce
; Set LAP to 03:00.00 and TOTAL to the saved split plus this lap.
FailedLap:
    call PlayerLap
    jp CapLap
    assert $ <= $87d4
    if $ < $87d4
        defs $87d4-$,0
    endif
    assert $ == $87d4
OpenHatch:
    ld a,($ed72)
    cp 32
    jp z,$8d4e             ; native final hit and boss explosion
    ld a,1
    ld ($c4ce),a
    ret
    defs $87e4-$,$ff
; Shift the permanent packed decimal points into the score's tens.
; Add the capped combined bonus to the base award in tens.
BrickAward:
    push hl
    ; BrickExtra and PlayerByte preserve BC.
    push de
    call BrickExtra
    pop de
    add a,e
    daa
    ld e,a
    ld d,0
    pop hl
    jp AddScore
EquipPower:
    cp 32
    ld a,(hl)
    ld (hl),0
    jr nz,.equip
    ; Never take a paddle upgrade or multiball into the final boss.
    assert LaunchCount == NextPower-1
    dec l
    xor a
    ld (hl),a
.equip:
    ld ($c463),a
    ld l,a
    ld h,a
    ld ($c658),hl
    jp CheckHatch
    assert $ <= $8808
    if $ < $8808
        defs $8808-$,$ff
    endif
    assert $ == $8808
    db $89,$3e,$06,$cf,$3e,$0c,$cd,$ae ; 8808
    db $67,$3a,$7b,$c4,$cb,$f7,$32,$7b,$c4,$32,$08,$d0,$2a,$88,$ed,$e5 ; 8810
    db $d1,$13,$01,$ea,$00,$36,$00,$ed,$b0,$3e,$ff,$32,$83,$ed,$af,$32 ; 8820
    db $fe,$ec,$21,$91,$8e,$06,$00,$3a,$fe,$ec,$cb,$27,$cb,$27,$4f,$09 ; 8830
    db $5e,$23,$56,$23,$4e,$23,$46,$c5,$e1,$cd,$d1,$20,$3e,$88,$06,$04 ; 8840
    db $0e,$04,$cd,$55,$22,$3a,$fe,$ec,$3c,$32,$fe,$ec,$fe,$24,$20,$d2 ; 8850
    db $11,$c6,$e0,$06,$07,$21,$10,$1e,$cd,$d1,$20,$c5,$06,$00,$0e,$0c ; 8860
    db $09,$06,$04,$0e,$01,$3e,$88,$cd,$55,$22,$01,$38,$00,$ed,$42,$eb ; 8870
    db $c1,$10,$e2,$11,$06,$e7,$06,$07,$21,$10,$1e,$cd,$d1,$20,$c5,$06 ; 8880
    db $04,$0e,$01,$3e,$88,$cd,$55,$22,$01,$38,$00,$ed,$42,$eb,$c1,$10 ; 8890
    db $e7,$af,$32,$ff,$ec,$11,$fe,$e0,$06,$1a,$21,$10,$1e,$cd,$d1,$20 ; 88a0
    db $c5,$d5,$11,$21,$8f,$3a,$ff,$ec,$83,$30,$01,$14,$5f,$1a,$4f,$06 ; 88b0
    db $00,$09,$06,$01,$0e,$01,$3e,$88,$d1,$cd,$55,$22,$eb,$3a,$ff,$ec ; 88c0
    db $3c,$fe,$04,$20,$01,$af,$32,$ff,$ec,$c1,$10,$ce,$cd,$70,$22,$21 ; 88d0
    db $d0,$2b,$3e,$80,$cd,$58,$8b,$21,$0b,$ed,$11,$0c,$ed,$01,$5a,$00 ; 88e0
    db $36,$00,$ed,$b0,$21,$0b,$ed,$11,$0b,$00,$19,$11,$0d,$00,$af,$06 ; 88f0
    db $07,$77,$3c,$19,$10,$fb,$3e,$00,$32,$05,$ed,$32,$07,$ed,$32,$04 ; 8900
    db $ed,$32,$6b,$ed,$3e,$02,$32,$00,$ed,$3e,$ff,$32,$01,$ed,$3e,$80 ; 8910
    db $32,$06,$ed,$3e,$ff,$32,$fd,$ec,$2a,$44,$c4,$22,$69,$ed,$e7,$3a ; 8920
    db $fd,$ec,$a7,$ca,$3a,$8a,$cd,$54,$8d,$cd,$99,$8d,$cd,$0a,$8c,$3a ; 8930
    db $05,$ed,$cb,$6f,$c4,$bb,$8b,$cb,$67,$c4,$d3,$8b,$cb,$7f,$20,$2f ; 8940
    db $3a,$00,$ed,$3d,$32,$00,$ed,$a7,$20,$ce,$3e,$ff,$32,$66,$ed,$32 ; 8950
    db $67,$ed,$3a,$05,$ed,$cb,$ff,$32,$05,$ed,$3e,$01,$32,$02,$ed,$3e ; 8960
    db $05,$32,$03,$ed,$21,$d0,$2e,$3a,$06,$ed,$cd,$58,$8b,$18,$a9,$3a ; 8970
    db $66,$ed,$fe,$ff,$c2,$e6,$89,$3a,$03,$ed,$3d,$32,$03,$ed,$a7,$20 ; 8980
    db $97,$3a,$02,$ed,$3c,$fe,$06,$28,$76,$32,$02,$ed,$3a,$04,$ed,$a7 ; 8990
    db $20,$03,$cd,$45,$8b,$3a,$02,$ed,$fe,$03,$28,$08,$3e,$05,$32,$03 ; 89a0
    db $ed,$c3,$28,$89,$3a,$01,$ed,$fe,$c0,$38,$1e,$e6,$38,$cb,$3f,$cb ; 89b0
    db $3f,$cb,$3f,$a7,$28,$01,$3d,$21,$97,$8f,$cd,$50,$20,$7e,$fe,$06 ; 89c0
    db $30,$02,$3e,$05,$32,$66,$ed,$18,$05,$3e,$07,$32,$66,$ed,$3e,$03 ; 89d0
    db $32,$03,$ed,$c3,$28,$89,$3a,$03,$ed,$3d,$32,$03,$ed,$a7,$c2,$28 ; 89e0
    db $89,$3e,$18,$32,$03,$ed,$3a,$66,$ed,$3d,$32,$66,$ed,$fe,$ff,$28 ; 89f0
    db $06,$cd,$1c,$8e,$c3,$28,$89,$3e,$12,$32,$03,$ed,$c3,$28,$89,$3a ; 8a00
    db $01,$ed,$d6,$02,$fe,$0d,$20,$02,$3e,$10,$32,$01,$ed,$3e,$3c,$32 ; 8a10
    db $00,$ed,$3a,$05,$ed,$cb,$bf,$32,$05,$ed,$af,$32,$02,$ed,$21,$d0 ; 8a20
    db $2b,$3a,$06,$ed,$cd,$58,$8b,$c3,$28,$89,$3e,$04,$cf,$3e,$1c,$cd ; 8a30
    db $ae,$67,$21,$85,$c4,$06,$0a,$23,$23,$36,$00,$23,$36,$00,$23,$10 ; 8a40
    db $f6,$e7,$3a,$08,$ed,$a7,$28,$05,$cd,$d3,$8b,$18,$f4,$3a,$02,$ed ; 8a50
    db $a7,$28,$10,$3c,$32,$02,$ed,$fe,$06,$28,$08,$cd,$45,$8b,$3e,$05 ; 8a60
    db $df,$18,$ea,$21,$d0,$2b,$3e,$38,$cd,$58,$8b,$3e,$28,$32,$03,$ed ; 8a70
    db $3e,$ff,$32,$02,$ed,$e7,$3a,$03,$ed,$3d,$32,$03,$ed,$a7,$20,$f5 ; 8a80
    db $3a,$02,$ed,$3c,$32,$02,$ed,$fe,$0b,$28,$39,$cb,$27,$f5,$11,$67 ; 8a90
    db $8f,$cd,$4a,$20,$1a,$47,$0e,$08,$13,$1a,$32,$03,$ed,$f1,$11,$51 ; 8aa0
    db $8f,$cd,$4a,$20,$1a,$6f,$13,$1a,$67,$cd,$d1,$20,$e5,$21,$3b,$8f ; 8ab0
    db $3a,$02,$ed,$cb,$27,$cd,$50,$20,$5e,$23,$56,$e1,$3e,$38,$cd,$55 ; 8ac0
    db $22,$c3,$85,$8a,$3e,$05,$32,$03,$ed,$af,$32,$02,$ed,$21,$7d,$8f ; 8ad0
    db $7e,$cd,$80,$8b,$e7,$3a,$03,$ed,$3d,$32,$03,$ed,$20,$f6,$3e,$05 ; 8ae0
    db $32,$03,$ed,$3a,$02,$ed,$3c,$fe,$05,$28,$0f,$32,$02,$ed,$21,$7d ; 8af0
    db $8f,$cd,$50,$20,$7e,$cd,$80,$8b,$18,$da,$21,$20,$00,$11,$0e,$e3 ; 8b00
    db $06,$0c,$0e,$08,$3e,$48,$cd,$66,$8b,$3e,$dc,$df,$3e,$0f,$cd,$ae ; 8b10
    db $67,$3e,$f0,$df,$3e,$00,$32,$c4,$c4,$3a,$7b,$c4,$cb,$ef,$32,$7b ; 8b20
    db $c4,$32,$08,$d0,$cd,$a6,$a5,$3e,$01,$32,$62,$ef,$32,$71,$ed,$3e ; 8b30
    db $00,$d7,$af,$df,$e7,$3a,$02,$ed,$cb,$27,$11,$2f,$8f,$cd,$4a,$20 ; 8b40
    db $1a,$6f,$13,$1a,$67,$3a,$06,$ed,$cd,$d1,$20,$11,$0e,$e3,$06,$0c ; 8b50
    db $0e,$08,$cd,$55,$22,$c9,$eb,$c5,$e5,$cd,$76,$8b,$e1,$01,$40,$00 ; 8b60
    db $09,$c1,$0d,$20,$f2,$c9,$f5,$b2,$77,$f1,$23,$73,$23,$10,$f7,$c9 ; 8b70
    db $21,$0e,$e3,$06,$0c,$0e,$08,$c5,$e5,$cd,$96,$8b,$e1,$01,$40,$00 ; 8b80
    db $09,$c1,$0d,$20,$f2,$c9,$f5,$7e,$e6,$07,$57,$f1,$f5,$b2,$77,$f1 ; 8b90
    db $23,$23,$10,$f2,$c9,$21,$d0,$34,$3e,$f8,$cd,$58,$8b,$3e,$02,$32 ; 8ba0
    db $0a,$ed,$3a,$05,$ed,$cb,$ef,$32,$05,$ed,$c9,$f5,$3a,$0a,$ed,$3d ; 8bb0
    db $32,$0a,$ed,$a7,$20,$0b,$cd,$45,$8b,$3a,$05,$ed,$cb,$af,$32,$05 ; 8bc0
    db $ed,$f1,$c9,$f5,$3a,$07,$ed,$3d,$32,$07,$ed,$a7,$20,$25,$3e,$05 ; 8bd0
    db $32,$07,$ed,$3a,$08,$ed,$3c,$fe,$0a,$20,$01,$af,$32,$08,$ed,$11 ; 8be0
    db $25,$8f,$cd,$4a,$20,$1a,$32,$06,$ed,$cd,$45,$8b,$3e,$ff,$32,$04 ; 8bf0
    db $ed,$f1,$c9,$3e,$00,$32,$04,$ed,$f1,$c9,$f5,$3a,$6b,$c4,$a7,$ca ; 8c00
    db $b5,$8c,$2a,$44,$c4,$cd,$b7,$8c,$30,$22,$3a,$09,$ed,$cb,$47,$20 ; 8c10
    db $23,$cb,$c7,$32,$09,$ed,$3a,$40,$c4,$cd,$ce,$8c,$32,$40,$c4,$3a ; 8c20
    db $43,$c4,$cb,$bf,$32,$43,$c4,$cd,$15,$8d,$18,$08,$3a,$09,$ed,$cb ; 8c30
    db $87,$32,$09,$ed,$3a,$6b,$c4,$3d,$a7,$28,$6a,$2a,$50,$c4,$cd,$b7 ; 8c40
    db $8c,$30,$22,$3a,$09,$ed,$cb,$4f,$20,$23,$cb,$cf,$32,$09,$ed,$3a ; 8c50
    db $4c,$c4,$cd,$ce,$8c,$32,$4c,$c4,$3a,$4f,$c4,$cb,$bf,$32,$4f,$c4 ; 8c60
    db $cd,$15,$8d,$18,$08,$3a,$09,$ed,$cb,$8f,$32,$09,$ed,$3a,$6b,$c4 ; 8c70
    db $d6,$02,$a7,$28,$30,$2a,$5c,$c4,$cd,$b7,$8c,$30,$20,$3a,$09,$ed ; 8c80
    db $cb,$57,$20,$21,$cb,$d7,$32,$09,$ed,$3a,$58,$c4,$cd,$ce,$8c,$32 ; 8c90
    db $58,$c4,$3a,$5b,$c4,$cb,$bf,$32,$5b,$c4,$cd,$15,$8d,$3a,$09,$ed ; 8ca0
    db $cb,$97,$32,$09,$ed,$f1,$c9,$7d,$fe,$36,$38,$10,$fe,$96,$30,$0c ; 8cb0
    db $7c,$fe,$60,$38,$07,$fe,$9a,$30,$03,$a7,$37,$c9,$a7,$c9,$f5,$7d ; 8cc0
    db $fe,$8f,$30,$06,$fe,$3d,$38,$02,$18,$17,$2a,$69,$ed,$7d,$fe,$96 ; 8cd0
    db $30,$06,$fe,$36,$38,$02,$18,$22,$f1,$21,$9e,$8f,$cd,$50,$20,$7e ; 8ce0
    db $c9,$7c,$fe,$93,$30,$06,$fe,$67,$38,$02,$18,$de,$2a,$69,$ed,$7c ; 8cf0
    db $fe,$9a,$30,$06,$fe,$60,$38,$02,$18,$de,$f1,$21,$9e,$8f,$cd,$50 ; 8d00
    db $20,$7e,$ee,$10,$c9,$3e,$1b,$cd,$ae,$67,$3a,$fd,$ec,$a7,$28,$2e ; 8d10
    db $3a,$6b,$ed,$3c,$32,$6b,$ed,$cb,$67,$20,$23,$3c,$cb,$67,$28,$10 ; 8d20
    db $3d,$cb,$e7,$32,$05,$ed,$3e,$05,$32,$07,$ed,$3e,$ff,$32,$08,$ed ; 8d30
    db $cd,$a5,$8b,$3a,$6b,$ed,$16,$01,$1e,$00,$cd,$23,$27,$c9,$3e,$00 ; 8d40
    db $32,$fd,$ec,$c9,$dd,$21,$0b,$ed,$06,$07,$dd,$cb,$0b,$7e,$28,$0b ; 8d50
    db $cd,$73,$8d,$30,$06,$3e,$01,$32,$62,$ef,$c9,$11,$0d,$00,$dd,$19 ; 8d60
    db $10,$e8,$c9,$dd,$7e,$07,$d6,$e8,$30,$02,$2f,$3c,$fe,$08,$30,$17 ; 8d70
    db $3a,$3a,$c4,$47,$dd,$7e,$08,$90,$38,$07,$fe,$10,$30,$09,$a7,$37 ; 8d80
    db $c9,$2f,$3c,$fe,$18,$38,$f7,$a7,$c9,$06,$07,$dd,$21,$0b,$ed,$dd ; 8d90
    db $e5,$c5,$dd,$cb,$0b,$7e,$28,$2f,$dd,$7e,$0b,$e6,$07,$cd,$e2,$8d ; 8da0
    db $dd,$35,$0c,$dd,$7e,$0c,$e6,$0f,$cc,$ec,$8d,$fd,$e5,$e1,$cd,$4a ; 8db0
    db $11,$e5,$fd,$e1,$fd,$7e,$00,$fe,$f0,$38,$0c,$dd,$cb,$0b,$be,$fd ; 8dc0
    db $36,$00,$00,$fd,$36,$01,$00,$c1,$dd,$e1,$11,$0d,$00,$dd,$19,$10 ; 8dd0
    db $be,$c9,$21,$82,$8f,$cd,$a8,$3d,$e5,$fd,$e1,$c9,$dd,$7e,$0c,$f6 ; 8de0
    db $05,$c6,$10,$dd,$77,$0c,$cb,$3f,$cb,$3f,$cb,$3f,$cb,$3f,$fe,$0c ; 8df0
    db $20,$06,$3e,$05,$dd,$77,$0c,$af,$21,$10,$2b,$cd,$ba,$20,$5f,$16 ; 8e00
    db $00,$19,$fd,$75,$03,$3e,$78,$b4,$fd,$77,$02,$c9,$dd,$21,$0b,$ed ; 8e10
    db $0e,$07,$dd,$cb,$0b,$7e,$20,$0b,$dd,$cb,$0b,$fe,$cd,$3c,$8e,$cd ; 8e20
    db $7c,$8e,$c9,$0d,$c8,$11,$0d,$00,$dd,$19,$18,$e6,$18,$11,$3a,$01 ; 8e30
    db $ed,$2f,$cb,$3f,$cb,$3f,$cb,$3f,$a7,$20,$02,$3e,$01,$e6,$07,$3e ; 8e40
    db $03,$dd,$77,$02,$3e,$f5,$dd,$77,$0c,$3e,$01,$dd,$77,$04,$3a,$3b ; 8e50
    db $c4,$c6,$20,$cb,$3f,$cb,$3f,$cb,$3f,$cb,$3f,$cb,$3f,$a7,$28,$01 ; 8e60
    db $3d,$21,$90,$8f,$cd,$50,$20,$7e,$dd,$77,$03,$c9,$dd,$7e,$0b,$e6 ; 8e70
    db $07,$cd,$e2,$8d,$fd,$36,$01,$7e,$fd,$36,$00,$6a,$af,$cd,$08,$8e ; 8e80
    db $c9,$06,$e1,$10,$1e,$0e,$e1,$10,$1e,$16,$e1,$10,$1e,$1e,$e1,$10 ; 8e90
    db $1e,$26,$e1,$10,$1e,$2e,$e1,$10,$1e,$36,$e1,$10,$1e,$06,$e2,$10 ; 8ea0
    db $20,$0e,$e2,$90,$20,$16,$e2,$10,$21,$1e,$e2,$90,$21,$26,$e2,$10 ; 8eb0
    db $22,$2e,$e2,$10,$1e,$36,$e2,$10,$1e,$06,$e3,$90,$1f,$26,$e3,$90 ; 8ec0
    db $22,$2e,$e3,$10,$1e,$36,$e3,$10,$1e,$06,$e4,$10,$1f,$26,$e4,$10 ; 8ed0
    db $23,$2e,$e4,$10,$1e,$36,$e4,$10,$1e,$06,$e5,$10,$1e,$0e,$e5,$90 ; 8ee0
    db $1e,$16,$e5,$90,$1e,$1e,$e5,$90,$1e,$26,$e5,$10,$1e,$2e,$e5,$10 ; 8ef0
    db $1e,$36,$e5,$10,$1e,$06,$e6,$10,$1e,$0e,$e6,$10,$1e,$16,$e6,$10 ; 8f00
    db $1e,$1e,$e6,$10,$1e,$26,$e6,$10,$1e,$2e,$e6,$10,$1e,$36,$e6,$10 ; 8f10
    db $1e,$0c,$00,$04,$08,$80,$10,$18,$20,$28,$30,$28,$20,$18,$10,$d0 ; 8f20
    db $2b,$d0,$2e,$d0,$31,$d0,$34,$d0,$31,$d0,$2e,$0e,$e3,$0e,$e3,$10 ; 8f30
    db $e3,$16,$e3,$16,$e3,$18,$e3,$1a,$e3,$1c,$e3,$1e,$e3,$20,$e3,$20 ; 8f40
    db $e3,$90,$23,$10,$24,$d0,$24,$d0,$25,$50,$26,$10,$27,$d0,$27,$90 ; 8f50
    db $28,$50,$29,$d0,$29,$50,$2a,$02,$05,$03,$05,$04,$05,$02,$05,$03 ; 8f60
    db $05,$03,$05,$03,$05,$03,$05,$02,$05,$02,$05,$03,$28,$38,$c0,$c8 ; 8f70
    db $d0,$d8,$85,$c4,$89,$c4,$8d,$c4,$91,$c4,$95,$c4,$99,$c4,$9d,$c4 ; 8f80
    db $13,$12,$11,$10,$0f,$0e,$0d,$07,$06,$05,$04,$03,$02,$01,$10,$0f ; 8f90
    db $0e,$0d,$0c,$0b,$0a,$09,$18,$07,$06,$05,$04,$03,$02,$01,$00,$1f ; 8fa0
    db $1e,$1d,$1c,$1b,$1a,$19,$08,$17,$16,$15,$14,$13,$12,$11,$00,$00 ; 8fb0
    assert $ == $8fc0
ClassicFooter:
    ld hl,$a08d
    ld de,$e27e
    ld c,0
    call $a40d
    ld a,($ed72)
    inc a
    ld iy,$e0fe
    jp $a52b
; Return NZ for Breakanoid so the caller skips the single entry round.
EntryScore:
    push af
    jr z,.draw
    ld hl,$e5dc
.draw:
    push hl
    call $a439
    pop hl
    ld de,$0180
    or a
    sbc hl,de
    ld (hl),0
    inc hl
    ld (hl),$30
    pop af
    ret
    assert $ <= $8ff0
    if $ < $8ff0
        defs $8ff0-$,$ff
    endif
    assert $ == $8ff0
; Resolve only after every active ball has finished collision checks.
; A last hit also supersedes any march queued earlier in this frame.
RefillCheck:
    call ClearOwner
    ld a,(hl)
    or a
    jp z,DrawStats
    xor a
    ld (PendingRows),a
    bit 1,(hl)
    jp z,DrawStats
    ld (hl),a
    call CurrentPhase
    ld (hl),0
    ld a,(Returns)
    srl a
    call SetRank
    call RefillWait
    call PlainBricks       ; same active player grids as the first serve
    ld a,105               ; 104 live cells plus the MCU reserve
    ld ($ed83),a
    call RepaintBands
    call NextScene
    jp DrawStats

; Empty cells already display the correct scrolling pattern. Paint just
; the two new four-row bands and the shadow below each one.
RepaintBands:
    ld hl,$e706
    ld c,26
.column:
    ld a,c
    and 1
    add a,$68              ; blue, left then right tile
    ld d,a
    call .four
    ld a,l
    add a,8                ; four empty rows
    ld l,a
    ld a,d
    sub 4                  ; green
    ld d,a
    call .four
    ld de,88               ; 12 rows up and one column right
    or a
    sbc hl,de
    dec c
    jr nz,.column
    ret
.four:
    ld b,4
.row:
    ld (hl),$c1
    inc l
    ld (hl),d
    inc l
    djnz .row
    ld a,($c66b)
    sub $b7
    ld (hl),a
    ret
Packed30:
    db $00,$b3,$01,$1e,$1a,$8d,$0d,$16,$12,$8d,$0d,$0e,$0a,$8d,$0d,$06
    db $02,$8d,$0d,$85,$3c,$03,$87,$1a,$86,$3c,$ff,$03,$89,$0d,$0e,$00
    db $84,$0f,$8a,$0d,$85,$0f,$88,$1a,$87,$0f,$86,$27,$89,$0f,$84,$34
    db $8b,$0f,$9a,$d0,$7f
    defs $9090-$,$ff
    assert $ == $9090
; Keep the native edge detector, including the crossing mask in E.
; A contact in the extension reuses the same vertical and side bounces.
LowDispatch:
    call $5700
    ld a,(Mode)
    or a
    jp z,$56c8
    ld a,(ix+7)
    cp 216                  ; below even the previous corner cell
    jp nc,$5842             ; A already holds Y, skip both lookups
    ld a,e
    cp 3
    jp z,LowCorner
    ld a,(ix+7)
    cp 168
    jp c,$56c8
    dec e
    inc e
    jp z,$583f
    ld l,a
    ld h,(ix+8)
    push de
    call CheckFace
    pop de
    jp c,$583f
    bit 0,e
    jp nz,$5776
    jp $574c
    defs $90ce-$,0
; InitRanks leaves A at the space character $20. Packed BCD $00 $10
; $00 scores 10,000 in displayed points. Keep the factory initials blank.
SeedBest:
    rrca
    ld (OtherRanks+1),a
    ld (OtherRanks+36),a
    jp SeedTournament
    assert $ <= $90d8
    if $ < $90d8
        defs $90d8-$,0
    endif
    assert $ == $90d8
; The MCU exits BallFrame before 099A on a clear. Test the live state
; in the interrupt too, before charging time for any transition frame.
StepTimer:
    call PlayState
    jp z,StopClock
    jp TickPair
PlayState:
    ld a,($ef62)
    or a
    jr nz,.stop
    ld a,($ed72)
    cp 32
    ld a,($ed83)
    jr nz,.check
    ld a,($ecfd)
.check:
    or a
    ret
.stop:
    xor a
    ret
Solo:
    db 11,"   1P START"
Duo:
    db 11,"1P 2P START"
SpeedTitle:
    db 10,"SPEED MODE"
EntryDispatch:
    cp 2
    jr z,.time
    jp ScoreFormat
    nop
.time:
    call ReadRecord
    xor a
    ret
; Finish the two extra floor rows here to fit the ScrollFloor span.
; HL then points at the row 23 attribute and DE at row 24 (zero based).
; Only row 23 can take a brick shadow from the previous column.
ShadeFloor:
    dup 4
        ldd
    edup
    inc e
    inc l
    ; A holds the column count before ScrollFloor used BC.
    cp 26
    ld a,($c66b)
    jr nz,.clear
    sub $b7
    ld (de),a
    jr .paint
.clear:
    inc a
    ld (de),a
    ld b,a
    push hl
    ld de,62
    add hl,de
    ld a,(hl)
    pop hl
    cp $c9
    ld a,b
    jr nz,.paint
    sub $b8
.paint:
    ld (hl),a
    inc l
    ret
    assert $ <= $9158
    if $ < $9158
        defs $9158-$,$ff
    endif
; Round 31 in the native tile order. ExpandGrid decodes the copy spans.
Packed31:
    db $00,$b3,$01,$0e,$00,$12,$00,$16,$00,$1a,$00,$1e,$00,$02,$00,$06
    db $03,$00,$8b,$02,$83,$17,$12,$83,$1f,$0a,$00,$06,$83,$1b,$8d,$19
    db $0a,$8c,$36,$8e,$34,$1a,$8a,$36,$8e,$34,$06,$8c,$36,$8e,$68,$1e
    db $8a,$36,$8e,$68,$02,$8c,$36,$8d,$9c,$7f
    assert $ == $9192

    xor a
    ld ($ef78),a
    ld hl,$9000
    ld bc,$1000
    ld a,($ef78)
    add a,(hl)
    ld ($ef78),a
    inc hl
    dec bc
    ld a,b
    or c
    jr nz,$919c
    ld a,($ef78)
    ld hl,$a573
    cp (hl)
    jr z,$91be
    ld ($ed8a),a
    dec a
    ld ($ef61),a
    add a,$16
    ld ($c434),a
    xor a
    ld ($c4c4),a
    call $95bf
    rst $20    ; yield one frame
    call $2117
    ld a,($c4c1)
    bit 2,a
    jp z,$2a66
    ld a,($bfff)
    cp $76
    jp nz,$91fe
    ld a,$07
    rst $30    ; start task A
    rst $20    ; yield one frame
    ld a,$87
    ld ($ec00),a
    rst $20    ; yield one frame
    ld a,($ec00)
    and a
    jr nz,$91e2
    ld a,$3c
    rst $18    ; suspend for A frames
    ld a,$88
    ld ($ec00),a
    rst $20    ; yield one frame
    ld a,($ec00)
    and a
    jr nz,$91f1
    ld a,$ff
    rst $18    ; suspend for A frames
    ld a,$07
    rst $08
    rst $20    ; yield one frame
    call $2117
    rst $20    ; yield one frame
    jr $9233
    ld hl,$d00d
    dec hl
    bit 6,(hl)
    jr z,$9209
    ld a,($c4c7)
    inc a
    ld ($c4c7),a
    push hl
    ld hl,$7e98
    call $2050
    ld a,$72
    add a,(hl)
    pop hl
    ld ($d018),a
    bit 6,(hl)
    jr z,$9222
    ld a,($ed72)
    sla a
    ld d,a
    ld a,($ed80)
    add a,d
    ld ($d018),a
    push hl
    push de
    push bc
    ld hl,$942a
    ld de,$9205
    ld bc,$002e
    ld a,(de)
    cpi
    jr nz,$924b
    inc de
    ld a,b
    or c
    jr nz,$923f
    jr $9257
    im 0
    ld a,r
    ld ($ed71),a
    ld ($ed86),a
    ld i,a
    pop bc
    pop de
    pop hl

; Reset orientation before the next attract cycle.
AttractReset:
    assert $ == $925a
    call ClearMode
    assert $ == $925d
    ld a,$01
    ld ($c4d0),a
    ld a,$01
    ld ($ef66),a
    ld a,($ed6c)
    and a
    jr z,$928f
    ld a,$e9
    ld i,a
    rst $20    ; yield one frame
    ld a,$ea
    ld i,a
    rst $20    ; yield one frame
    ld a,$eb
    ld i,a
    rst $20    ; yield one frame
    ld a,$ec
    ld i,a
    rst $20    ; yield one frame
    ld a,$ed
    ld i,a
    rst $20    ; yield one frame
    ld a,$ee
    ld i,a
    rst $20    ; yield one frame
    ld a,$ef
    ld i,a
    ld a,$01
    rst $30    ; start task A
    xor a
    rst $18    ; suspend for A frames
    rst $20    ; yield one frame
    ld a,$04
    rst $08
    ld a,$03
    rst $08
    ld a,$06
    rst $08
    ld a,$01
    rst $08
    ld a,$07
    rst $08
    rst $20    ; yield one frame
    ld a,($c432)
    and a
    jr z,$9267
    ld a,($ed80)
    ld ($c4c4),a
    ld hl,$9205
    ld de,$92cb
    ld b,$1d
    ld a,(de)
    cp (hl)
    jr nz,$92c3
    inc hl
    inc de
    djnz $92b9
    jr $92e8
    xor a
    ld ($d008),a
    add hl,sp
    push hl
    jr $92e8
    db $21,$0d,$d0,$2b,$cb ; 92cb
    db $76,$28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21,$98,$7e,$cd,$50 ; 92d0
    db $20,$3e,$72,$86,$e1,$32,$18,$d0
    ld a,($ed80)
    ld ($ef66),a

CreditPrompt:
    assert $ == $92ee
    call ShowMenu
    jp $9311
ModeLabels:
    ld hl,$c47b
    set 5,(hl)
    push ix
    ld ix,Panels
    ld b,5
.each:
    push bc
    call Card
    pop bc
    djnz .each
    pop ix
    ret
    defs $9311-$,$ff
    ld h,$d0
    ld l,$0c
    bit 6,(hl)
    jr z,$9315
    ld a,($c4c7)
    inc a
    ld ($c4c7),a
    push hl
    ld hl,$7e98
    call $2050
    ld a,(hl)
    pop hl
    ld ($d018),a
    rst $20    ; yield one frame
    ld a,($ed6c)
    and a
    jr nz,$9392

; Refresh player count prompt and read Start on D00C.
PollStart:
    assert $ == $9333
    call MenuInput
    assert $ == $9336
    call FreshStart
    and $03
    jr z,$9311
    cpl
    and $03
    jr z,$9311
    ld b,a
    ld a,($c432)
    sub b
    jr c,$9311
    ld ($c432),a
    ld a,b
    srl a
    set 2,a
    ld ($ed6f),a
    ld a,$10
    ld ($c4d0),a
    ld a,($c4c1)
    and $20
    rlca
    rlca
    rlca
    ld hl,$9a28
    call $2050

; Copy DIP-selected lives to P1 and then P2.
LoadLives:
    assert $ == $9367
    call ChooseLives
    nop
    assert $ == $936b
    ld ($ed7b),a
    ld a,$ef
    call $67ae
    call ResetClocks
    ld a,($ed86)
    and a
    jr z,$9381
    ld a,r
    ld ($c432),a
    ld a,$01
    call $99c4
    xor a
    ld ($ef75),a
    ld ($ef76),a
    ld hl,$ed77
    ld b,$04
    ld (hl),a
    inc hl
    djnz $9392
    ld hl,$ed7c
    ld b,$04
    ld (hl),a
    inc hl
    djnz $939b
    ld ($ed85),a
    ld ($ed87),a
    ld ($ed83),a
    ld ($ef62),a
    ld ($ef68),a
    ld ($ef69),a
    ld ($ef6a),a
    ld ($ef6b),a
    ld ($ef6c),a
    ld ($ef6e),a
    ld a,$20
    ld ($ef6d),a
    ld ($ef6f),a
    call $21d0
    call $2117
    ld a,($ed6f)
    bit 0,a
    jp z,$9489
    db $cb,$4f,$ca,$89,$94,$cd,$bf,$95,$3a,$ff,$bf,$fe,$76 ; 93d3
    db $20,$12,$3a,$c1,$c4,$cb,$7f,$28,$0b,$cd,$45,$96,$3a,$7b,$c4,$cb ; 93e0
    db $d7,$32,$7b,$c4,$3e,$01,$32,$d5,$c4,$3a,$76,$ef,$a7 ; 93f0
    assert $ == $93fd
    call z,FirstTurn
    db $3e,$ff,$32,$76,$ef,$3e,$01,$32,$d5,$c4,$21,$7b,$ed,$11,$71,$ed ; 9400
    db $01,$05,$00,$ed,$b0,$21,$76,$ee,$22,$88,$ed,$3a,$87,$ed,$32,$83 ; 9410
    db $ed,$21,$70,$94,$e5,$a7,$ca,$5b,$96,$e1,$21,$0d,$d0,$2b,$cb,$76 ; 9420
    db $28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21,$98,$7e,$cd,$50,$20 ; 9430
    db $3e,$72,$86,$e1,$32,$18,$d0,$cb,$76,$28,$fc,$3a,$72,$ed,$cb,$27 ; 9440
    db $57,$3a,$80,$ed,$82,$32,$18,$d0,$cb,$76,$28,$fc,$3a,$88,$ed,$32 ; 9450
    db $18,$d0,$cb,$76,$28,$fc,$3a,$89,$ed,$32,$18,$d0,$cb,$76,$28,$fc ; 9460
    db $3a,$ff,$bf,$fe,$76,$20,$0f,$3a,$c1,$c4,$cb,$7f,$20,$08,$3a,$7b ; 9470
    db $c4,$cb,$97,$32,$7b,$c4,$c3,$1a,$95
    ld a,($c47b)
    res 2,a
    ld ($c47b),a
    call $95bf
    ld a,$01
    ld ($c4d5),a
    ld a,($ef75)
    and a
    call z,FirstTurn
    ld a,$ff
    ld ($ef75),a
    ld a,$01
    ld ($c4d5),a
    rst $20    ; yield one frame
    ld hl,$ed76
    ld de,$ed71
    ld bc,$0005
    ldir
    ld hl,$ed8b
    ld ($ed88),hl
    ld a,($ed85)
    ld ($ed83),a
    ld hl,$951a
    push hl
    and a
    jp z,LoadStage
    ld a,($d00c)
    bit 6,a
    jr z,$94ca
    ld a,($c4c7)
    inc a
    ld ($c4c7),a
    push hl
    ld hl,$7e98
    call $2050
    ld a,$72
    add a,(hl)
    pop hl
    ld ($d018),a
    ld a,($d00c)
    bit 6,a
    jr z,$94e6
    ld a,($ed84)
    sla a
    sla a
    ld h,a
    ld a,($ed72)
    sla a
    add a,h
    ld ($d018),a
    ld hl,$d00c
    bit 6,(hl)
    jr z,$9501
    ld a,($ed88)
    ld ($d018),a
    bit 6,(hl)
    jr z,$950b
    ld a,($ed89)
    ld ($d018),a
    bit 6,(hl)
    jr z,$9515
    pop hl
    ld a,($ed84)
    ld ($c4ce),a
    rst $20    ; yield one frame
    ld a,$04
    rst $30    ; start task A
    rst $20    ; yield one frame
    xor a
    rst $18    ; suspend for A frames
    rst $20    ; yield one frame
    ld a,$04
    rst $08
    ld a,$00
    ld ($c4c4),a
    call $21d0
    ld a,$16
    rst $18    ; suspend for A frames
    ld a,($ed72)
    cp $20
    jr z,$9545
    ld a,($c47b)
    res 6,a
    ld ($c47b),a
    ld a,($ef62)
    and a
    jr nz,$9562
    call RoundLife
    inc a
    ld h,a
    ld a,($ed86)
    add a,h
    ld ($ed72),a
    ld hl,$0000
    ld ($ed74),hl
    call LoadStage
    jr $951a
    ld a,($ed8a)
    ld ($ef62),a
    ld ($c4ce),a
    call $21d0

; Decrement ED71 and invoke game over at zero.
LoseLife:
    ld a,($ed71)
    dec a
    ld ($ed71),a
    call z,$9774
    ld a,($ed6f)
    bit 0,a
    jr z,$958c
    bit 1,a
    jr nz,$959f
    bit 4,a
    jr nz,$958c
    set 1,a
    ld ($ed6f),a
    ld hl,$ed71
    ld de,$ed76
    ld bc,$0005
    ldir
    ld a,($ed83)
    ld ($ed85),a
    jr $95b9
    bit 3,a
    jr nz,$95a8
    res 1,a
    ld ($ed6f),a
    ld hl,$ed71
    ld de,$ed7b
    ld bc,$0005
    ldir
    ld a,($ed83)
    ld ($ed87),a
    jp $93cb
    jp AttractReset
    ld a,($c47b)
    and $fc
    ld ($c47b),a
    ld ($d008),a
    ld a,($c4c1)
    bit 1,a
    jr nz,$95dc
    ld a,($c47b)
    or $03
    ld ($c47b),a
    ld ($d008),a
    push hl
    push de
    push bc
    ld hl,$94ca
    ld de,$960e
    ld bc,$0037
    ld a,(de)
    cpi
    jr nz,$95f4
    inc de
    ld a,b
    or c
    jr nz,$95e8
    jr $9600
    im 2
    ld a,r
    ld (hl),a
    ld ($ed6e),a
    ld i,a
    jr $95fd
    pop bc
    pop de
    pop hl
    ret
    db $30,$31,$32,$33,$34,$35,$36,$37,$38,$39,$3a,$0c ; 9604
    db $d0,$cb,$77,$28,$f9,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21,$98,$7e ; 9610
    db $cd,$50,$20,$3e,$72,$86,$e1,$32,$18,$d0,$3a,$0c,$d0,$cb,$77,$28 ; 9620
    db $f9,$3a,$84,$ed,$cb,$27,$cb,$27,$67,$3a,$72,$ed,$cb,$27,$84,$32 ; 9630
    db $18,$d0,$21,$0c,$d0,$3a,$7b,$c4,$e6,$03,$2f,$e6,$03,$47,$3a,$7b ; 9640
    db $c4,$e6,$fc,$b0,$32,$7b,$c4,$32,$08,$d0,$c9 ; 9650

; Resolve round and player map through the original MCU.
LoadStage:
    ld hl,$d00c
    bit 6,(hl)
    jr z,$965e
    ld a,($c4c7)
    inc a
    ld ($c4c7),a
    push hl
    ld hl,$7e98
    call $2050
    ld a,$22
    add a,(hl)
    pop hl
    ld ($d018),a
    bit 6,(hl)
    jr z,$9677
    ld a,($ed72)
    sla a
    ld d,a
    ld a,($ed6c)
    add a,d
    ld ($d018),a
    bit 6,(hl)
    jr z,$9688
    ld a,($ed6c)
    ld ($d018),a
    bit 6,(hl)
    jr z,$9692
    ld a,($ed88)
    ld ($d018),a
    bit 6,(hl)
    jr z,$969c
    ld a,($ed89)
    ld ($d018),a
    bit 6,(hl)
    jr z,$96a6
    bit 7,(hl)
    jr nz,$96aa
    ld a,r
    jr z,$96aa
    jr $96b4
    ld de,$9a5c
    call $204a
    ld a,(hl)
    ld ($ed81),hl
    bit 7,a
    jp nz,Reset
    ld a,($d018)
    ld e,a
    bit 7,(hl)
    jr nz,$96c7
    ld a,r
    jr z,$96c7
    push de
    ld bc,$9a6f
    ld a,(hl)
    bit 7,a
    jp nz,Reset
    call $204a
    ld ($ed81),hl
    pop de
    ld a,($d018)
    ld d,a
    bit 7,(hl)
    jr nz,$96e4
    ld a,r
    jr z,$96e4
    push de
    ld bc,$9a5c
    ld a,(hl)
    bit 7,a
    jp nz,Reset
    call $204a
    ld ($ed81),hl
    pop de
    ld a,($d018)
    call $204a
    ld a,($ed6e)
    call $204a
    bit 6,(hl)
    jr z,$9709
    ld a,($c4c1)
    ld ($d018),a
    ex de,hl
    rst $20    ; yield one frame
    call ExpandGrid
    nop
    ld bc,$00ea
    ldi
    dec de
    ld a,(de)
    cp $03
    jr nz,$972e
    ld a,($ed72)
    srl a
    add a,$04
    or $03
    ld (de),a
    ld a,($ed86)
    and a
    jr nz,$9731
    inc de
    ld a,b
    or c
    jr nz,$971c

; MCU-selected level copied into the current player grid, 234 cells.
GridLoaded:
    assert $ == $9739
    call PlainBricks
    assert $ == $973c
    cp $20
    jr nz,$974f
    ld a,($ee75)
    ld hl,($ed88)
    ld b,$ea
    ld (hl),a
    djnz $9748
    dec a
    ld ($ed83),a
    ld a,($c4c1)
    bit 3,a
    ld a,$03
    jr nz,$9765
    ld ($ef64),a
    xor a
    ld ($ef65),a
    ld h,$d0
    ld l,$18
    ld a,(hl)
    ret
    ld hl,$d017
    inc hl
    ld a,(hl)
    ld ($ef64),a
    ld a,($c66a)
    ld ($ef65),a
    ret
    ld a,($ed72)
    cp $20
    jr nz,$978b
    call $2117
    ld a,$01
    ld ($c4d5),a
    ld a,($c47b)
    res 6,a
    ld ($c47b),a
    ld a,($ed6f)
    bit 0,a
    jp z,$9835
    bit 1,a
    jr z,$979b
    set 4,a
    jr $979d
    set 3,a
    ld ($ed6f),a
    db $cd,$d4,$a0,$cd,$c9,$28,$3a,$ae,$ef,$fe,$00,$20,$05,$3e,$0e,$cd ; 97a0
    db $ae,$67,$e7,$21,$00,$20,$01,$00,$10,$af,$32,$60,$ef,$3a,$60,$ef ; 97b0
    db $86,$23,$32,$60,$ef,$0b,$78,$b1,$20,$f3,$3a,$60,$ef,$21,$46,$35 ; 97c0
    db $be,$28,$0a,$32,$86,$ed,$32,$75,$ee,$3e,$ec,$ed,$47,$06,$b4,$26 ; 97d0
    db $d0,$2e,$0c,$cb,$76,$28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21 ; 97e0
    db $98,$7e,$cd,$50,$20,$7e,$e1,$32,$18,$d0,$e7,$10,$e6,$cd,$d0,$21 ; 97f0
    db $e7,$cd,$55,$9b,$3a,$6f,$ed,$e6,$18,$fe,$18,$28,$6d,$21,$00,$40 ; 9800
    db $01,$00,$10,$af,$32,$60,$ef,$3a,$60,$ef,$86,$23,$32,$60,$ef,$0b ; 9810
    db $78,$b1,$20,$f3,$3a,$60,$ef,$21,$74,$55,$be,$28,$07,$3e,$ec,$ed ; 9820
    db $47,$32,$6f,$ed,$c9,$3e,$02,$cd,$c4,$99,$af,$32,$70,$ef,$3e,$20 ; 9830
    db $cd,$c4,$99,$21,$d7,$c4,$7e,$cd,$ab,$99,$23,$7e,$cd,$ab,$99,$23 ; 9840
    db $7e,$cd,$ab,$99,$23,$3e,$30,$cd,$c4,$99,$3e,$03,$cd,$c4,$99,$3a ; 9850
    db $77,$ed,$3c,$cd,$92,$99,$cd,$d4,$a0,$cd,$55,$9b,$3a,$ae,$ef,$fe ; 9860
    db $00,$20,$6f,$3e,$0e,$cd,$ae,$67,$18,$68,$3e,$02,$cd,$c4,$99,$3e ; 9870
    db $20,$cd,$c4,$99,$af,$32,$70,$ef,$21,$d7,$c4,$7e,$cd,$ab,$99,$23 ; 9880
    db $7e,$cd,$ab,$99,$23,$7e,$cd,$ab,$99,$23,$3e,$30,$cd,$c4,$99,$3e ; 9890
    db $03,$cd,$c4,$99,$3a,$77,$ed,$3c,$cd,$92,$99,$3e,$04,$cd,$c4,$99 ; 98a0
    db $af,$32,$70,$ef,$3e,$20,$cd,$c4,$99,$21,$db,$c4,$7e,$cd,$ab,$99 ; 98b0
    db $23,$7e,$cd,$ab,$99,$23,$7e,$cd,$ab,$99,$23,$3e,$30,$cd,$c4,$99 ; 98c0
    db $3e,$05,$cd,$c4,$99,$3a,$7c,$ed,$3c,$cd,$92,$99,$3e,$01,$32,$d5 ; 98d0
    db $c4,$e7,$cd,$17,$21,$3e,$01,$32,$d5,$c4,$f5,$cd,$0a,$29,$f1,$cd ; 98e0
    db $bf,$95,$3e,$0f,$32,$ff,$c7,$e7,$af,$32,$78,$ef,$21,$00,$80,$01 ; 98f0
    db $00,$10,$3a,$78,$ef,$86,$32,$78,$ef,$23,$0b,$78,$b1,$20,$f3,$3a ; 9900
    db $78,$ef,$21,$de,$9d,$be,$28,$05,$32,$86,$ed,$ed,$5e,$06,$f0,$26 ; 9910
    db $d0,$2e,$0c,$cb,$76,$28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21 ; 9920
    db $98,$7e,$cd,$50,$20,$7e,$e1,$32,$18,$d0,$e7,$10,$e6,$cd,$d0,$21 ; 9930
    db $af,$32,$6f,$ed,$3e,$10,$32,$d5,$c4,$e7,$3e,$00,$cd,$ae,$67,$e7 ; 9940
    db $cd,$17,$21,$3e,$ee,$cd,$ae,$67,$21,$00,$60,$01,$00,$10,$af,$32 ; 9950
    db $60,$ef,$3a,$60,$ef,$86,$23,$32,$60,$ef,$0b,$78,$b1,$20,$f3,$3a ; 9960
    db $60,$ef,$21,$d7,$75,$be,$28,$16,$3e,$07,$f7,$e7,$3e,$40,$32,$00 ; 9970
    db $ec,$e7,$3a,$00,$ec,$a7,$18,$f9,$3e,$0a,$df,$ed,$5e,$e1,$e1,$c3 ; 9980
    db $5a,$92,$e5,$d5,$c5,$11,$70,$ef,$cd,$a2,$84,$21,$71,$ef,$7e,$cd ; 9990
    db $c4,$99,$23,$7e,$cd,$c4,$99,$c1,$d1,$e1,$c9,$e5,$d5,$c5,$11,$70 ; 99a0
    db $ef,$cd,$f7,$99,$21,$71,$ef,$7e,$cd,$c4,$99,$23,$7e,$cd,$c4,$99 ; 99b0
    db $c1,$d1,$e1,$c9,$c5,$f5,$3a,$ff,$c7,$47,$f1,$32,$ff,$c7,$0e,$02 ; 99c0
    db $e7,$26,$d0,$2e,$0c,$cb,$76,$28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4 ; 99d0
    db $e5,$21,$98,$7e,$cd,$50,$20,$7e,$e1,$32,$18,$d0,$0d,$28,$06,$3a ; 99e0
    db $ff,$c7,$b8,$28,$db,$c1,$c9,$47,$cb,$3f,$cb,$3f,$cb,$3f,$cb,$3f ; 99f0
    db $20,$0a,$1a,$a7,$3e,$20,$28,$07,$3e,$30,$18,$03,$c6,$30,$12,$13 ; 9a00
    db $12,$1b,$78,$e6,$0f,$20,$0a,$1a,$a7,$3e,$20,$28,$07,$3e,$30,$18 ; 9a10
    db $03,$c6,$30,$12,$13,$13,$12,$c9,$05,$03,$06,$04 ; 9a20
    assert $ == $9a2c
ProgressTip:
    db "  BRICKS MARCH DOWN.",1,"1UP ON FIRST 2 CLEARS",0
    defs $9a5c-$,$ff
    db $12,$50,$4c,$41 ; 9a5c
    db $59,$45,$52,$20,$31,$20,$47,$41,$4d,$45,$20,$4f,$56,$45,$52,$12 ; 9a60
    db $50,$4c,$41,$59,$45,$52,$20,$32,$20,$47,$41,$4d,$45,$20,$4f,$56 ; 9a70
    db $45,$52,$09,$47,$41,$4d,$45,$20,$4f,$56,$45,$52,$0e,$50,$4c,$41 ; 9a80
    db $59,$45,$52,$20,$31,$20,$52,$45,$41,$44,$59,$0e,$50,$4c,$41,$59 ; 9a90
    db $45,$52,$20,$32,$20,$52,$45,$41,$44,$59,$05,$52,$45,$41,$44,$59 ; 9aa0
    db $10,$54,$4f,$20,$43,$4f,$4e,$54,$49,$4e,$55,$45,$20,$47,$41,$4d ; 9ab0
    db $45,$1a,$49,$4e,$53,$45,$52,$54,$20,$41,$44,$44,$49,$54,$49,$4f ; 9ac0
    db $4e,$41,$4c,$20,$43,$4f,$49,$4e,$28,$53,$29,$2c,$19,$48,$4f,$4c ; 9ad0
    db $44,$20,$46,$49,$52,$45,$20,$42,$55,$54,$54,$4f,$4e,$20,$41,$4e ; 9ae0
    db $44,$20,$50,$55,$53,$48,$14,$31,$20,$4f,$52,$20,$32,$20,$50,$4c ; 9af0
    db $41,$59,$45,$52,$20,$42,$55,$54,$54,$4f,$4e,$0d,$4f,$4e,$4c,$59 ; 9b00
    db $20,$31,$20,$50,$4c,$41,$59,$45,$52,$06,$42,$45,$46,$4f,$52,$45 ; 9b10
    db $12,$54,$49,$4d,$45,$52,$20,$52,$45,$41,$43,$48,$45,$53,$20,$22 ; 9b20
    db $30,$22,$2e,$07,$54,$49,$4d,$45,$20,$20,$39,$3b,$cb,$76,$28,$fc ; 9b30
    db $3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21,$98,$7e,$cd,$50,$20,$3e,$72 ; 9b40
    db $86,$e1,$32,$18,$d0
    ld hl,$942e
    ld de,$9b3c
    ld bc,$0019
    ld a,(de)
    cpi
    jr nz,$9b6a
    inc de
    ld a,b
    or c
    jr nz,$9b5e
    jr ContinueOption
    ld a,r
    ld ($ed6c),a
    ld ($c432),a
    ld i,a

; Bit 0 set suppresses continuation when lives run out.
ContinueOption:
    assert $ == $9b74
    call ContinueGate
    assert $ == $9b77
    bit 0,a
    ret nz
    call $2117
    call $21d0
    ld a,$01
    ld ($c4d5),a
    ld ($c4d0),a
    ld a,($ed72)
    cp $20
    ret z
    ld hl,$e5ca
    ld de,$9ab0
    ld a,$01
    call DrawText
    ld a,($c432)
    and a
    jr nz,$9ba9
    ld hl,$e6d2
    ld de,$9ac1
    xor a
    call DrawText
    ld hl,$e6d6
    ld de,$9adc
    xor a
    call DrawText
    ld hl,$e6da
    ld de,$9af6
    xor a
    call DrawText
    ld hl,$e662
    ld de,$9b19
    xor a
    call DrawText
    ld hl,$e666
    ld de,$9b20
    xor a
    call DrawText
    ld hl,$e56c
    ld de,$9b33
    ld a,$02
    call DrawText
    db $06,$09,$21,$3c ; 9bdc
    db $00,$22,$73,$ef,$3a,$0c,$d0,$e6,$03,$fe,$03,$20,$47,$3a,$32,$c4 ; 9be0
    db $a7,$28,$0c,$21,$d2,$e6,$11,$c1,$9a,$af,$c5,$cd,$1c,$22,$c1,$e7 ; 9bf0
    db $26,$d0,$2e,$0c,$cb,$76,$28,$fc,$3a,$c7,$c4,$3c,$32,$c7,$c4,$e5 ; 9c00
    db $21,$98,$7e,$cd,$50,$20,$7e,$e1,$32,$18,$d0,$2a,$73,$ef,$2b,$22 ; 9c10
    db $73,$ef,$7c,$b5,$20,$be,$78,$c6,$2f,$32,$ed,$e3,$10,$b0,$3e,$10 ; 9c20
    db $32,$d0,$c4,$c9,$3a,$6f,$ed,$cb,$47,$28,$1a,$cb,$4f,$28,$16,$3a ; 9c30
    db $ff,$bf,$fe,$76,$20,$0f,$3a,$c1,$c4,$cb,$7f,$28,$08,$3a,$10,$d0 ; 9c40
    db $cb,$57,$28,$07,$c9,$3a,$10,$d0,$cb,$47,$c0,$3a,$32,$c4,$a7,$28 ; 9c50
    db $9e,$3d,$32,$32,$c4,$3a,$6f,$ed,$cb,$47,$28,$20,$cb,$4f,$28,$1c ; 9c60
    db $cb,$a7,$32,$6f,$ed,$af,$32,$69,$ef,$32,$6b,$ef,$32,$6e,$ef,$3e ; 9c70
    db $20,$32,$6f,$ef,$21,$db,$c4,$cd,$e8,$9c,$18,$1a,$cb,$9f,$32,$6f ; 9c80
    db $ed,$af,$32,$68,$ef,$32,$6a,$ef,$32,$6c,$ef,$3e,$20,$32,$6d,$ef ; 9c90
    db $21,$d7,$c4,$cd,$e8,$9c,$3a,$c1,$c4,$e6,$20,$07,$07,$07,$21,$28 ; 9ca0
    db $9a,$cd,$50,$20,$7e,$32,$71,$ed,$21,$00,$00,$22,$74,$ed,$cd,$5b ; 9cb0
    db $96,$3e,$10,$32,$d0,$c4,$06,$1e,$26,$d0,$2e,$0c,$cb,$76,$28,$fc ; 9cc0
    db $3a,$c7,$c4,$3c,$32,$c7,$c4,$e5,$21,$98,$7e,$cd,$50,$20,$7e,$e1 ; 9cd0
    db $32,$18,$d0,$e7,$10,$e6,$e1,$c9,$36,$00,$23,$36,$00,$23,$36,$00 ; 9ce0
    db $23,$36,$00,$c9 ; 9cf0
    assert $ == $9cf4
ShiftLower:
    call LowerBase
    ld de,LastLowRow
    add hl,de
    ld b,13
    ld a,($ed83)
.drop:
    bit 0,(hl)
    jr z,.hole
    dec a
.hole:
    inc hl
    djnz .drop
    ld ($ed83),a
    dec hl
    push hl
    pop de
    ld bc,13
    or a
    sbc hl,bc
    ld c,LastLowRow
    call ShiftGrid
    ld hl,($ed88)
    ld c,233               ; ShiftGrid leaves BC zero
    add hl,bc
    ld c,13
    jp ShiftGrid
    assert $ <= $9d24
    if $ < $9d24
        defs $9d24-$,0
    endif
    dw SUM9
    assert $ == $9d26

    assert $ == $9d26
; DetectDrain may have freed any slot. Promote a survivor to the
; primary slot if necessary before branching to the native split.
RefillBalls:
    ld hl,$0202
    ld ($c469),hl
    ld a,($c46b)
    or a
    jr nz,.primary
    ld hl,$c449
    ld de,$c4a9
    ld a,($c46c)
    or a
    jr z,.last
    xor a
    ld ($c46c),a
    jr .move
.last:
    ld hl,$c455
    ld de,$c4ad
    xor a
    ld ($c46d),a
.move:
    push de
    ld de,$c43d
    ld bc,12
    ldir
    pop hl
    push hl
    ld de,$c4a5
    ld c,4
    ldir
    pop hl
    call $0b2f
    inc a
    ld ($c46b),a
.primary:
    call BallCount
    cp 3
    ret nc
    cp 2
    jp z,AddThird
    push af
    jp $0a19
    defs $9d7b-$,0

ShadowFree:
    ld a,($c463)
    or a
    ret nz
    jp $0c91             ; C464 or C465 covers both transition states

DigitPair:
    call UpperDigits
    ld a,e
    jp StatTile
    assert $ <= $9d8d
    if $ < $9d8d
        defs $9d8d-$,$ff
    endif
; Round 32 in the native tile order. ExpandGrid decodes the copy spans.
Packed32:
    db $00,$b5,$01,$ff,$88,$02,$98,$0d,$0e,$0d,$96,$27,$12,$11,$11,$11
    db $94,$41,$16,$15,$84,$01,$92,$5b,$1a,$19,$86,$01,$91,$75,$1e,$1d
    db $87,$01,$84,$c1,$03,$88,$01,$9c,$ce,$7f
SpeedTip:
    db "   RACE THE CLOCK.",1,"    +10S PER MISS.",0
    defs $9dde-$,$ff
    assert $ == $9dde
    db $db,$00

    assert $ == $9de0
; Paint the five low rows on a respawn or player change. Tile address
; starts 36 bytes below the row-0 location. Reuse the stock tile pair writer.
RestoreLower:
    call LowerBase
    ld b,LowCells
    xor a
.next:
    bit 0,(hl)
    jr z,.skip
    push af
    push bc
    push hl
    ld hl,$ed83
    inc (hl)
    call LowTile
    ld de,$c96c
    call .paint
    pop hl
    pop bc
    pop af
.skip:
    inc a
    inc hl
    djnz .next
    ret
.paint:
    push af
    jp $5684
LowTile:
    call $5aca
    ld bc,36
    add hl,bc
    ld a,d
    add a,18
    ld d,a
    ret
    assert $ <= $9e14
    if $ < $9e14
        defs $9e14-$,$ff
    endif
    assert $ == $9e14

    assert $ == $9e14
; Duplicate only the primary ball into the vacant slot. The second
; survivor keeps its position, direction, speed and fractional travel.
AddThird:
    ld a,($c46c)
    or a
    ld de,$c449
    ld hl,$c4a9
    ld ix,$c46c
    jr z,.clone
    ld de,$c455
    ld hl,$c4ad
    inc ix
.clone:
    ld (ix+0),1
    push hl
    push de
    ld hl,$c43d
    ld bc,12
    ldir
    pop hl
    inc hl
    inc hl
    inc hl
    ld a,(hl)
    inc a
    and 7
    jr nz,.right
    dec (hl)
    jr .sprite
.right:
    inc (hl)
.sprite:
    pop de
    ld hl,$c4a5
    ld bc,4
    ldir
    ret

CountShot:
    ld ($c4c0),a         ; fire accepted, one sprite with two beams
    ld a,(Race)
    or a
    ret z
    push bc
    push de
    push hl
    ld bc,$9999
    call ChangeStock
    pop hl
    pop de
    pop bc
    jp RefreshAmmo

ResetPowers:
    ld a,(Race)
    or a
    jr z,.done
    xor a
    ld (Shots),a
    ld (PreviewBase),a
.done:
    jp $5482
NextFaces:
    db $9b,$31,$a3,$11,$ab,$41,$9b,$21
    assert $ <= $9e85
    if $ < $9e85
        defs $9e85-$,$ff
    endif
; Round 33 in the native tile order. ExpandGrid decodes the copy spans.
Packed33:
    db $00,$b6,$01,$19,$19,$85,$05,$86,$0c,$83,$01,$85,$05,$8b,$0d,$1a
    db $83,$20,$85,$07,$03,$03,$19,$84,$20,$85,$26,$8b,$0d,$86,$0e,$1a
    db $83,$28,$85,$27,$87,$1b,$1a,$83,$8e,$85,$27,$8a,$4e,$1a,$88,$0d
    db $88,$1b,$85,$5a,$8a,$28,$87,$c0,$85,$68,$89,$cc,$83,$75,$8b,$d8
    db $03,$86,$e4,$7f
    assert $ == $9ec9
    db $21,$d5,$9e,$11,$79,$ef,$01

    db $23,$00,$ed,$b0,$c9,$00,$50,$00,$05,$53,$53,$42,$00,$45,$00,$04 ; 9ed0
    db $53,$4e,$44,$00,$40,$00,$03,$54,$4f,$52,$00,$35,$00,$02,$4f,$4e ; 9ee0
    db $4a,$00,$30,$00,$01,$41,$4b,$52,$3a,$66,$ef,$a7,$28,$14,$3e,$10 ; 9ef0
    db $32,$d5,$c4,$cd,$90,$a4,$cd,$9c,$a4,$e7,$3e,$01,$32,$d5,$c4,$32 ; 9f00
    db $d0,$c4,$3a,$66,$ef,$a7,$28,$04,$06,$09,$18,$02,$06,$06,$fd,$21 ; 9f10
    db $f2,$9f ; 9f20
    assert $ == $9f22
    jp TableDispatch
    assert $ == $9f25
; ScoreBank also identifies the active table during attract. EF66 is
; zero on the interactive initials screen, which has a second heading.
RankColumns:
    ld a,(ScoreBank)
    dec a
    ld hl,$a0c2
    call z,ProgressColumns
    ld a,($ef66)
    or a
    jr nz,.rows
    ld de,$e618
    ld c,$10
    call $a40d
    ld hl,$a097
    ld c,$08
    ld de,$e652
    call $a40d
    ld a,(ScoreBank)
    dec a
    call nz,ClassicFooter
.rows:
    ld a,(ScoreBank)
    dec a
    ld hl,$e5e8
    jr nz,.scores
    ld hl,$e528
.scores:
    ld de,$ef79
    ld b,5
    assert $ == $9f60
    db $c5,$d5,$e5,$e5,$cd,$39,$a4,$e1,$36,$00,$23,$11,$80,$01,$b7,$ed ; 9f60
    db $52,$36,$30,$2b,$36,$00,$e1,$d1,$23,$23,$23,$23,$3e,$07,$cd,$ea ; 9f70
    db $a3,$c1,$10,$dc ; 9f80
    assert $ == $9f84
; The round field stays in each seven-byte record for insertion and
; swapping. Classic and Speed Mode draw the number or ALL for nonempty rows.
RankRounds:
    ld a,(ScoreBank)
    dec a
    jr z,$9fc4
    ld b,5
    ld iy,$e328
    ld hl,$ef7c
.row:
    push bc
    push hl
    ld a,(hl)
    or a
    jr z,.next
    cp $ff
    jr nz,.number
    push iy
    pop de
    dec de
    dec de
    ld hl,$a093
    ld a,$42
    call $a3ea
    ld c,$10
    call $a40d
    jr .next
.number:
    call $a52b
.next:
    pop hl
    ld a,7
    call $a3f2
    ld de,4
    add iy,de
    pop bc
    djnz .row
    assert $ <= $9fc4
    if $ < $9fc4
        defs $9fc4-$,$ff
    endif
    assert $ == $9fc4
    db $06,$05,$21,$7d,$ef,$11,$28,$e2,$c5,$e5,$d5,$06 ; 9fc4
    db $03,$af,$12,$13,$7e,$12,$3e,$41,$cd,$f9,$a3,$23,$10,$f3,$d1,$e1 ; 9fd0
    db $c1,$13,$13,$13,$13,$3e,$07,$cd,$f2,$a3,$10,$e0,$3a,$66,$ef,$a7 ; 9fe0
    db $c8,$c9,$64,$e5,$26,$a0,$10,$e8,$e6,$37,$a0,$00,$ec,$e6,$3b,$a0 ; 9ff0
    db $00,$f0,$e6,$3f,$a0,$00,$f4,$e6,$43,$a0,$00,$f8,$e6,$47,$a0,$00 ; a000
    db $d0,$e5,$4b,$a0,$10,$14,$e7,$5d,$a0,$10,$58,$e6,$78,$a0,$10,$06 ; a010
    db $42,$45,$53,$54,$20,$35,$10,$53,$43,$4f,$52,$45,$20,$52,$4f,$55 ; a020
    db $4e,$44,$20,$4e,$41,$4d,$45,$03,$31,$53,$54,$03,$32,$4e,$44,$03 ; a030
    db $33,$52,$44,$03,$34,$54,$48,$03,$35,$54,$48,$11,$54,$48,$45,$20 ; a040
    db $46,$4f,$4c,$4c,$4f,$57,$49,$4e,$47,$20,$41,$52,$45,$1a,$54,$48 ; a050
    db $45,$20,$52,$45,$43,$4f,$52,$44,$53,$20,$4f,$46,$20,$54,$48,$45 ; a060
    db $20,$42,$52,$41,$56,$45,$53,$54,$14,$46,$49,$47,$48,$54,$45,$52 ; a070
    db $53,$20,$4f,$46,$20,$41,$52,$4b,$41,$4e,$4f,$49,$44,$05,$52,$4f ; a080
    db $55,$4e,$44,$03,$41,$4c,$4c,$15,$45,$4e,$54,$45,$52,$20,$59,$4f ; a090
    db $55,$52,$20,$49,$4e,$49,$54,$49,$41,$4c,$53,$20,$21,$14,$45,$4e ; a0a0
    db $54,$45,$52,$20,$32,$55,$50,$20,$49,$4e,$49,$54,$49,$41,$4c,$53 ; a0b0
    db $20,$21,$11,$53,$43,$4f,$52,$45,$20,$52,$4f,$55,$4e,$44,$20,$20 ; a0c0
    db $4e,$41,$4d,$45,$21,$d7,$c4,$11,$9c,$ef,$01,$03,$00,$ed,$b0,$21 ; a0d0
    db $db,$c4,$11,$a0,$ef,$01,$03,$00,$ed,$b0,$21,$72,$ed,$7e,$47,$3a ; a0e0
    db $ef,$ef,$fe,$01,$20,$06,$06,$fe,$af,$32,$ef,$ef,$78,$3c,$32,$9f ; a0f0
    db $ef,$32,$a3,$ef,$3e,$00,$32,$a9,$ef,$af,$32,$aa,$ef,$32,$ab,$ef ; a100
    db $32,$a7,$ef,$32,$ad,$ef,$32,$ae,$ef,$3a,$c4,$c4,$32,$af,$ef,$3e ; a110
    db $ff,$32,$c4,$c4,$e7,$3a,$7c,$c4,$32,$a4,$ef
    assert $ == $a12b
    call RankResult
    assert $ == $a12e
    db $3a,$a5
    db $ef,$fe,$05,$ca,$96,$a3,$c3,$9d,$a1,$3a,$6f,$ed,$21,$9c,$ef,$cb ; a130
    db $4f,$28,$03,$21,$a0,$ef,$06,$05,$11,$95,$ef,$cd,$53,$a5,$fe,$01 ; a140
    db $28,$0c,$e5,$eb,$11,$07,$00,$b7,$ed,$52,$eb,$e1,$10,$ed,$21,$a5 ; a150
    db $ef,$70,$78,$fe,$05,$c8,$fe,$04,$28,$1d,$2f,$e6,$03,$3c,$06,$07 ; a160
    db $cd,$7a,$a4,$e5,$c1,$21,$94,$ef,$11,$9b,$ef,$ed,$b8,$21,$03,$00 ; a170
    db $eb,$b7,$ed,$52,$eb,$18,$03,$11,$98,$ef,$3a,$6f,$ed,$21,$9f,$ef ; a180
    db $cb,$4f,$28,$03,$21,$a3,$ef,$01,$04,$00,$ed,$b8,$c9,$3e,$0f,$cd ; a190
    db $ae,$67,$3e,$01,$32,$ae,$ef,$3a,$a5,$ef,$06,$07,$cd,$7a,$a4,$11 ; a1a0
    db $7d,$ef,$19,$01,$03,$00,$3e,$20,$cd,$a8,$a4,$3e,$10,$32,$d5,$c4 ; a1b0
    db $cd,$90,$a4,$cd,$9c,$a4,$e7,$3e,$01,$32,$d5,$c4,$cd,$f8,$9e,$cd ; a1c0
    db $9d,$a3,$3a,$6f,$ed,$11,$9c,$ef,$cb,$4f,$28,$03,$11,$a0,$ef ; a1d0
    assert $ == $a1df
    ld hl,$e69c
    call RecordKind
    or a
    call EntryDispatch
    jr nz,$a234
    jr $a1ef
    dw SUM10
    assert $ <= $a1ef
    if $ < $a1ef
        defs $a1ef-$,0
    endif
    assert $ == $a1ef
    db $3a ; a1ef
    db $6f,$ed,$21,$9f,$ef,$cb,$4f,$28,$03,$21,$a3,$ef,$3a,$ef,$ef,$fe ; a1f0
    db $01,$20,$07,$3e,$ff,$77,$af,$32,$ef,$ef,$7e,$fd,$21,$dc,$e3,$fe ; a200
    db $ff,$20,$1e,$f5,$c5,$d5,$e5,$fd,$2b,$fd,$2b,$21,$93,$a0,$fd,$e5 ; a210
    db $d1,$3e,$42,$cd,$ea,$a3,$0e,$10,$cd,$0d,$a4,$e1,$d1,$c1,$f1,$18 ; a220
    db $03,$cd,$2b,$a5,$af,$32,$a7,$ef,$32,$a6,$ef,$32,$ac,$ef,$01,$58 ; a230
    db $02,$3e,$04,$df,$0b,$79,$b0,$ca,$42,$a3,$3a,$ad,$ef,$fe,$00,$20 ; a240
    db $09,$21,$c2,$01,$b7,$ed,$42,$ca,$42,$a3,$cd,$b0,$a4,$3a,$ac,$ef ; a250
    db $3c,$32,$ac,$ef,$fe,$04,$20,$1d,$af,$32,$ac,$ef,$21,$a4,$ef,$3e ; a260
    db $fc,$a6,$77,$3a,$7c,$c4,$e6,$fc,$96,$28,$0a,$cb,$7f,$3a,$7c,$c4 ; a270
    db $77,$20,$31,$18,$41,$21,$a4,$ef,$3a,$7c,$c4,$77,$3a,$6f,$ed,$21 ; a280
    db $10,$d0,$cb,$4f,$28,$14,$3a,$ff,$bf,$fe,$76,$20,$0d,$3a,$c1,$c4 ; a290
    db $cb,$7f,$28,$06,$cb,$56,$28,$30,$18,$04,$cb,$46,$28,$2a,$af,$32 ; a2a0
    db $a8,$ef,$18,$6d,$3e,$01,$32,$ad,$ef,$21,$a7,$ef,$35,$7e,$fe,$ff ; a2b0
    db $20,$5f,$36,$1c,$18,$5b,$3e,$01,$32,$ad,$ef,$21,$a7,$ef,$34,$7e ; a2c0
    db $fe,$1d,$20,$4d,$36,$00,$18,$49,$3e,$01,$32,$ad,$ef,$21,$a8,$ef ; a2d0
    db $cb,$46,$c2,$21,$a3,$cb,$c6,$3a,$a6,$ef,$cd,$87,$a4,$21,$9c,$e2 ; a2e0
    db $b7,$ed,$52,$36,$10,$3a,$a5,$ef,$c5,$06,$07,$cd,$7a,$a4,$c1,$11 ; a2f0
    db $7d,$ef,$19,$3a,$a6,$ef,$cd,$f2,$a3,$3a,$a7,$ef,$11,$cd,$a3,$cd ; a300
    db $ea,$a3,$1a,$77,$af,$32,$a7,$ef,$21,$a6,$ef,$34,$7e,$fe,$03,$28 ; a310
    db $21,$3a,$a6,$ef,$cd,$87,$a4,$21,$9c,$e2,$23,$b7,$ed,$52,$3a,$a7 ; a320
    db $ef,$11,$cd,$a3,$cd,$ea,$a3,$1a,$77,$2b,$3a,$a9,$ef,$77,$23,$c3 ; a330
    db $41,$a2,$e7,$3a,$a5,$ef,$06,$07,$cd,$7a,$a4,$11,$7d,$ef,$19,$7e ; a340
    db $fe,$53,$20,$14,$23,$7e,$fe,$45,$20,$0e,$23,$7e,$fe,$58,$20,$08 ; a350
    db $36,$21,$2b,$36,$20,$2b,$36,$48,$cd,$f8,$9e,$01,$3c,$00,$3e,$02 ; a360
    db $df,$cd,$9d,$a3,$0b,$78,$b1,$20,$f5,$3e,$0e,$cd,$ae,$67,$cd,$9d ; a370
    db $a3,$af,$32,$a5,$ef,$3e,$78,$df,$3e,$10,$32,$d5,$c4,$cd,$90,$a4 ; a380
    db $e7,$3e,$01,$32,$d5,$c4,$3a,$af,$ef,$32,$c4,$c4,$c9,$3a,$a5,$ef ; a390
    db $87,$87,$21,$e8,$e6,$cd,$f2,$a3,$06,$18,$36,$10,$3e,$40,$cd,$04 ; a3a0
    db $a4,$10,$f7,$c9,$3a,$a5,$ef,$87,$87,$21,$e8,$e6,$cd,$f2,$a3,$06 ; a3b0
    db $18,$3a,$a9,$ef,$77,$3e,$40,$cd,$04,$a4,$10,$f5,$c9,$41,$42,$43 ; a3c0
    db $44,$45,$46,$47,$48,$49,$4a,$4b,$4c,$4d,$4e,$4f,$50,$51,$52,$53 ; a3d0
    db $54,$55,$56,$57,$58,$59,$5a,$2e,$21,$20,$e5,$26,$00,$6f,$19,$eb ; a3e0
    db $e1,$c9,$d5,$16,$00,$5f,$19,$d1,$c9,$e5,$eb,$16,$00,$5f,$b7,$ed ; a3f0
    db $52,$eb,$e1,$c9,$d5,$16,$00,$5f,$b7,$ed,$52,$d1,$c9,$46,$23,$79 ; a400
    db $12,$13,$7e,$12,$23,$3e,$41,$cd,$f9,$a3,$10,$f3,$c9,$c5,$fd,$5e ; a410
    db $00,$fd,$56,$01,$fd,$6e,$02,$fd,$66,$03,$fd,$4e,$04,$cd,$0d,$a4 ; a420
    db $c1,$11,$05,$00,$fd,$19,$10,$e5,$c9,$0e,$30,$06,$03,$e5,$36,$00 ; a430
    db $23,$1a,$cb,$3f,$cb,$3f,$cb,$3f,$cb,$3f,$81,$77,$3e,$41,$cd,$04 ; a440
    db $a4,$36,$00,$23,$1a,$e6,$0f,$81,$77,$3e,$41,$cd,$04,$a4,$13,$10 ; a450
    db $dd,$e1,$23,$06,$06,$7e,$b9,$c0,$1e,$20,$79,$fe,$30,$28,$02,$1e ; a460
    db $60,$73,$3e,$40,$cd,$04,$a4,$10,$ec,$c9,$d5,$26,$00,$2e,$00,$16 ; a470
    db $00,$5f,$19,$10,$fd,$d1,$c9,$c5,$06,$40,$cd,$7a,$a4,$eb,$c1,$c9 ; a480
    db $21,$00,$e0,$01,$fe,$07,$3e,$20,$cd,$a8,$a4,$c9,$21,$00,$e8,$01 ; a490
    db $3f,$00,$3e,$00,$cd,$a8,$a4,$c9,$0b,$e5,$d1,$13,$77,$ed,$b0,$c9 ; a4a0
    db $f5,$e5,$21,$aa,$ef,$34,$7e,$fe,$02,$20,$1f,$af,$77,$21,$ab,$ef ; a4b0
    db $34,$7e,$fe,$01,$28,$06,$fe,$02,$28,$09,$18,$0e,$3e,$00,$32,$a9 ; a4c0
    db $ef,$18,$07,$3e,$08,$32,$a9,$ef,$af,$77,$e1,$f1,$c9,$f5,$e5,$21 ; a4d0
    db $aa,$ef,$34,$7e,$fe,$02,$20,$40,$af,$77,$21,$ab,$ef,$34,$7e,$fe ; a4e0
    db $01,$28,$12,$fe,$02,$28,$15,$fe,$03,$28,$18,$fe,$04,$28,$1b,$fe ; a4f0
    db $05,$28,$1e,$18,$23,$3e,$00,$32,$a9,$ef,$18,$1c,$3e,$08,$32,$a9 ; a500
    db $ef,$18,$15,$3e,$18,$32,$a9,$ef,$18,$0e,$3e,$20,$32,$a9,$ef,$18 ; a510
    db $07,$3e,$28,$32,$a9,$ef,$af,$77,$e1,$f1,$c9,$06,$ff,$d6,$0a,$04 ; a520
    db $30,$fb,$c6,$0a,$4f,$c5,$3e,$30,$81,$4f,$fd,$71,$c1,$fd,$36,$c0 ; a530
    db $00,$c1,$48,$79,$fe,$00,$c8,$3e,$30,$81,$4f,$fd,$71,$01,$fd,$36 ; a540
    db $00,$00,$c9,$c5,$e5,$d5,$06,$03,$cd,$67,$a5,$fe,$02,$20,$04,$13 ; a550
    db $23,$10,$f5,$d1,$e1,$c1,$c9,$1a,$be,$3e,$00,$28,$03,$30,$02,$c9 ; a560
    db $3c,$3c,$c9,$79,$06,$05,$3e,$0a,$cd,$ae,$67,$3e,$07,$f7,$e7,$e7 ; a570
    db $af,$32,$ef,$ef,$cd,$17,$21,$cd,$d0,$21,$3e,$01,$32,$d5,$c4,$cd ; a580
    db $d9,$a5,$cd,$35,$a6,$cd,$3f,$a6,$cd,$4b,$a6,$3e,$14,$df,$cd,$9e ; a590
    db $a7,$3e,$07,$cf,$e7,$c9,$06,$05,$3e,$07,$f7,$e7,$cd,$d9,$a5,$cd ; a5a0
    db $d0,$21,$3e,$01,$32,$ee,$ef,$32,$ef,$ef,$cd,$35,$a6,$cd,$45,$a6 ; a5b0
    db $cd,$be,$aa,$cd,$a8,$aa,$cd,$64,$a6,$3e,$14,$df,$cd,$9e,$a7,$3e ; a5c0
    db $01,$32,$d5,$c4,$3e,$07,$cf,$e7,$c9,$3a,$7b,$c4,$cb,$f7,$cb,$ef ; a5d0
    db $32,$7b,$c4,$af,$32,$b3,$ef,$32,$b4,$ef,$32,$b0,$ef,$32,$b1,$ef ; a5e0
    db $32,$b2,$ef,$32,$ed,$ef,$32,$ee,$ef,$32,$b5,$ef,$32,$b6,$ef,$32 ; a5f0
    db $b7,$ef,$32,$b8,$ef,$32,$b9,$ef,$32,$ba,$ef,$32,$bb,$ef,$32,$bc ; a600
    db $ef,$32,$e4,$ef,$32,$e5,$ef,$32,$e6,$ef,$32,$e7,$ef,$32,$e8,$ef ; a610
    db $32,$e9,$ef,$32,$ea,$ef,$32,$eb,$ef,$32,$ec,$ef,$32,$f2,$ef,$3e ; a620
    db $45,$32,$f1,$ef,$c9,$cd,$5e,$a8,$cd,$e8,$a9,$cd,$6d,$a8,$c9,$3e ; a630
    db $01,$32,$00,$ec,$c9,$3e,$04,$32,$f0,$ef,$c9,$cd,$a3,$a6,$cd,$e9 ; a640
    db $a6,$cd,$74,$a7,$3a,$b3,$ef,$fe,$1b,$c8,$3a,$ed,$ef,$fe,$01,$3e ; a650
    db $01,$df,$18,$e7,$3a,$00,$ec,$fe,$00,$20,$1c,$3a,$f0,$ef,$fe,$07 ; a660
    db $28,$15,$21,$f1,$ef,$34,$3e,$50,$be,$20,$0c,$af,$77,$3a,$f0,$ef ; a670
    db $32,$00,$ec,$3c,$32,$f0,$ef,$cd,$c5,$a6,$cd,$22,$a7,$cd,$5b,$a7 ; a680
    db $cd,$74,$a7,$3a,$ed,$ef,$fe,$01,$3a,$b3,$ef,$fe,$38,$c8,$3e,$01 ; a690
    db $df,$18,$c1,$3a,$b0,$ef,$47,$3a,$b3,$ef,$3a,$b3,$ef,$fe,$03,$20 ; a6a0
    db $02,$cb,$d0,$3a,$b3,$ef,$fe,$00,$20,$06,$cb,$e0,$af,$32,$e6,$ef ; a6b0
    db $78,$32,$b0,$ef,$c9,$3a,$b1,$ef,$47,$3a,$b3,$ef,$fe,$00,$20,$02 ; a6c0
    db $cb,$f0,$3a,$b3,$ef,$fe,$02,$20,$02,$cb,$d0,$3a,$b3,$ef,$fe,$10 ; a6d0
    db $20,$02,$cb,$e8,$78,$32,$b1,$ef,$c9,$3a,$b0,$ef,$cb,$47,$c4,$2a ; a6e0
    db $ab,$3a,$b0,$ef,$cb,$4f,$c4,$76,$ae,$3a,$b0,$ef,$cb,$57,$c4,$26 ; a6f0
    db $ba,$3a,$b0,$ef,$cb,$5f,$c4,$d1,$b3,$3a,$b0,$ef,$cb,$67,$c4,$b0 ; a700
    db $a7,$3a,$b0,$ef,$cb,$6f,$c4,$bb,$af,$3a,$b0,$ef,$cb,$77,$c4,$fa ; a710
    db $a9,$c9,$3a,$b1,$ef,$cb,$47,$c4,$2a,$ab,$3a,$b1,$ef,$cb,$4f,$c4 ; a720
    db $76,$ae,$3a,$b1,$ef,$cb,$57,$c4,$26,$ba,$3a,$b1,$ef,$cb,$5f,$c4 ; a730
    db $d1,$b3,$3a,$b1,$ef,$cb,$67,$c4,$b0,$a7,$3a,$b1,$ef,$cb,$6f,$c4 ; a740
    db $bb,$af,$3a,$b1,$ef,$cb,$77,$c4,$fa,$a9,$c9,$3a,$b2,$ef,$cb,$47 ; a750
    db $c4,$b2,$ab,$3a,$b2,$ef,$cb,$4f,$c4,$d5,$ab,$3a,$b2,$ef,$cb,$57 ; a760
    db $c4,$76,$ac,$c9,$3a,$ee,$ef,$fe,$01,$28,$0c,$3a,$b4,$ef,$3c,$32 ; a770
    db $b4,$ef,$fe,$10,$c0,$18,$0a,$3a,$b4,$ef,$3c,$32,$b4,$ef,$fe,$10 ; a780
    db $c0,$3e,$00,$32,$b4,$ef,$3a,$b3,$ef,$3c,$32,$b3,$ef,$c9,$cd,$17 ; a790
    db $21,$cd,$d0,$21,$3a,$7b,$c4,$cb,$b7,$cb,$af,$32,$7b,$c4,$e7,$c9 ; a7a0
    db $3a,$e6,$ef,$fe,$00,$20,$09,$3e,$04,$32,$bb,$ef,$21,$e6,$ef,$34 ; a7b0
    db $21,$bb,$ef,$35,$7e,$fe,$02,$28,$0d,$fe,$00,$28,$01,$c9,$36,$04 ; a7c0
    db $dd,$21,$30,$a8,$18,$04,$dd,$21,$02,$a8,$21,$e6,$ef,$34,$dd,$7e ; a7d0
    db $00,$fe,$ff,$c8,$11,$00,$e0,$dd,$66,$00,$dd,$6e,$01,$19,$dd,$7e ; a7e0
    db $02,$07,$07,$07,$47,$7e,$e6,$07,$b0,$77,$dd,$23,$dd,$23,$dd,$23 ; a7f0
    db $18,$dc,$04,$34,$1d,$04,$36,$1d,$04,$38,$1d,$04,$6e,$1d,$04,$70 ; a800
    db $1d,$05,$6e,$1d,$05,$ae,$1d,$06,$f0,$1d,$06,$f2,$1d,$06,$f4,$1d ; a810
    db $06,$f6,$1d,$07,$30,$1d,$07,$32,$1d,$07,$34,$1d,$07,$36,$1d,$ff ; a820
    db $04,$34,$17,$04,$36,$17,$04,$38,$17,$04,$6e,$17,$04,$70,$17,$05 ; a830
    db $6e,$17,$05,$ae,$17,$06,$f0,$17,$06,$f2,$17,$06,$f4,$17,$06,$f6 ; a840
    db $17,$07,$30,$17,$07,$32,$17,$07,$34,$17,$07,$36,$17,$ff,$21,$e0 ; a850
    db $57,$cd,$d1,$20,$22,$c6,$ef,$dd,$21,$b0,$a8,$18,$0f,$21,$e0,$57 ; a860
    db $cd,$d1,$20,$22,$c6,$ef,$dd,$21,$da,$a8,$18,$00,$dd,$56,$04,$dd ; a870
    db $5e,$05,$7a,$fe,$ff,$c8,$2a,$c6,$ef,$19,$3e,$e0,$dd,$46,$02,$dd ; a880
    db $4e,$03,$e5,$21,$00,$e0,$dd,$56,$00,$dd,$5e,$01,$19,$eb,$e1,$cd ; a890
    db $55,$22,$dd,$23,$dd,$23,$dd,$23,$dd,$23,$dd,$23,$dd,$23,$18,$cc ; a8a0
    db $00,$84,$0c,$0c,$00,$00,$03,$84,$0c,$0c,$00,$00,$06,$84,$0c,$04 ; a8b0
    db $00,$00,$00,$9c,$0c,$0c,$00,$00,$03,$9c,$0c,$0c,$00,$00,$06,$9c ; a8c0
    db $0c,$04,$00,$00,$ff,$ff,$ff,$ff,$ff,$ff,$00,$b4,$06,$01,$00,$00 ; a8d0
    db $00,$f4,$06,$01,$00,$0c,$01,$34,$06,$01,$00,$18,$01,$72,$01,$01 ; a8e0
    db $00,$2f,$01,$74,$06,$01,$00,$24,$01,$b2,$01,$01,$00,$3b,$01,$b4 ; a8f0
    db $06,$01,$00,$30,$01,$f4,$06,$01,$00,$3c,$02,$34,$06,$01,$00,$48 ; a900
    db $02,$76,$05,$01,$00,$55,$02,$b6,$05,$01,$00,$61,$02,$fc,$02,$01 ; a910
    db $00,$70,$03,$3c,$02,$01,$00,$7c,$03,$7a,$03,$01,$00,$87,$03,$ba ; a920
    db $03,$01,$00,$03,$03,$fa,$03,$01,$00,$0f,$04,$3c,$02,$01,$00,$1c ; a930
    db $04,$7a,$03,$01,$00,$27,$04,$b6,$05,$01,$00,$31,$04,$f8,$04,$01 ; a940
    db $00,$3e,$05,$38,$04,$01,$00,$4a,$05,$78,$04,$01,$00,$56,$05,$b6 ; a950
    db $05,$01,$00,$61,$05,$f6,$05,$01,$00,$6d,$06,$36,$05,$01,$00,$79 ; a960
    db $06,$76,$05,$01,$00,$85,$06,$b6,$05,$01,$00,$01,$06,$f8,$04,$01 ; a970
    db $00,$0e,$07,$38,$04,$01,$00,$1a,$07,$74,$06,$01,$00,$24,$01,$66 ; a980
    db $01,$01,$00,$29,$01,$a6,$02,$01,$00,$35,$01,$e6,$01,$01,$00,$41 ; a990
    db $04,$e6,$01,$01,$00,$35,$04,$a6,$01,$01,$00,$41,$05,$26,$01,$01 ; a9a0
    db $00,$4d,$05,$66,$01,$01,$00,$59,$05,$a6,$02,$01,$00,$65,$05,$e6 ; a9b0
    db $03,$01,$00,$71,$06,$26,$02,$01,$00,$7d,$06,$66,$03,$01,$00,$89 ; a9c0
    db $06,$a6,$03,$01,$00,$05,$06,$e6,$04,$01,$00,$11,$07,$26,$05,$01 ; a9d0
    db $00,$1d,$ff,$ff,$ff,$ff,$ff,$ff,$21,$40,$43,$cd,$d1,$20,$3e,$e8 ; a9e0
    db $11,$66,$e1,$01,$18,$0b,$cd,$55,$22,$c9,$3a,$e9,$ef,$fe,$00,$20 ; a9f0
    db $25,$cd,$be,$aa,$dd,$21,$9f,$aa,$dd,$22,$d4,$ef,$3e,$1e,$32,$bd ; aa00
    db $ef,$3e,$0c,$32,$d8,$ef,$3a,$ee,$ef,$fe,$01,$20,$05,$3e,$04,$32 ; aa10
    db $d8,$ef,$21,$e9,$ef,$34,$21,$bd,$ef,$35,$7e,$fe,$00,$c0,$3a,$d8 ; aa20
    db $ef,$77,$21,$66,$e1,$22,$d6,$ef,$01,$18,$0b,$dd,$2a,$d4,$ef,$dd ; aa30
    db $7e,$00,$fe,$ff,$20,$2a,$dd,$21,$9f,$aa,$3a,$ee,$ef,$fe,$01,$28 ; aa40
    db $0d,$3a,$d8,$ef,$3d,$fe,$06,$38,$11,$32,$d8,$ef,$18,$12,$3a,$d8 ; aa50
    db $ef,$3c,$fe,$0c,$d0,$32,$d8,$ef,$18,$06,$3e,$01,$32,$ed,$ef,$c9 ; aa60
    db $c5,$dd,$7e,$00,$07,$07,$07,$47,$7e,$e6,$07,$b0,$77,$23,$23,$c1 ; aa70
    db $10,$ee,$2a,$d6,$ef,$11,$40,$00,$19,$22,$d6,$ef,$06,$0b,$0d,$20 ; aa80
    db $df,$dd,$23,$dd,$22,$d4,$ef,$c5,$d5,$cd,$6d,$a8,$d1,$c1,$c9,$13 ; aa90
    db $14,$15,$16,$15,$14,$13,$1d,$ff,$21,$80,$4b,$cd,$d1,$20,$11,$a8 ; aaa0
    db $00,$19,$11,$68,$e3,$3e,$e8,$01,$06,$04,$cd,$55,$22,$c9,$dd,$21 ; aab0
    db $ea,$aa,$21,$60,$5c,$cd,$d1,$20,$dd,$7e,$00,$fe,$ff,$c8,$dd,$56 ; aac0
    db $02,$dd,$5e,$03,$19,$dd,$46,$00,$dd,$4e,$01,$1e,$1d,$cd,$d3,$bd ; aad0
    db $dd,$23,$dd,$23,$dd,$23,$dd,$23,$18,$d8,$04,$34,$00,$01,$04,$36 ; aae0
    db $00,$02,$04,$38,$00,$03,$04,$6e,$00,$05,$04,$70,$00,$06,$05,$6e ; aaf0
    db $00,$00,$05,$ae,$00,$04,$06,$f0,$00,$08,$06,$f2,$00,$09,$06,$f4 ; ab00
    db $00,$0a,$06,$f6,$00,$0b,$07,$30,$00,$0c,$07,$32,$00,$0d,$07,$34 ; ab10
    db $00,$0e,$07,$36,$00,$0f,$ff,$ff,$ff,$ff,$3a,$e5,$ef,$fe,$09,$20 ; ab20
    db $25,$3a,$b0,$ef,$cb,$87,$cb,$f7,$cb,$a7,$32,$b0,$ef,$3a,$ee,$ef ; ab30
    db $fe,$01,$c0,$3a,$b1,$ef,$cb,$e7,$cb,$87,$cb,$b7,$32,$b1,$ef,$cd ; ab40
    db $e8,$a9,$cd,$6d,$a8,$c9,$3a,$e5,$ef,$fe,$00,$20,$1d,$3e,$03,$32 ; ab50
    db $b6,$ef,$21,$80,$4b,$cd,$d1,$20,$3a,$ee,$ef,$fe,$01,$20,$04,$11 ; ab60
    db $a8,$00,$19,$22,$be,$ef,$21,$e5,$ef,$34,$3a,$b6,$ef,$3d,$32,$b6 ; ab70
    db $ef,$fe,$00,$c0,$3e,$03,$32,$b6,$ef,$21,$e5,$ef,$34,$2a,$be,$ef ; ab80
    db $11,$68,$e3,$3e,$e8,$01,$06,$04,$cd,$55,$22,$eb,$3a,$ee,$ef,$fe ; ab90
    db $01,$20,$0b,$e5,$cd,$be,$aa,$e1,$11,$30,$00,$b7,$ed,$52,$22,$be ; aba0
    db $ef,$c9,$3a,$eb,$ef,$fe,$00,$20,$3d,$3e,$05,$32,$b7,$ef,$21,$80 ; abb0
    db $51,$cd,$d1,$20,$22,$da,$ef,$21,$eb,$ef,$34,$dd,$21,$55,$ac,$dd ; abc0
    db $22,$dc,$ef,$18,$21,$3a,$eb,$ef,$fe,$00,$20,$1a,$3e,$05,$32,$b7 ; abd0
    db $ef,$21,$80,$51,$cd,$d1,$20,$22,$da,$ef,$21,$eb,$ef,$34,$dd,$21 ; abe0
    db $64,$ac,$dd,$22,$dc,$ef,$3a,$b7,$ef,$3d,$32,$b7,$ef,$fe,$00,$c0 ; abf0
    db $dd,$2a,$dc,$ef,$dd,$7e,$00,$fe,$ff,$20,$0e,$3a,$b2,$ef,$cb,$8f ; ac00
    db $32,$b2,$ef,$3e,$01,$32,$ed,$ef,$c9,$dd,$7e,$00,$fe,$ef,$20,$0b ; ac10
    db $3a,$b2,$ef,$cb,$87,$cb,$d7,$32,$b2,$ef,$c9,$dd,$7e,$02,$32,$b7 ; ac20
    db $ef,$21,$eb,$ef,$34,$2a,$da,$ef,$dd,$56,$00,$dd,$5e,$01,$19,$11 ; ac30
    db $68,$e3,$3e,$e8,$01,$06,$04,$cd,$55,$22,$dd,$23,$dd,$23,$dd,$23 ; ac40
    db $dd,$22,$dc,$ef,$c9,$00,$18,$05,$00,$30,$05,$00,$48,$05,$00,$60 ; ac50
    db $0a,$ef,$ef,$ff,$00,$60,$05,$00,$48,$05,$00,$30,$05,$00,$18,$05 ; ac60
    db $00,$00,$78,$ff,$ff,$ff,$3a,$ec,$ef,$fe,$00,$20,$21,$3e,$05,$32 ; ac70
    db $b8,$ef,$21,$40,$60,$cd,$ba,$20,$22,$de,$ef,$11,$36,$00,$19,$22 ; ac80
    db $e2,$ef,$21,$ec,$ef,$34,$dd,$21,$2d,$ae,$dd,$22,$e0,$ef,$3a,$b8 ; ac90
    db $ef,$3d,$32,$b8,$ef,$fe,$00,$c0,$21,$ec,$ef,$34,$dd,$2a,$e0,$ef ; aca0
    db $dd,$7e,$00,$fe,$ff,$20,$0f,$3a,$b2,$ef,$cb,$97,$cb,$cf,$32,$b2 ; acb0
    db $ef,$af,$32,$eb,$ef,$c9,$dd,$7e,$03,$32,$b8,$ef,$dd,$2a,$e0,$ef ; acc0
    db $16,$00,$dd,$5e,$00,$2a,$de,$ef,$19,$dd,$46,$01,$dd,$4e,$02,$1e ; acd0
    db $1e,$3e,$00,$cd,$b9,$bd,$16,$00,$dd,$5e,$00,$2a,$de,$ef,$19,$23 ; ace0
    db $dd,$46,$01,$dd,$7e,$02,$c6,$08,$4f,$1e,$1e,$3e,$01,$cd,$b9,$bd ; acf0
    db $16,$00,$dd,$5e,$00,$2a,$de,$ef,$19,$23,$23,$dd,$46,$01,$dd,$7e ; ad00
    db $02,$c6,$10,$4f,$1e,$1e,$3e,$02,$cd,$b9,$bd,$16,$00,$dd,$5e,$00 ; ad10
    db $2a,$de,$ef,$19,$23,$23,$23,$dd,$7e,$01,$c6,$f0,$47,$dd,$4e,$02 ; ad20
    db $1e,$1e,$3e,$03,$cd,$b9,$bd,$16,$00,$dd,$5e,$00,$2a,$de,$ef,$19 ; ad30
    db $23,$23,$23,$23,$dd,$7e,$01,$c6,$f0,$47,$dd,$7e,$02,$c6,$08,$4f ; ad40
    db $1e,$1e,$3e,$04,$cd,$b9,$bd,$16,$00,$dd,$5e,$00,$2a,$de,$ef,$19 ; ad50
    db $23,$23,$23,$23,$23,$dd,$7e,$01,$c6,$f0,$47,$dd,$7e,$02,$c6,$10 ; ad60
    db $4f,$1e,$1e,$3e,$05,$cd,$b9,$bd,$16,$00,$dd,$5e,$00,$2a,$e2,$ef ; ad70
    db $19,$dd,$46,$01,$dd,$4e,$02,$1e,$1e,$3e,$0a,$cd,$b9,$bd,$16,$00 ; ad80
    db $dd,$5e,$00,$2a,$e2,$ef,$19,$23,$dd,$46,$01,$dd,$7e,$02,$c6,$08 ; ad90
    db $4f,$1e,$1e,$3e,$0b,$cd,$b9,$bd,$16,$00,$dd,$5e,$00,$2a,$e2,$ef ; ada0
    db $19,$23,$23,$dd,$46,$01,$dd,$7e,$02,$c6,$10,$4f,$1e,$1e,$3e,$0c ; adb0
    db $cd,$b9,$bd,$16,$00,$dd,$5e,$00,$2a,$e2,$ef,$19,$23,$23,$23,$dd ; adc0
    db $7e,$01,$c6,$f0,$47,$dd,$4e,$02,$1e,$1e,$3e,$0d,$cd,$b9,$bd,$16 ; add0
    db $00,$dd,$5e,$00,$2a,$e2,$ef,$19,$23,$23,$23,$23,$dd,$7e,$01,$c6 ; ade0
    db $f0,$47,$dd,$7e,$02,$c6,$08,$4f,$1e,$1e,$3e,$0e,$cd,$b9,$bd,$16 ; adf0
    db $00,$dd,$5e,$00,$2a,$e2,$ef,$19,$23,$23,$23,$23,$23,$dd,$7e,$01 ; ae00
    db $c6,$f0,$47,$dd,$7e,$02,$c6,$10,$4f,$1e,$1e,$3e,$0f,$cd,$b9,$bd ; ae10
    db $dd,$23,$dd,$23,$dd,$23,$dd,$23,$dd,$22,$e0,$ef,$c9,$00,$80,$a0 ; ae20
    db $03,$06,$80,$a0,$03,$0c,$80,$a0,$03,$12,$80,$a0,$03,$18,$80,$a0 ; ae30
    db $03,$1e,$80,$a0,$03,$24,$80,$a0,$03,$2a,$80,$a0,$03,$30,$80,$a0 ; ae40
    db $0a,$2a,$80,$a0,$03,$24,$80,$a0,$03,$1e,$80,$a0,$03,$18,$80,$a0 ; ae50
    db $03,$12,$80,$a0,$03,$0c,$80,$a0,$03,$06,$80,$a0,$03,$00,$80,$a0 ; ae60
    db $0a,$00,$00,$00,$01,$ff,$3a,$e7,$ef,$fe,$00,$20,$2a,$3e,$02,$32 ; ae70
    db $00,$ec,$3e,$03,$32,$b5,$ef,$21,$e0,$5c,$cd,$ba,$20,$22,$cc,$ef ; ae80
    db $21,$e7,$ef,$34,$dd,$21,$84,$af,$3a,$ee,$ef,$fe,$01,$20,$04,$dd ; ae90
    db $21,$94,$af,$dd,$22,$ce,$ef,$3a,$b5,$ef,$3d,$32,$b5,$ef,$fe,$00 ; aea0
    db $c0,$3e,$03,$32,$b5,$ef,$21,$e7,$ef,$34,$dd,$2a,$ce,$ef,$dd,$7e ; aeb0
    db $00,$fe,$ff,$20,$14,$3a,$b0,$ef,$cb,$8f,$32,$b0,$ef,$3a,$b1,$ef ; aec0
    db $cb,$8f,$32,$b1,$ef,$cd,$97,$af,$c9,$dd,$2a,$ce,$ef,$16,$00,$dd ; aed0
    db $5e,$00,$2a,$cc,$ef,$19,$3e,$0b,$06,$70,$0e,$a4,$dd,$5e,$01,$cd ; aee0
    db $b9,$bd,$16,$00,$dd,$5e,$00,$2a,$cc,$ef,$19,$23,$06,$70,$0e,$ac ; aef0
    db $dd,$5e,$01,$3e,$0c,$cd,$b9,$bd,$16,$00,$dd,$5e,$00,$2a,$cc,$ef ; af00
    db $19,$23,$23,$3e,$0d,$06,$70,$0e,$b4,$dd,$5e,$01,$cd,$b9,$bd,$16 ; af10
    db $00,$dd,$5e,$00,$2a,$cc,$ef,$19,$23,$23,$23,$3e,$0e,$06,$80,$0e ; af20
    db $a4,$dd,$5e,$01,$cd,$b9,$bd,$16,$00,$dd,$5e,$00,$2a,$cc,$ef,$19 ; af30
    db $23,$23,$23,$23,$3e,$0f,$06,$80,$0e,$ac,$dd,$5e,$01,$cd,$b9,$bd ; af40
    db $16,$00,$dd,$5e,$00,$2a,$cc,$ef,$19,$23,$23,$23,$23,$23,$3e,$00 ; af50
    db $06,$80,$0e,$b4,$dd,$5e,$01,$cd,$b9,$bd,$dd,$23,$dd,$23,$3a,$ee ; af60
    db $ef,$fe,$01,$20,$08,$dd,$2b,$dd,$2b,$dd,$2b,$dd,$2b,$dd,$22,$ce ; af70
    db $ef,$c9,$ff,$ff,$00,$1e,$06,$1e,$0c,$1e,$12,$1e,$18,$1e,$1e,$1e ; af80
    db $24,$1e,$2a,$1e,$30,$1e,$ff,$dd,$21,$b4,$af,$dd,$7e,$00,$fe,$ff ; af90
    db $c8,$11,$00,$00,$21,$00,$00,$dd,$7e,$00,$01,$00,$00,$cd,$b9,$bd ; afa0
    db $dd,$23,$18,$e7,$0b,$0c,$0d,$0e,$0f,$00,$ff,$3a,$e8,$ef,$fe,$00 ; afb0
    db $20,$25,$3e,$05,$32,$bc,$ef,$21,$c0,$69,$cd,$ba,$20,$22,$d0,$ef ; afc0
    db $21,$e8,$ef,$34,$dd,$21,$d7,$b0,$3a,$ee,$ef,$fe,$01,$20,$04,$dd ; afd0
    db $21,$eb,$b1,$dd,$22,$d2,$ef,$3a,$bc,$ef,$3d,$32,$bc,$ef,$fe,$00 ; afe0
    db $c0,$21,$e8,$ef,$34,$dd,$2a,$d2,$ef,$dd,$7e,$02,$fe,$88,$20,$08 ; aff0
    db $3a,$b2,$ef,$cb,$c7,$32,$b2,$ef,$dd,$2a,$d2,$ef,$3a,$ee,$ef,$fe ; b000
    db $00,$20,$1d,$dd,$7e,$01,$fe,$60,$20,$16,$3e,$03,$32,$00,$ec,$3a ; b010
    db $f2,$ef,$fe,$00,$20,$0a,$3e,$13,$cd,$ae,$67,$3e,$01,$32,$f2,$ef ; b020
    db $dd,$7e,$00,$fe,$ff,$20,$11,$3a,$b0,$ef,$cb,$af,$32,$b0,$ef,$3a ; b030
    db $b1,$ef,$cb,$af,$32,$b1,$ef,$c9,$dd,$7e,$04,$c6,$01,$32,$bc,$ef ; b040
    db $dd,$2a,$d2,$ef,$16,$00,$dd,$5e,$00,$2a,$d0,$ef,$19,$dd,$46,$01 ; b050
    db $dd,$4e,$02,$dd,$5e,$03,$3e,$06,$cd,$b9,$bd,$16,$00,$dd,$5e,$00 ; b060
    db $2a,$d0,$ef,$19,$23,$dd,$7e,$01,$c6,$00,$47,$dd,$7e,$02,$c6,$08 ; b070
    db $4f,$dd,$5e,$03,$3e,$07,$cd,$b9,$bd,$16,$00,$dd,$5e,$00,$2a,$d0 ; b080
    db $ef,$19,$23,$23,$dd,$7e,$01,$c6,$f0,$47,$dd,$7e,$02,$c6,$00,$4f ; b090
    db $dd,$5e,$03,$3e,$08,$cd,$b9,$bd,$16,$00,$dd,$5e,$00,$2a,$d0,$ef ; b0a0
    db $19,$23,$23,$23,$dd,$7e,$01,$c6,$f0,$47,$dd,$7e,$02,$c6,$08,$4f ; b0b0
    db $dd,$5e,$03,$3e,$09,$cd,$b9,$bd
    assert $ == $b0c8
    jp AdvanceArt
    defs $b0d2-$,0
    db $dd,$22,$d2,$ef,$c9,$00,$80,$ac,$0c,$01,$00,$7f,$ab,$0c ; b0d2
    db $01,$00,$7f,$ab,$0c,$01,$00,$7e,$aa,$0c,$01,$00,$7e,$a9,$0c,$01 ; b0e0
    db $04,$7d,$a8,$0c,$02,$04,$7c,$a7,$0c,$01,$04,$7b,$a6,$0c,$01,$04 ; b0f0
    db $7b,$a5,$0c,$01,$08,$7a,$a4,$0c,$01,$08,$7a,$a4,$0c,$01,$08,$7a ; b100
    db $a3,$0c,$01,$08,$79,$a3,$0c,$02,$0c,$78,$a2,$0c,$02,$0c,$78,$a1 ; b110
    db $0c,$02,$0c,$77,$a0,$0c,$01,$0c,$77,$9f,$0c,$01,$10,$76,$9e,$0c ; b120
    db $02,$10,$75,$9d,$0c,$02,$10,$74,$9c,$0c,$01,$10,$74,$9b,$0c,$01 ; b130
    db $14,$73,$9a,$0c,$02,$14,$72,$99,$0c,$02,$14,$71,$98,$0c,$02,$14 ; b140
    db $71,$97,$0c,$01,$18,$70,$96,$0c,$04,$18,$6f,$95,$0c,$03,$1c,$6e ; b150
    db $94,$0c,$02,$1c,$6d,$93,$0c,$02,$1c,$6c,$92,$0c,$02,$1c,$6c,$91 ; b160
    db $0c,$02,$20,$6b,$8f,$0c,$02,$20,$6b,$8e,$0c,$03,$20,$6a,$8d,$0c ; b170
    db $03,$24,$69,$8c,$0c,$04,$24,$68,$8b,$0c,$04,$28,$67,$8a,$0c,$02 ; b180
    db $28,$67,$89,$0c,$03,$28,$66,$88,$0c,$03,$2c,$65,$87,$0c,$04,$2c ; b190
    db $65,$86,$0c,$05,$30,$64,$85,$0c,$0a,$34,$63,$84,$0c,$0b,$38,$62 ; b1a0
    db $82,$0c,$0c,$00,$00,$00,$0c,$20,$3c,$60,$80,$0c,$03,$40,$60,$80 ; b1b0
    db $0c,$03,$44,$60,$80,$0c,$03,$48,$60,$80,$0c,$03,$4c,$60,$80,$0c ; b1c0
    db $06,$48,$60,$80,$0c,$03,$44,$60,$80,$0c,$03,$40,$60,$80,$0c,$03 ; b1d0
    db $3c,$60,$80,$0c,$03,$00,$00,$00,$00,$03,$ff,$3c,$80,$58,$0c,$03 ; b1e0
    db $40,$80,$58,$0c,$03,$44,$80,$58,$0c,$03,$48,$80,$58,$0c,$03,$4c ; b1f0
    db $80,$58,$0c,$06,$48,$80,$58,$0c,$03,$44,$80,$58,$0c,$03,$40,$80 ; b200
    db $58,$0c,$03,$3c,$80,$58,$0c,$03,$00,$00,$00,$0c,$1e,$50,$80,$58 ; b210
    db $0c,$05,$54,$80,$58,$0c,$05,$58,$80,$58,$0c,$05,$5c,$80,$58,$0c ; b220
    db $05,$60,$80,$58,$0c,$05,$64,$80,$58,$0c,$28,$64,$80,$59,$0c,$01 ; b230
    assert $ == $b240
; The original 80 records differ only in byte 2, from 59 to A8.
; Keep the first record in ROM. In the DOH ending the progressive
; row workspace C70A..C70E is idle. Play the same frames and delays.
AdvanceArt:
    push ix
    pop hl
    ld de,NewRow
    or a
    sbc hl,de
    jr z,.move
    ld de,$b23b-NewRow
    or a
    sbc hl,de
    jr nz,.ordinary
    ld hl,$b23b
    ld de,NewRow
    ld bc,5
    ldir
    ld ix,NewRow
.move:
    ld a,(ix+2)
    cp $a8
    jr z,.last
    inc (ix+2)
    jp $b0d2
.last:
    ld ix,$b3cb
    jp $b0d2
.ordinary:
    ld de,5
    add ix,de
    jp $b0d2
RecordKind:
    ld a,(ScoreBank)
    cp 4
    ret nz
    ld a,2
    ret
TimeCaption:
    ld hl,SpeedTitle
    ld a,(ScoreBank)
    cp 4
    ret nz
    ld hl,TimedTitle
    ld de,$e5ca
    ret
TimedTitle:
    db 16,"SPEED TOURNAMENT"
TourRaceTip:
    db " RACE THE TOURNAMENT.",1,"    +10S PER MISS.",0
; Origin, inside width, frame height, six icon strips and ten
; centered name strips. Offsets refer to the upper graphics bank.
Panels:
    dw $e70a
    db 10,6
    db $08,$0a,$10,$12,$38,$3a,$10,$12,$18,$1a,$20,$22,$28,$2a,$48,$4a
    dw $e38a
    db 10,6
    db $40,$42,$48,$4a,$68,$6a,$50,$52,$58,$5a,$5c,$60,$62,$80,$82,$88
    dw $e718
    db 10,6
    db $70,$72,$78,$7a,$7c,$7e,$8a,$8c,$8e,$90,$98,$c0,$c2,$c4,$c8,$ca
    dw $e398
    db 10,6
    db $98,$a0,$a2,$a8,$aa,$ac,$cc,$ce,$d0,$d2,$d4,$d6,$d8,$da,$dc,$de
    dw $e6a6
    db 20,4
    db $ae,$b0,$b2,$b8,$ba,$d8,$e0,$e2,$e4,$e6,$e8,$ea,$ec,$ee,$f0,$f2
; The extension cannot use the stock 234-cell corner scan. Sample
; both incident faces before the diagonal, including the native seam.
; IX+9 and IX+10 still contain the edge detector's safe-side coordinates.
LowCorner:
    ld a,(ix+7)
    cp 160
    jp c,$56c8
    ld l,a
    ld h,(ix+10)
    call CheckFace
    push af
    ld l,(ix+9)
    ld h,(ix+8)
    call CheckFace
    jr c,.noSide
    pop af
    jp c,$574c
    jp $581e
.noSide:
    pop af
    jp nc,$5776
    ld l,(ix+7)
    ld h,(ix+8)
    call CheckFace
    jp c,$583f
    jp $581e
CheckFace:
    ld a,l
    cp 168
    jr nc,.low
    call $46d7
    jp BrickContact
.low:
    cp 24+8*WallRows
    jr nc,.outside
    sub 144
    ld l,a
    call $46d7
    ret c
    jp LowHit
.outside:
    scf
    ret
; If early multiball ends, keep the pill credit but hold D until a
; live wall step. Detect the drain once, including two simultaneous
; losses. At rank 26 ordinary selection takes over immediately.
SoloDrain:
    ld a,(Mode)
    or a
    jp z,DetectDrain
    ld a,(Returns)
    cp SupportMin
    jr c,.early
    ld a,1                 ; retire any hold before a later R pickup
    ld (InRally),a
    jp DetectDrain
.early:
    call BallCount
    cp 2
    jp c,DetectDrain
    call DetectDrain
    call BallCount
    dec a
    ret nz
    ld a,2
    ld (InRally),a
    ret
; Rebounds while frozen and all-clear refills leave a wait intact.
StartRally:
    ld a,(InRally)
    or a
    ret nz
    inc a
    ld (InRally),a
    ret
SoloMarch:
    ld a,1
    ld (InRally),a
    jp March
NewEnd:
    defs $b3cb-$,0
    db 0,0,0,0,3
    assert $ == $b3d0
    db $ff,$3a,$e4,$ef,$fe,$06,$20,$0a,$3a,$b0,$ef,$cb,$c7,$cb,$cf,$32 ; b3d0
    db $b0,$ef,$3a,$e4,$ef,$fe,$00,$20,$0e,$3e,$01,$32,$ba,$ef,$21,$40 ; b3e0
    db $55,$cd,$d1,$20,$22,$c8,$ef,$21,$ba,$ef,$35,$c0,$36,$01,$3a,$ee ; b3f0
    db $ef,$fe,$01,$28,$29,$3a,$e4,$ef,$fe,$07,$cc,$60,$b9,$3a,$e4,$ef ; b400
    db $fe,$08,$cc,$66,$b9,$3a,$e4,$ef,$fe,$0e,$20,$3a,$cd,$6c,$b9,$3a ; b410
    db $b0,$ef,$cb,$9f,$cb,$ef,$32,$b0,$ef,$af,$32,$e8,$ef,$c9,$3a,$e4 ; b420
    db $ef,$fe,$00,$cc,$66,$b9,$3a,$e4,$ef,$fe,$07,$cc,$60,$b9,$3a,$e4 ; b430
    db $ef,$fe,$08,$cc,$6c,$b9,$3a,$e4,$ef,$fe,$0f,$20,$09,$3a,$b1,$ef ; b440
    db $cb,$9f,$32,$b1,$ef,$c9,$3a,$e4,$ef,$87,$21
    dw ArtFrames+2
    db $5f,$16,$00,$3a,$ee,$ef,$fe,$01,$20,$08,$21
    dw ArtFrames+28
    db $b7,$ed,$52,$18,$01,$19,$5e,$23,$56,$d5,$dd,$e1,$21,$e4,$ef,$34
    assert $ == $b47a
; Preserve the ending's 15 lists and all 233 tile writes. Each byte
; indexes the source offset and its destination. Offset 53 hex has
; two destinations, so the second one borrows unused index 2C.
ArtNext:
    ld a,(ix+0)
    cp $ff
    ret z
    ld e,a
    ld d,0
    ld hl,ArtPositions
    add hl,de
    add hl,de
    ld c,(hl)
    inc hl
    ld b,(hl)
    cp $2c
    jr nz,.source
    ld e,$53
.source:
    ld hl,($efc8)
    add hl,de
    ld e,14
    bit 7,b
    jr z,.draw
    res 7,b
    sla e
.draw:
    push ix
    call $bdd3
    pop ix
    inc ix
    jr ArtNext
ArtFrames:
    dw Art00,Art01,Art02,Art03,Art04,Art05,Art06,Art07,Art08,Art09,Art10,Art11,Art12,Art13,Art14
Art00:
    db $28,$29,$2a,$ff
Art01:
    db $00,$01,$02,$2b,$41,$42,$ff
Art02:
    db $03,$04,$05,$06,$07,$2b,$44,$45,$ff
Art03:
    db $03,$04,$05,$08,$09,$0a,$0b,$0c,$43,$46,$47,$48,$ff
Art04:
    db $03,$04,$05,$08,$09,$0a,$0d,$0e,$0f,$10,$11,$12,$4a,$4b,$4c,$ff
Art05:
    db $03,$04,$05,$08,$09,$0a,$0d,$0e,$0f,$13,$14,$15,$16,$17,$18,$49
    db $4d,$4e,$4f,$50,$52,$53,$2c,$ff
Art06:
    db $03,$04,$05,$08,$09,$0a,$0d,$0e,$0f,$13,$14,$15,$19,$1a,$1b,$1c
    db $1d,$1e,$1f,$20,$21,$22,$23,$51,$ff
Art07:
    db $03,$04,$05,$08,$09,$0a,$0d,$0e,$0f,$13,$14,$15,$19,$1a,$1b,$1c
    db $1d,$1e,$1f,$20,$24,$25,$26,$27,$ff
Art08:
    db $08,$09,$0a,$0d,$0e,$0f,$13,$14,$15,$19,$1a,$1b,$1c,$1d,$1e,$1f
    db $20,$24,$25,$26,$27,$2d,$2e,$2f,$ff
Art09:
    db $28,$29,$2a,$0d,$0e,$0f,$13,$14,$15,$19,$1a,$1b,$1c,$1d,$1e,$1f
    db $20,$24,$25,$26,$27,$30,$31,$32,$ff
Art10:
    db $2b,$41,$42,$33,$34,$35,$13,$14,$15,$19,$1a,$1b,$1c,$1d,$1e,$1f
    db $20,$24,$25,$26,$27,$ff
Art11:
    db $43,$44,$45,$36,$37,$38,$19,$1a,$1b,$1c,$1d,$1e,$1f,$20,$24,$25
    db $26,$27,$ff
Art12:
    db $46,$47,$48,$39,$3a,$3b,$3c,$1d,$1e,$1f,$20,$24,$25,$26,$27,$ff
Art13:
    db $49,$4a,$4b,$4c,$4d,$4e,$4f,$50,$3d,$3e,$3f,$40,$ff
Art14:
    db $51,$52,$53,$2c,$ff
ArtPositions:
    db $98,$01,$58,$01,$18,$01,$98,$01,$58,$01,$18,$01,$9a,$01,$5a,$01
    db $da,$01,$9a,$01,$5a,$01,$dc,$01,$9c,$01,$1c,$02,$dc,$01,$9c,$01
    db $5e,$02,$1e,$02,$de,$01,$5e,$02,$1e,$02,$de,$01,$a0,$02,$60,$02
    db $20,$02,$e0,$02,$a0,$02,$60,$02,$20,$02,$22,$03,$e2,$02,$a2,$02
    db $62,$02,$24,$03,$e4,$02,$a4,$02,$64,$03,$24,$03,$e4,$02,$a4,$02
    db $98,$81,$58,$81,$18,$81,$da,$81,$a4,$82,$98,$01,$58,$01,$18,$01
    db $da,$01,$9a,$01,$5a,$01,$1c,$02,$dc,$01,$9c,$01,$5e,$02,$1e,$02
    db $de,$01,$e0,$02,$a0,$02,$60,$02,$20,$02,$64,$03,$24,$03,$e4,$02
    db $a4,$02,$9a,$81,$5a,$81,$1c,$82,$dc,$81,$9c,$81,$5e,$82,$1e,$82
    db $de,$81,$e0,$82,$a0,$82,$60,$82,$20,$82,$22,$83,$e2,$82,$a2,$82
    db $62,$82,$64,$83,$24,$83,$e4,$82
Tour26:
    db $00,$b3,$01,$02,$05,$0a,$0e,$12,$15,$1a,$1e,$84,$08,$11,$1d,$01
    db $05,$09,$0d,$11,$15,$19,$85,$08,$9a,$4e,$ff,$84,$01,$03,$00,$03
    db $ff,$85,$09,$84,$76,$83,$0d,$84,$7d,$90,$0d,$02,$06,$84,$1a,$83
    db $07,$84,$1a,$0a,$0e,$84,$27,$84,$07,$9b,$34,$86,$53,$87,$5a,$9a
    db $d0,$7f
Tour27:
    db $00,$b3,$01,$ff,$92,$01,$1e,$8c,$14,$1d,$90,$1a,$fe,$1a,$03,$86
    db $b0,$7f
Tour28:
    db $00,$b4,$01,$03,$8a,$01,$83,$0d,$89,$43,$95,$0d,$01,$8b,$1a,$0a
    db $06,$02,$89,$27,$12,$0e,$83,$0e,$87,$34,$1a,$16,$12,$0e,$09,$06
    db $01,$86,$41,$ff,$85,$0e,$ff,$86,$4e,$85,$0e,$ff,$86,$5b,$85,$0e
    db $ff,$86,$09,$03,$85,$0e,$87,$08,$03,$84,$1c,$85,$21,$03,$87,$2a
    db $86,$24,$8e,$a9,$7f
Tour29:
    db $00,$b3,$01,$ff,$ff,$87,$04,$86,$01,$02,$83,$11,$12,$87,$0d,$83
    db $1b,$1e,$83,$1f,$0e,$85,$1b,$8f,$28,$06,$83,$39,$15,$8a,$28,$1a
    db $83,$47,$0a,$94,$28,$09,$83,$61,$19,$8a,$50,$16,$83,$6f,$06,$94
    db $50,$0e,$83,$89,$1e,$8a,$78,$12,$83,$97,$02,$8d,$78,$8e,$85,$7f
Tour30:
    db $00,$b3,$01,$03,$8c,$01,$00,$16,$00,$11,$00,$0d,$00,$09,$00,$05
    db $00,$02,$83,$1b,$8b,$02,$0a,$00,$0e,$00,$12,$83,$1f,$1a,$00,$1e
    db $00,$02,$03,$8d,$1b,$19,$00,$15,$88,$36,$8e,$4e,$05,$83,$36,$0d
    db $83,$36,$15,$83,$36,$1d,$8d,$34,$83,$45,$1a,$83,$6c,$12,$83,$55
    db $0a,$8e,$68,$02,$83,$7b,$09,$83,$6c,$11,$84,$36,$8d,$9c,$8d,$dd
    db $7f
Tour31:
    db $00,$b3,$01,$ff,$da,$01,$8e,$8f,$05,$00,$0a,$00,$0e,$00,$11,$00
    db $16,$00,$1a,$00,$00,$03,$8a,$02,$a7,$0d,$84,$41,$09,$00,$0d,$83
    db $41,$15,$00,$19,$00,$7f
Tour32:
    db $00,$b4,$01,$ff,$0e,$ff,$0d,$84,$02,$83,$08,$83,$0d,$89,$01,$83
    db $0d,$11,$83,$02,$12,$85,$06,$11,$83,$27,$8a,$02,$8f,$0d,$19,$00
    db $1a,$88,$04,$9c,$27,$1e,$00,$1d,$86,$04,$83,$0a,$8c,$4c,$00,$8a
    db $57,$8a,$0d,$00,$89,$0d,$8b,$a9,$8b,$df,$7f

; A transition involving Tournament goes through the Classic bank.
; No frame yield between table and HUD swaps.
SelectBanks:
    ld hl,ScoreBank
    cp (hl)
    ret z
    push af
    ld a,(hl)
    cp 4
    jr nz,.score
    xor a
    call SwapRace
    jr .enter
.score:
    cp 3
    jr nz,.enter
    xor a
    call SwapTour
.enter:
    pop af
    cp 3
    jp c,StandardBanks
    push af
    xor a
    call StandardBanks
    pop af
    cp 4
    jr nz,SwapTour
SwapRace:
    ld (ScoreBank),a
    ld de,TourTimes
    ld hl,$ef79
    ld b,35
    call SelectScores.swap
    jp CleanHUD
SwapTour:
    ld (ScoreBank),a
    ld de,TourRanks
    jp SelectScores.exchange
SeedTournament:
    call $9ec9
    ld hl,$ef79
    ld de,TourRanks
    ld bc,35
    ldir
    ld hl,$9ed5
    ld c,3
    ldir
    ret
PickPanel:
    ld hl,PanelIds
    call $2050
    ld a,(hl)
    jp SelectBanks
SelectTitle:
    jp z,ClassicRank
    dec a
    ld de,$e5c8           ; rows 4 and 6, above ENTER YOUR INITIALS
    jp z,ProgressRank
    ld hl,TourTitle
    ld de,$e50a
RankPrint:
    ld c,$10
    jp $a40d
    assert $ == $b86b
ScoreFormat:
    cp 3
    jr nz,.draw
    xor a
.draw:
    or a
    jp EntryScore
TourCaption:
    db 22,"FIGHTERS OF TOURNAMENT"
TourTitle:
    db 10,"TOURNAMENT"
TourTip:
    db " 32 TOURNAMENT BOARDS.",1," CLASSIC RULES APPLY.",0
; Repeat the straight border until the last two rows.
TallColumn:
    push hl
    push bc
    ld b,e
.loop:
    ld (hl),d
    inc hl
    ld (hl),e
    inc hl
    inc e
    ld a,e
    sub b
    cp 2
    jr nz,.span
    ld a,c
    cp 3
    jr nz,.next
    inc e                ; four-row frame omits the center tile
    jr .next
.span:
    cp 3
    jr nz,.next
    ld a,c
    cp 4
    jr c,.next
    dec e
.next:
    dec c
    jr nz,.loop
    pop bc
    pop hl
    inc hl
    jp $2103
CardLabel:
    ld bc,-58
    cp 10
    jr z,.under
    ld bc,-638
.under:
    add hl,bc
    ld a,d
    cp $c6
    ld d,$bf
    jr nz,.grey
    ld d,$17
.grey:
    ld b,10
CardArt:
    ld e,(ix+0)
    inc ix
    ld c,2
    call TileColumn
    djnz CardArt
    ret
Tips:
    dw ClassicTip,SpeedTip,TourTip,TourRaceTip,ProgressTip
; Native motion processes slots 3, 2, 1 and consumes the fire edge
; on the first held ball. Clear all Speed Catch timers on that same
; edge. Later slots fly normally with their own stored rebound angles.
; Natural expiry never calls this routine. The caller plays one sound.
ReleaseSticky:
    ld ($c4c0),a
    ld a,(Race)
    or a
    ret z
    ld a,($c659)
    cp 3
    ret nz
    xor a
    ld ($c448),a
    ld ($c454),a
    ld ($c460),a
    ret
; The stock detector samples the sprite origin. A falling 5x4 ball
; can pass the left tip of a yellow brick without its origin ever
; entering the column. Only after a miss, try its last solid pixel
; on the bottom line. CheckFace handles the seam and both players.
YellowFoot:
    ld a,(Mode)
    or a
    jr z,.miss
    bit 0,(ix+0)          ; negative Y
    jr nz,.miss
    ld a,(ix+7)
    add a,3
    cp 24+8*StartDepth
    jr c,.miss
    cp 24+8*WallRows
    jr nc,.miss
    ld l,a
    ld a,(ix+8)
    add a,3
    ld h,a
    call CheckFace
    jp nc,$5776           ; native top rebound and normal erase/score
.miss:
    ld a,(ix+7)           ; displaced first instruction of $583f
    jp $5842
TourEnd:
    defs $b960-$,0
    assert $ == $b960
    db $dd,$21,$9f,$b9,$18,$0c,$dd,$21,$cc,$b9,$18,$06,$dd,$21,$f9,$b9 ; b960
    db $18,$00,$dd,$7e,$02,$fe,$ff,$c8,$16,$00,$dd,$5e,$04,$21,$00,$69 ; b970
    db $cd,$ba,$20,$19,$dd,$7e,$03,$dd,$46,$00,$dd,$4e,$01,$dd,$5e,$02 ; b980
    db $cd,$b9,$bd,$dd,$23,$dd,$23,$dd,$23,$dd,$23,$dd,$23,$18,$d3,$88 ; b990
    db $98,$0d,$03,$00,$98,$98,$0d,$04,$01,$00,$00,$00,$05,$00,$00,$00 ; b9a0
    db $00,$06,$00,$00,$00,$00,$07,$00,$00,$00,$00,$08,$00,$00,$00,$00 ; b9b0
    db $09,$00,$00,$00,$00,$0a,$00,$ff,$ff,$ff,$00,$00,$88,$98,$0d,$03 ; b9c0
    db $02,$98,$98,$0d,$04,$03,$78,$a0,$0d,$05,$04,$88,$a0,$0d,$06,$05 ; b9d0
    db $98,$a0,$0d,$07,$06,$78,$a8,$0d,$08,$07,$88,$a8,$0d,$09,$08,$98 ; b9e0
    db $a8,$0d,$0a,$09,$ff,$ff,$ff,$00,$00,$00,$00,$00,$03,$00,$00,$00 ; b9f0
    db $00,$04,$00,$00,$00,$00,$05,$00,$00,$00,$00,$06,$00,$00,$00,$00 ; ba00
    db $07,$00,$00,$00,$00,$08,$00,$00,$00,$00,$09,$00,$00,$00,$00,$0a ; ba10
    db $00,$ff,$ff,$ff,$00,$00,$3a,$ea,$ef,$fe,$00,$20,$28,$3e,$01,$32 ; ba20
    db $b9,$ef,$dd,$21,$20,$bb,$3a,$ee,$ef,$fe,$01,$20,$04,$dd,$21,$2d ; ba30
    db $bd,$dd,$22,$c2,$ef,$21,$00,$67,$cd,$ba,$20,$22,$c4,$ef,$3a,$ea ; ba40
    db $ef,$3c,$32,$ea,$ef,$3a,$b9,$ef,$3d,$32,$b9,$ef,$fe,$00,$c0,$3e ; ba50
    db $01,$32,$b9,$ef,$dd,$2a,$c2,$ef,$dd,$7e,$02,$fe,$ff,$20,$11,$3a ; ba60
    db $b0,$ef,$cb,$97,$32,$b0,$ef,$3a,$b1,$ef,$cb,$97,$32,$b1,$ef,$c9 ; ba70
    db $dd,$7e,$03,$fe,$04,$20,$08,$3a,$b1,$ef,$cb,$c7,$32,$b1,$ef,$dd ; ba80
    db $7e,$03,$fe,$03,$20,$08,$3a,$b1,$ef,$cb,$cf,$32,$b1,$ef,$dd,$7e ; ba90
    db $03,$fe,$02,$20,$08,$3a,$b1,$ef,$cb,$df,$32,$b1,$ef,$dd,$7e,$03 ; baa0
    db $fe,$01,$20,$08,$3a,$b0,$ef,$cb,$df,$32,$b0,$ef,$16,$00,$dd,$5e ; bab0
    db $04,$2a,$c4,$ef,$19,$dd,$7e,$00,$c6,$08,$47,$dd,$4e,$01,$dd,$5e ; bac0
    db $02,$3e,$01,$cd,$b9,$bd,$dd,$2a,$c2,$ef,$16,$00,$dd,$5e,$04,$2a ; bad0
    db $c4,$ef,$19,$23,$dd,$7e,$00,$c6,$08,$47,$dd,$7e,$01,$c6,$08,$4f ; bae0
    db $dd,$5e,$02,$3e,$02,$cd,$b9,$bd,$3a,$ee,$ef,$fe,$01,$20,$0d,$dd ; baf0
    db $e5,$e1,$11,$05,$00,$b7,$ed,$52,$22,$c2,$ef,$c9,$11,$05,$00,$dd ; bb00
    db $19,$dd,$22,$c2,$ef,$c9,$ff,$ff,$ff,$00,$20,$f8,$40,$12,$00,$00 ; bb10
    db $98,$48,$12,$00,$00,$99,$48,$12,$00,$00,$9a,$48,$12,$00,$00,$9b ; bb20
    db $48,$12,$00,$00,$9c,$49,$12,$00,$00,$9d,$49,$12,$00,$00,$9e,$49 ; bb30
    db $12,$00,$00,$9f,$4a,$12,$00,$00,$a0,$4a,$12,$00,$00,$a1,$4a,$12 ; bb40
    db $00,$00,$a2,$4a,$12,$00,$00,$a3,$4b,$12,$00,$00,$a4,$4b,$12,$00 ; bb50
    db $00,$a5,$4c,$12,$00,$00,$a6,$4c,$12,$00,$00,$a7,$4d,$12,$00,$00 ; bb60
    db $a8,$4d,$12,$00,$02,$a9,$4d,$12,$00,$02,$aa,$4d,$12,$00,$02,$ab ; bb70
    db $4e,$12,$00,$02,$ac,$4e,$12,$00,$02,$ad,$4e,$12,$00,$02,$ae,$4e ; bb80
    db $12,$00,$02,$af,$4f,$12,$00,$02,$b0,$4f,$12,$00,$02,$b1,$4f,$12 ; bb90
    db $00,$02,$b2,$50,$12,$00,$02,$b3,$50,$12,$00,$02,$b4,$50,$12,$00 ; bba0
    db $02,$b5,$51,$12,$00,$02,$b6,$51,$12,$00,$02,$b7,$51,$12,$00,$02 ; bbb0
    db $b8,$51,$12,$00,$04,$ba,$52,$12,$00,$04,$bc,$52,$12,$00,$04,$be ; bbc0
    db $53,$12,$00,$04,$c0,$54,$12,$00,$06,$c2,$55,$12,$00,$06,$c4,$56 ; bbd0
    db $12,$00,$06,$c6,$57,$12,$00,$06,$c8,$58,$12,$00,$08,$ca,$5a,$12 ; bbe0
    db $01,$08,$cc,$5c,$12,$00,$08,$ce,$5e,$12,$00,$08,$cf,$60,$12,$00 ; bbf0
    db $08,$d1,$62,$12,$00,$08,$d2,$64,$12,$00,$08,$d3,$66,$12,$02,$08 ; bc00
    db $d3,$68,$12,$00,$0a,$d3,$6a,$12,$00,$0a,$d3,$6d,$12,$00,$0a,$d2 ; bc10
    db $70,$12,$00,$0c,$d1,$73,$12,$00,$0c,$d0,$75,$12,$00,$0c,$cd,$78 ; bc20
    db $12,$00,$0e,$cb,$7a,$12,$03,$0e,$c8,$7c,$12,$00,$0e,$c6,$7d,$12 ; bc30
    db $00,$0e,$c3,$7f,$12,$00,$0e,$c0,$80,$12,$00,$10,$be,$81,$12,$04 ; bc40
    db $10,$bb,$82,$12,$00,$10,$b8,$82,$12,$00,$10,$b6,$83,$12,$00,$10 ; bc50
    db $b3,$83,$12,$00,$10,$b0,$83,$12,$00,$12,$ac,$83,$12,$00,$12,$a8 ; bc60
    db $83,$12,$00,$12,$a4,$83,$12,$00,$12,$a0,$83,$12,$00,$14,$9c,$82 ; bc70
    db $12,$00,$14,$98,$82,$12,$00,$14,$94,$81,$12,$00,$14,$90,$80,$12 ; bc80
    db $00,$16,$8c,$7f,$12,$00,$16,$88,$7e,$12,$00,$16,$84,$7d,$12,$00 ; bc90
    db $16,$80,$7c,$12,$00,$18,$7c,$7a,$12,$00,$18,$78,$79,$12,$00,$18 ; bca0
    db $74,$78,$12,$00,$18,$70,$76,$12,$00,$1a,$6c,$75,$12,$00,$1a,$68 ; bcb0
    db $74,$12,$00,$1a,$64,$72,$12,$00,$1a,$60,$70,$12,$00,$1c,$5c,$6e ; bcc0
    db $12,$00,$1c,$58,$6c,$12,$00,$1c,$54,$6b,$12,$00,$1c,$50,$6a,$12 ; bcd0
    db $00,$1e,$4c,$68,$12,$00,$1e,$48,$66,$12,$00,$1e,$44,$64,$12,$00 ; bce0
    db $1e,$40,$62,$12,$00,$1e,$3c,$60,$12,$00,$1e,$38,$5d,$12,$00,$1e ; bcf0
    db $34,$5a,$12,$00,$1e,$30,$58,$12,$00,$1e,$2c,$56,$12,$00,$1e,$28 ; bd00
    db $54,$12,$00,$1e,$24,$52,$12,$00,$1e,$20,$50,$12,$00,$1e,$1c,$4c ; bd10
    db $12,$00,$1e,$10,$48,$12,$00,$1e,$0c,$44,$12,$00,$1e,$f8,$40,$12 ; bd20
    db $00,$00,$ff,$ff,$ff,$00,$20,$11,$75,$bd,$21,$06,$e7,$af,$cd,$f1 ; bd30
    db $21,$11,$8e,$bd,$21,$0a,$e7,$af,$cd,$f1,$21,$11,$a9,$bd,$21,$0e ; bd40
    db $e7,$af,$cd,$f1,$21,$c9,$11,$75,$bd,$21,$06,$e7,$af,$cd,$f1,$21 ; bd50
    db $11,$8e,$bd,$21,$0a,$e7,$af,$cd,$f1,$21,$11,$a9,$bd,$21,$0e,$e7 ; bd60
    db $af,$cd,$f1,$21,$c9,$18,$4d,$45,$53,$53,$41,$47,$45,$20,$49,$4e ; bd70
    db $44,$49,$43,$41,$54,$49,$4f,$4e,$20,$41,$52,$45,$41,$2e,$1a,$43 ; bd80
    db $4f,$4d,$49,$4e,$47,$20,$53,$4f,$4f,$4e,$21,$20,$4e,$4f,$57,$20 ; bd90
    db $50,$52,$49,$4e,$54,$49,$4e,$47,$21,$0f,$57,$41,$49,$54,$20,$41 ; bda0
    db $20,$4d,$49,$4e,$55,$54,$45,$21,$21,$e5,$d5,$21,$7d,$c4,$07,$07 ; bdb0
    db $5f,$16,$00,$19,$71,$23,$70,$23,$c1,$79,$07,$07,$07,$d1,$b2,$77 ; bdc0
    db $23,$73,$c9,$e5,$21,$00,$e0,$09,$7b,$07,$07,$07,$c1,$b0,$77,$23 ; bdd0
    db $71,$c9,$dd,$21,$7d,$c4,$dd,$36,$00,$80,$dd,$36,$01,$80,$dd,$36 ; bde0
    db $04,$88,$dd,$36,$05,$80,$dd,$36,$02,$02,$dd,$36,$03,$02,$dd,$36 ; bdf0
    db $06,$02,$dd,$36,$07,$03,$dd,$21,$f3,$ef,$dd,$36,$02,$02,$dd,$36 ; be00
    db $03,$04,$dd,$36,$04,$02,$01,$00,$01,$c5,$21,$7d,$c4,$dd,$21,$f3 ; be10
    db $ef,$cd,$4a,$11,$e7,$c1,$78,$b1,$20,$ef,$25 ; be20
    assert $ == $be2b
; HL = column origin, DE = pattern base pointer, A = visible row,
; Update only the pattern, preserving shadows, bricks, lives and text.
PaintBackground:
    call IsFloor
    jr nc,.done
    ld a,c
    and 3
    push bc
    ld b,a
    ld a,(de)
    add a,b
    ld (hl),a
    pop bc
    dec l
    ld a,($c66b)
    inc a
    bit 7,(hl)
    jr nz,.lit
    sub $b8
.lit:
    ld (hl),a
    ret
.done:
    dec l
    ret
; Task 3 stopped at 0F01. Continue its ending on task 4, past
; the task-4 cancellation at 8A3A, before any last-life switch.
FinalBurst:
    call $21d0
    jp $8a3d
    assert $ <= $be52
    if $ < $be52
        defs $be52-$,$ff
    endif
    assert $ == $be52
; Fill the 64-pixel bar in 52 steps. C is the cached rank and ice flag.
DrawStats:
    call MeterChanged
    jr z,.palette
    ld hl,MeterSteps
    ld de,$e4fe           ; columns 9-16
    ld b,8
.segment:
    ld a,c
    and $7f
    sub (hl)
    inc hl
    jr nc,.lit
    ld a,$bf
    ld (de),a
    xor a
    inc hl
    inc hl
    jr .paint
.lit:
    cp (hl)
    jr c,.partial
    ld a,(hl)
.partial:
    inc hl
    push af
    ld a,(hl)
    bit 7,c
    jr z,.hue
    ld a,$97
.hue:
    ld (de),a
    pop af
    inc hl
.paint:
    add a,(hl)
    push hl
    ld l,a
    ld h,high FullSpan
    ld a,(hl)
    pop hl
    inc hl
    inc de
    ld (de),a
    call $210d
    djnz .segment
.palette:
    ; Sample the floor above the lives, outside all HUD glyphs.
    ld a,($e63d)
    call FloorInk
    call StatusLabel
    ld hl,$e2be           ; columns 18-20, with a floor tile after the meter
    call HitsLeft
    ld d,a
    ld a,10                ; floor-matched arrow
    jp DropDisplay
FloorInk:
    ld bc,$e002
    cp $b2
    jr nc,.grey
    sub $92
    cp 16
    ret nc
    ld b,$e8
    ret
.grey:
    ld bc,$f1c2
    ret
; Round 3 in the native tile order. ExpandGrid decodes the copy spans.
Packed03:
    db $00,$a6,$01,$0d,$86,$01,$0e,$85,$02,$8d,$34,$01,$01,$01,$ff,$89
    db $01,$8d,$4e,$11,$86,$01,$12,$85,$03,$8d,$68,$8a,$31,$02,$01,$01
    db $8d,$82,$19,$1a,$19,$19,$83,$04,$85,$07,$19,$8d,$9c,$15,$15,$15
    db $97,$68,$09,$87,$01,$0a,$84,$03,$97,$68,$83,$1d,$7f
ScanLimit:
    cp (hl)
    jp c,SaveLimit
    dec b
    inc hl
    bit 1,c
    jr z,ScanLimit
    jp SaveLimit
; Byte 1 begins the lower line. Each revealed tile stays in place.
PutTip:
    jr nz,.put
    inc hl
    ld de,$e6b5
.put:
    ld a,(hl)
    ld (de),a
    inc hl
    ld (TipPos),hl
    ld hl,-64
    add hl,de
    ld (TipDest),hl
    ret
    defs $bf14-$,$ff
    assert $ == $bf14
    db $09

    assert $ == $bf15
; Both players retain their first-turn latches. Only Classic runs task 7.
FirstTurn:
    ld a,(Mode)
    or a
    ret nz
    jp $a574
; Keep the initials cursor and records in their stock columns. Move the
; seven score digits three tiles right to balance the remaining space.
ProgressColumns:
    ld hl,TableColumns
    ld de,$e564
    ld c,$10
    call $a40d
    ld hl,EntryColumns
    ret
GetReady:
    db $b0,$5c,0,$38, $b0,$6c,0,$3a ; "GE", "T "
TableColumns:
    db 16,"   SCORE    NAME"
    assert $ <= $bf49
    if $ < $bf49
        defs $bf49-$,$ff
    endif
    assert $ == $bf49
; Test the same candidate as AdvanceCounter without changing it.
; During Freeze the forced drop and thaw share one counter.
HitsLeft:
    ld a,(FreezeHits)
    or a
    ret nz
    push bc
    push hl
    ld hl,Returns
    call NextReturn
    ld d,0
    jr nc,.balls           ; saturated rank is always a threshold
    ld hl,AdvanceCounter.moves
.find:
    cp (hl)
    jr c,.found
    jr z,.balls
    inc hl
    jr .find
.found:
    sub (hl)
    neg
    ld d,a
.balls:
    inc d                  ; include the return that triggers the drop
    ld a,(ExtraHits)
    cp d
    jr nc,.sum
    ld a,d
.sum:
    pop hl
    pop bc
    ret
TwoWait:
    ld a,(Returns)
    cp 5
    ld a,MultiLimit-1
    adc a,0
    ret
    assert $ <= $bf7f
    if $ < $bf7f
        defs $bf7f-$,$ff
    endif
; Round 1 in the native tile order. ExpandGrid decodes the copy spans.
Packed01:
    db $00,$b3,$01,$03,$8c,$01,$12,$8c,$01,$1d,$8c,$01,$16,$8c,$01,$19
    db $8c,$01,$0e,$8c,$01,$00,$e7,$01,$7f
    assert $ == $bf98
; Local index 0..64. Yellow pays one unit plus the short-bat bonus. The common
; erase tail consumes saved IX and AF, updates ED83, and returns carry clear.
LowHit:
    push ix
    push af
    ld c,a
    call LowerBase
    ld a,c
    call $2050
    bit 0,(hl)
    jp z,$59e4
    ld (hl),0
    ld a,4
    call $67ae
    ld de,1
    call BrickAward
    pop af
    push af
    call LowTile
    ; ShadowGuard already protects surviving lower bricks. For the
    ; foreground check the two tiles diagonally above the exposed hole.
    push hl
    push de
    ld c,0
    dec hl
    bit 7,(hl)
    jr nz,.left
    set 1,c
.left:
    ld a,e
    or a
    jr z,.wall
    ld de,64
    add hl,de
    bit 7,(hl)
    jr nz,.done
.wall:
    set 0,c
.done:
    pop de
    pop hl
    jp $59b5
UpdateStats:
    call RefillCheck
    jp FinishReturns
; Select the visible pattern for both upper and lower brick erasure.
TextureRow:
    ld a,(Mode)
    or a
    jp z,$5b40
    jp CeilingShade
BossCost:
    ld a,($ed72)
    cp 32
    ret nz
    jp FinalBurst
    assert $ <= $bffa
    if $ < $bffa
        defs $bffa-$,$ff
    endif
    dw SUM11
    assert $ == $bffc
    db $00,$00,$00,$33 ; bffc
    db $06,$03,$7f,$ff,$8f,$7f,$7f,$7f,$06,$0f,$7f,$bf,$ff,$0b,$0b,$0f ; c000
    db $03,$07,$07,$73,$33,$03,$03,$07,$00,$0c,$1e,$0e,$0f,$1f,$07,$07 ; c010
    db $c0,$c0,$80,$80,$80,$00,$00,$e0,$fc,$fe,$fe,$fe,$fc,$f8,$f0,$f0 ; c020
    db $00,$00,$00,$04,$0e,$0e,$1e,$1c,$07,$0f,$0f,$0b,$01,$00,$00,$00 ; c030
    db $00,$00,$00,$60,$70,$70,$70,$38,$e0,$f0,$f0,$98,$88,$00,$00,$00 ; c040
    db $3c,$1c,$1c,$0e,$0e,$07,$0f,$1e,$00,$1c,$00,$0e,$00,$07,$05,$0a ; c050
    db $38,$18,$1c,$0c,$0c,$0c,$1e,$3e,$00,$18,$00,$0c,$00,$0c,$0a,$16 ; c060
    db $03,$03,$0e,$38,$60,$00,$00,$00,$00,$03,$0e,$38,$60,$00,$00,$00 ; c070
    db $7f,$bc,$bc,$3c,$1c,$08,$04,$0f,$0f,$67,$67,$e7,$77,$3f,$0f,$0f ; c080
    db $00,$00,$00,$00,$00,$00,$00,$c0,$00,$80,$80,$80,$80,$80,$c0,$c0 ; c090
    db $00,$00,$70,$f8,$f0,$70,$38,$3c,$0f,$3f,$0f,$07,$03,$70,$00,$3c ; c0a0
    db $00,$00,$00,$00,$20,$e0,$e0,$e0,$c0,$e0,$e0,$e0,$c0,$00,$00,$00 ; c0b0
    db $1c,$0e,$06,$0e,$1c,$00,$00,$00,$00,$0e,$02,$06,$08,$00,$00,$00 ; c0c0
    db $e0,$f0,$f0,$70,$38,$18,$38,$78,$00,$f0,$00,$70,$00,$18,$28,$30 ; c0d0
    db $01,$01,$01,$03,$06,$0c,$18,$10,$00,$00,$01,$03,$06,$0c,$18,$10 ; c0e0
    db $00,$00,$70,$fc,$7e,$7e,$7f,$3f,$0f,$3f,$0f,$03,$07,$08,$12,$14 ; c0f0
    db $00,$00,$00,$00,$00,$00,$00,$80,$c0,$e0,$e0,$c0,$80,$00,$00,$80 ; c100
    db $0f,$01,$01,$01,$03,$00,$00,$00,$05,$01,$00,$01,$01,$00,$00,$00 ; c110
    db $e0,$f0,$e0,$c0,$00,$00,$00,$00,$a0,$70,$20,$40,$00,$00,$00,$00 ; c120
    db $1c,$0e,$7f,$ff,$87,$7f,$7f,$7f,$1c,$3e,$7f,$cf,$ff,$07,$07,$07 ; c130
    db $07,$07,$17,$3f,$3f,$06,$06,$0f,$3c,$7c,$ec,$c5,$47,$7f,$0f,$0f ; c140
    db $80,$80,$80,$80,$00,$00,$00,$c0,$f8,$fc,$fc,$fc,$fc,$f0,$e0,$c0 ; c150
    db $03,$03,$1f,$3f,$7f,$3f,$00,$03,$04,$0f,$00,$07,$02,$00,$00,$01 ; c160
    db $c0,$e0,$f0,$f8,$f0,$e0,$e0,$e0,$30,$d8,$28,$e0,$00,$e0,$e0,$60 ; c170
    db $00,$00,$00,$00,$00,$0e,$0e,$0e,$1f,$1f,$3f,$3f,$1e,$00,$00,$00 ; c180
    db $40,$e0,$e0,$e0,$e0,$e0,$f0,$78,$80,$e0,$00,$e0,$00,$e0,$e0,$68 ; c190
    db $0e,$0e,$0e,$0e,$0e,$0e,$1e,$3e,$00,$0e,$00,$0e,$00,$0e,$0e,$16 ; c1a0
    db $00,$00,$40,$6c,$7e,$7e,$7c,$7e,$7e,$7f,$3f,$13,$01,$00,$00,$06 ; c1b0
    db $3f,$3b,$32,$70,$70,$e0,$c0,$00,$3f,$01,$32,$00,$70,$20,$c0,$00 ; c1c0
    db $00,$00,$00,$00,$00,$e0,$e0,$e0,$e0,$f0,$f0,$f0,$f0,$00,$00,$00 ; c1d0
    db $e0,$e0,$e0,$e0,$e0,$e0,$f0,$f8,$00,$e0,$00,$e0,$00,$e0,$a0,$f0 ; c1e0
    db $07,$07,$0f,$7f,$ff,$07,$03,$0f,$0c,$3c,$30,$00,$00,$18,$1c,$0f ; c1f0
    db $90,$80,$84,$8c,$0c,$fc,$f8,$e0,$f0,$f8,$f8,$f0,$f0,$00,$00,$e0 ; c200
    db $01,$03,$07,$07,$07,$07,$07,$03,$01,$03,$07,$07,$07,$07,$3f,$3f ; c210
    db $80,$c0,$e0,$e0,$e0,$e0,$e0,$c0,$80,$c0,$e0,$e0,$e0,$e0,$e0,$e0 ; c220
    db $03,$03,$01,$00,$00,$00,$04,$03,$1f,$1f,$0f,$07,$07,$07,$07,$0f ; c230
    db $c0,$c0,$80,$00,$00,$00,$00,$c0,$f0,$f8,$f8,$f0,$e0,$e0,$e0,$c0 ; c240
    db $10,$18,$3c,$7c,$f0,$e0,$f0,$70,$0f,$07,$03,$01,$00,$e0,$20,$50 ; c250
    db $38,$38,$1c,$38,$70,$00,$00,$00,$20,$18,$0c,$18,$30,$00,$00,$00 ; c260
    db $00,$00,$00,$00,$00,$00,$00,$00,$07,$0f,$0f,$07,$07,$07,$03,$01 ; c270
    db $70,$30,$30,$00,$00,$00,$30,$c0,$f8,$f8,$f0,$f0,$f0,$f0,$f0,$f8 ; c280
    db $00,$00,$00,$04,$0e,$0f,$0e,$0e,$01,$03,$07,$03,$01,$00,$00,$00 ; c290
    db $00,$04,$04,$0c,$18,$38,$38,$3c,$f8,$f8,$fc,$f0,$f8,$20,$30,$3c ; c2a0
    db $0e,$0e,$0e,$0e,$0e,$1e,$3e,$00,$0e,$00,$0e,$00,$0e,$0e,$16,$00 ; c2b0
    db $07,$03,$03,$03,$33,$7b,$73,$61,$04,$00,$1c,$3c,$0e,$06,$06,$07 ; c2c0
    db $f8,$f8,$f8,$f8,$c0,$c6,$ce,$fe,$38,$28,$28,$38,$7c,$78,$70,$00 ; c2d0
    db $63,$e0,$e0,$1c,$3f,$3f,$1e,$00,$03,$07,$0f,$03,$00,$00,$00,$00 ; c2e0
    db $fc,$9c,$1e,$3e,$3c,$70,$78,$00,$00,$60,$fc,$c2,$38,$60,$70,$00 ; c2f0
    db $1c,$26,$63,$63,$63,$32,$1c,$00,$1c,$26,$63,$63,$63,$32,$1c,$00 ; c300
    db $0c,$1c,$0c,$0c,$0c,$0c,$3f,$00,$0c,$1c,$0c,$0c,$0c,$0c,$3f,$00 ; c310
    db $3e,$63,$07,$1e,$3c,$70,$7f,$00,$3e,$63,$07,$1e,$3c,$70,$7f,$00 ; c320
    db $3f,$06,$0c,$1e,$03,$63,$3e,$00,$3f,$06,$0c,$1e,$03,$63,$3e,$00 ; c330
    db $0e,$1e,$36,$66,$7f,$06,$06,$00,$0e,$1e,$36,$66,$7f,$06,$06,$00 ; c340
    db $7e,$60,$7e,$03,$03,$63,$3e,$00,$7e,$60,$7e,$03,$03,$63,$3e,$00 ; c350
    db $1e,$30,$60,$7e,$63,$63,$3e,$00,$1e,$30,$60,$7e,$63,$63,$3e,$00 ; c360
    db $7f,$63,$06,$0c,$18,$18,$18,$00,$7f,$63,$06,$0c,$18,$18,$18,$00 ; c370
    db $3c,$62,$72,$3c,$4f,$43,$3e,$00,$3c,$62,$72,$3c,$4f,$43,$3e,$00 ; c380
    db $3e,$63,$63,$3f,$03,$06,$3c,$00,$3e,$63,$63,$3f,$03,$06,$3c,$00 ; c390
    db $7e,$63,$63,$63,$7e,$60,$60,$00,$7e,$63,$63,$63,$7e,$60,$60,$00 ; c3a0
    db $1c,$36,$63,$63,$7f,$63,$63,$00,$1c,$36,$63,$63,$7f,$63,$63,$00 ; c3b0
    db $63,$63,$63,$63,$63,$63,$3e,$00,$63,$63,$63,$63,$63,$63,$3e,$00 ; c3c0
    db $3c,$66,$60,$3e,$03,$63,$3e,$00,$3c,$66,$60,$3e,$03,$63,$3e,$00 ; c3d0
    db $3f,$30,$30,$3e,$30,$30,$3f,$00,$3f,$30,$30,$3e,$30,$30,$3f,$00 ; c3e0
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; c3f0
    db $00,$0c,$3f,$7f,$7f,$7f,$bf,$be,$00,$0c,$3e,$7e,$7f,$7f,$ff,$ff ; c400
    db $01,$01,$e8,$fc,$e2,$be,$7f,$7f,$00,$1e,$ff,$3f,$7f,$c3,$80,$80 ; c410
    db $e0,$f0,$38,$1c,$3e,$38,$e3,$ff,$00,$70,$80,$dc,$c0,$c0,$00,$00 ; c420
    db $00,$00,$00,$00,$01,$c3,$ff,$ff,$00,$00,$00,$00,$01,$03,$2b,$2f ; c430
    db $60,$e0,$f0,$18,$0c,$06,$03,$01,$00,$00,$10,$18,$0c,$06,$03,$01 ; c440
    db $81,$c1,$e3,$e2,$76,$34,$1c,$18,$01,$01,$03,$02,$06,$04,$04,$00 ; c450
    db $00,$30,$38,$38,$38,$38,$30,$70,$00,$00,$00,$00,$00,$00,$00,$00 ; c460
    db $e0,$e0,$30,$18,$0c,$06,$03,$01,$00,$00,$30,$18,$0c,$06,$03,$01 ; c470
    db $03,$07,$07,$0e,$1c,$38,$e0,$c0,$00,$00,$00,$00,$00,$00,$00,$00 ; c480
    db $c0,$60,$30,$18,$0c,$04,$00,$00,$c0,$60,$30,$18,$0c,$04,$00,$00 ; c490
    db $80,$e0,$38,$0e,$03,$07,$07,$03,$80,$e0,$38,$0e,$03,$00,$00,$00 ; c4a0
    db $03,$03,$03,$03,$03,$07,$07,$03,$00,$00,$00,$00,$00,$00,$00,$00 ; c4b0
    db $70,$fc,$7c,$1c,$78,$e0,$ff,$00,$00,$00,$00,$00,$00,$00,$3f,$00 ; c4c0
    db $00,$00,$00,$00,$00,$7f,$ff,$f0,$00,$00,$00,$00,$00,$00,$00,$00 ; c4d0
    db $00,$00,$00,$00,$00,$f0,$00,$00,$00,$00,$00,$00,$00,$70,$00,$00 ; c4e0
    db $00,$00,$00,$03,$03,$03,$7f,$3e,$00,$00,$00,$00,$00,$00,$00,$00 ; c4f0
    db $00,$00,$02,$02,$02,$02,$03,$03,$00,$00,$02,$02,$02,$00,$00,$00 ; c500
    db $07,$ff,$06,$06,$06,$06,$07,$07,$00,$f8,$00,$00,$00,$00,$00,$00 ; c510
    db $30,$70,$78,$2c,$26,$63,$e1,$c0,$00,$00,$18,$0c,$06,$03,$01,$00 ; c520
    db $07,$ff,$0e,$0c,$1c,$1c,$1c,$00,$00,$f0,$00,$00,$00,$00,$00,$00 ; c530
    db $30,$3c,$2e,$27,$63,$40,$c0,$80,$00,$00,$20,$20,$60,$40,$c0,$80 ; c540
    db $00,$06,$03,$7f,$ff,$8f,$7f,$7f,$00,$06,$0f,$7f,$bf,$ff,$0b,$0b ; c550
    db $18,$1c,$1e,$0e,$1e,$fc,$e0,$30,$00,$00,$00,$00,$00,$00,$00,$30 ; c560
    db $18,$0c,$06,$03,$01,$00,$00,$00,$18,$0c,$06,$03,$01,$00,$00,$00 ; c570
    db $fc,$00,$00,$00,$00,$00,$00,$00,$fc,$00,$00,$00,$00,$00,$00,$00 ; c580
    db $e0,$e0,$f8,$fe,$ff,$fc,$e0,$c0,$e0,$e0,$f8,$fe,$ff,$fc,$f0,$30 ; c590
    db $7f,$78,$1c,$3f,$7f,$27,$03,$07,$1c,$09,$1f,$0e,$6f,$07,$07,$01 ; c5a0
    db $80,$03,$0e,$00,$80,$c0,$c0,$f0,$60,$f3,$fe,$f0,$70,$b0,$b0,$00 ; c5b0
    db $01,$01,$01,$01,$01,$03,$02,$02,$02,$02,$02,$02,$06,$04,$05,$05 ; c5c0
    db $80,$40,$40,$40,$40,$00,$00,$00,$70,$b0,$b0,$b0,$b8,$f8,$f8,$f8 ; c5d0
    db $06,$07,$07,$07,$07,$06,$0c,$00,$01,$06,$07,$07,$07,$00,$02,$3e ; c5e0
    db $08,$f8,$38,$1c,$0c,$0c,$0c,$00,$f0,$08,$38,$1c,$0c,$02,$02,$1c ; c5f0
    db $01,$07,$1f,$3f,$7f,$7f,$33,$3b,$01,$07,$1f,$3f,$1f,$0f,$13,$38 ; c600
    db $e0,$f0,$f8,$f8,$fc,$fc,$fc,$fe,$e0,$f0,$f8,$f8,$fc,$fc,$fc,$fe ; c610
    db $1b,$1e,$0f,$3f,$77,$27,$02,$07,$18,$1d,$0e,$0e,$66,$00,$05,$00 ; c620
    db $be,$03,$0e,$00,$00,$00,$00,$f0,$7e,$f3,$fe,$f0,$f0,$f0,$f0,$00 ; c630
    db $03,$02,$06,$14,$1c,$1c,$1c,$1c,$04,$0d,$09,$0b,$13,$1b,$1b,$1b ; c640
    db $00,$80,$80,$80,$80,$00,$00,$04,$f0,$70,$70,$78,$78,$f8,$fc,$f8 ; c650
    db $1e,$19,$31,$00,$00,$00,$00,$00,$1d,$00,$09,$f8,$00,$00,$00,$00 ; c660
    db $18,$fc,$fc,$e0,$00,$00,$00,$00,$e6,$1a,$fa,$e6,$00,$00,$00,$00 ; c670
    db $03,$07,$0f,$1f,$3f,$7f,$ff,$07,$03,$07,$0f,$1f,$3f,$7f,$ff,$00 ; c680
    db $17,$12,$11,$7b,$f3,$f4,$f4,$7f,$1c,$1f,$1f,$06,$4e,$7f,$7f,$90 ; c690
    db $e0,$40,$80,$e0,$fc,$7e,$3e,$fe,$30,$f8,$7c,$7e,$72,$fc,$fc,$1c ; c6a0
    db $16,$15,$15,$15,$15,$14,$15,$1e,$79,$3a,$1a,$1a,$1a,$1b,$1a,$11 ; c6b0
    db $0c,$00,$00,$30,$70,$f0,$70,$30,$f2,$fc,$f0,$c0,$b8,$78,$f8,$f0 ; c6c0
    db $1e,$1e,$17,$17,$03,$03,$06,$00,$1f,$1e,$17,$17,$03,$00,$01,$0f ; c6d0
    db $30,$48,$00,$00,$00,$00,$00,$00,$00,$30,$78,$00,$00,$00,$00,$00 ; c6e0
    db $01,$01,$01,$33,$3a,$3e,$1e,$1f,$06,$0e,$1e,$0c,$35,$39,$1d,$1c ; c6f0
    db $80,$40,$40,$40,$20,$00,$02,$0c,$78,$b8,$bc,$bc,$de,$fe,$fc,$f0 ; c700
    db $0f,$06,$0e,$00,$00,$00,$00,$00,$0e,$05,$01,$1e,$00,$00,$00,$00 ; c710
    db $fc,$1e,$0e,$0e,$06,$06,$0e,$00,$0c,$1e,$0e,$0e,$06,$05,$01,$1e ; c720
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; c730
    db $1f,$1f,$3c,$38,$78,$20,$c0,$00,$1e,$1e,$3f,$18,$08,$d0,$20,$c0 ; c740
    db $f0,$00,$00,$00,$00,$00,$00,$00,$00,$80,$00,$00,$00,$00,$00,$00 ; c750
    db $20,$20,$30,$10,$10,$00,$04,$0e,$20,$20,$30,$10,$10,$00,$04,$0e ; c760
    db $7f,$78,$1c,$0e,$0f,$07,$03,$07,$1c,$09,$1f,$0f,$0f,$07,$03,$01 ; c770
    db $80,$08,$08,$08,$0c,$84,$84,$f6,$70,$f8,$f8,$f8,$fc,$f4,$f4,$06 ; c780
    db $07,$0a,$0a,$12,$12,$1e,$0e,$06,$00,$05,$05,$0d,$0d,$11,$0d,$05 ; c790
    db $02,$82,$82,$80,$80,$00,$08,$38,$f2,$7a,$7a,$78,$78,$f8,$f0,$c8 ; c7a0
    db $03,$01,$02,$00,$00,$00,$00,$00,$03,$00,$01,$07,$00,$00,$00,$00 ; c7b0
    db $f8,$b8,$38,$38,$38,$18,$10,$00,$38,$b8,$b8,$b8,$00,$00,$2c,$3e ; c7c0
    db $1b,$1e,$0f,$0f,$07,$07,$02,$07,$18,$1d,$0e,$0e,$06,$00,$05,$00 ; c7d0
    db $08,$08,$08,$0c,$04,$04,$04,$f6,$f8,$f8,$f8,$fc,$f4,$f4,$f4,$06 ; c7e0
    db $1e,$7f,$ff,$ff,$ff,$ff,$7f,$3f,$1e,$7f,$ff,$ff,$ff,$ff,$7f,$3f ; c7f0
    db $10,$bf,$c0,$c0,$c0,$9f,$bf,$1f,$00,$87,$fc,$ff,$ff,$ef,$df,$ef ; c800
    db $00,$ff,$00,$41,$63,$e3,$ff,$ff,$0e,$ff,$3f,$be,$9d,$fd,$f3,$f1 ; c810
    db $00,$f8,$80,$c0,$e0,$f2,$fe,$b8,$00,$f8,$00,$c0,$e1,$f1,$f9,$be ; c820
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; c830
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; c840
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; c850
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; c860
    db $00,$01,$07,$0f,$1f,$3f,$7f,$00,$00,$01,$07,$0f,$1f,$3f,$7f,$00 ; c870
    db $00,$c0,$f0,$f8,$fc,$fe,$ff,$ec,$00,$c0,$f0,$f8,$fc,$fe,$ff,$00 ; c880
    db $03,$03,$01,$02,$02,$03,$1f,$3f,$00,$07,$0f,$1f,$1f,$3f,$2f,$1f ; c890
    db $ee,$8e,$0e,$1e,$37,$f7,$f7,$7d,$70,$f8,$fe,$fe,$df,$8f,$8b,$e2 ; c8a0
    db $3c,$24,$28,$11,$01,$03,$02,$06,$1f,$1b,$17,$07,$07,$07,$07,$07 ; c8b0
    db $42,$c0,$a0,$a0,$a0,$80,$80,$8c,$f8,$f8,$dc,$dc,$5c,$7c,$7c,$70 ; c8c0
    db $04,$0f,$0f,$07,$07,$06,$0c,$00,$07,$0c,$0f,$07,$07,$00,$02,$3e ; c8d0
    db $fc,$9c,$1c,$1c,$0c,$0c,$0c,$00,$0c,$1c,$1c,$1c,$0c,$00,$02,$1f ; c8e0
    db $03,$07,$0f,$0f,$1f,$1f,$1f,$3f,$03,$07,$0f,$0f,$1f,$1f,$1f,$3f ; c8f0
    db $00,$00,$00,$07,$07,$00,$00,$00,$03,$07,$07,$00,$00,$07,$07,$03 ; c900
    db $06,$07,$03,$83,$03,$03,$07,$23,$c0,$e0,$f3,$73,$f3,$f3,$ef,$ff ; c910
    db $00,$00,$00,$01,$01,$02,$14,$1f,$0f,$1f,$3f,$3f,$3f,$1f,$0f,$07 ; c920
    db $41,$40,$80,$00,$00,$00,$00,$e0,$ff,$fe,$fc,$f8,$f8,$f0,$e0,$e0 ; c930
    db $00,$00,$00,$00,$00,$00,$00,$00,$0f,$0f,$1f,$1f,$1f,$1e,$3e,$3c ; c940
    db $00,$00,$00,$00,$00,$00,$00,$00,$e0,$f0,$f0,$f8,$f8,$7c,$3c,$3c ; c950
    db $1c,$1e,$0e,$0e,$06,$03,$07,$1f,$1c,$1e,$0e,$0e,$06,$03,$05,$0b ; c960
    db $1c,$1c,$1c,$0c,$0c,$0c,$0e,$1f,$1c,$1c,$1c,$0c,$0c,$0c,$0c,$1a ; c970
    db $00,$00,$00,$80,$00,$00,$08,$18,$c0,$e0,$f0,$70,$f0,$f0,$e0,$e0 ; c980
    db $00,$00,$00,$31,$31,$12,$04,$07,$07,$0f,$1f,$0f,$0f,$0f,$0f,$07 ; c990
    db $3c,$4c,$8c,$0e,$06,$00,$00,$e0,$e4,$fc,$fe,$fe,$fe,$fe,$f0,$e0 ; c9a0
    db $00,$00,$00,$80,$00,$00,$00,$00,$c0,$e0,$f0,$70,$f0,$f0,$e0,$e0 ; c9b0
    db $00,$00,$00,$01,$61,$62,$3f,$3f,$07,$0f,$0f,$1f,$1f,$1f,$07,$0f ; c9c0
    db $20,$40,$80,$00,$00,$00,$e0,$e0,$f0,$f8,$fc,$fc,$fc,$fc,$f8,$f0 ; c9d0
    db $00,$00,$00,$01,$07,$1f,$fc,$7f,$03,$07,$07,$07,$07,$1f,$3f,$1f ; c9e0
    db $00,$00,$00,$00,$00,$00,$00,$e0,$f0,$f8,$f8,$f8,$f0,$f0,$e0,$e0 ; c9f0
    db $0f,$13,$27,$27,$47,$47,$42,$7e,$7c,$ff,$ff,$ff,$ff,$ff,$7e,$7e ; ca00
    db $00,$00,$60,$70,$38,$3c,$1c,$0e,$3f,$7f,$7f,$7f,$3f,$3c,$1c,$0e ; ca10
    db $00,$00,$00,$00,$00,$00,$00,$04,$e0,$f0,$f0,$f0,$f0,$f8,$78,$3c ; ca20
    db $06,$0e,$3e,$00,$00,$00,$00,$00,$06,$0e,$3e,$00,$00,$00,$00,$00 ; ca30
    db $1c,$1c,$0e,$0e,$06,$07,$0e,$18,$1c,$1c,$0e,$0e,$06,$03,$06,$08 ; ca40
    db $00,$00,$00,$00,$00,$00,$08,$3c,$3f,$3f,$7f,$7e,$fc,$f8,$f8,$fc ; ca50
    db $3e,$0f,$07,$03,$07,$0e,$00,$00,$3e,$0f,$07,$03,$03,$04,$00,$00 ; ca60
    db $00,$00,$00,$04,$07,$03,$00,$00,$03,$07,$0f,$0b,$08,$0c,$07,$03 ; ca70
    db $00,$00,$00,$20,$e8,$cc,$0c,$0c,$c0,$e0,$f0,$d0,$10,$30,$e0,$cc ; ca80
    db $00,$00,$00,$01,$12,$0a,$0c,$0f,$0f,$1f,$1f,$1f,$1f,$0f,$0f,$0f ; ca90
    db $2e,$4e,$8e,$06,$00,$00,$00,$e0,$fe,$fe,$fe,$fe,$fc,$f0,$e0,$e0 ; caa0
    db $00,$00,$00,$00,$00,$00,$04,$1c,$0f,$1f,$1f,$3f,$3e,$3c,$3c,$1c ; cab0
    db $1c,$0e,$0e,$06,$0e,$1e,$00,$00,$1c,$0e,$0e,$06,$06,$1a,$00,$00 ; cac0
    db $0f,$1f,$1d,$38,$30,$70,$f0,$00,$0f,$1f,$1d,$38,$30,$30,$50,$00 ; cad0
    db $c0,$e0,$e0,$78,$18,$38,$70,$00,$c0,$e0,$e0,$78,$18,$18,$30,$00 ; cae0
    db $08,$08,$24,$c0,$03,$24,$10,$10,$18,$18,$3c,$ff,$ff,$3c,$18,$18 ; caf0
    db $20,$40,$80,$00,$00,$00,$00,$e0,$ff,$ff,$ff,$ff,$fc,$f8,$f0,$e0 ; cb00
    db $3f,$3e,$60,$00,$00,$00,$00,$00,$fc,$f8,$e0,$00,$00,$00,$00,$00 ; cb10
    db $3f,$1f,$00,$00,$00,$00,$00,$00,$0f,$07,$00,$00,$00,$00,$00,$00 ; cb20
    db $c0,$c0,$c0,$00,$02,$04,$04,$07,$ff,$ff,$ff,$0f,$07,$07,$07,$07 ; cb30
    db $00,$00,$00,$00,$00,$00,$00,$e0,$f0,$f8,$f8,$f8,$f0,$f0,$e0,$e0 ; cb40
    db $03,$06,$0c,$00,$00,$00,$00,$00,$03,$06,$0c,$00,$20,$60,$40,$00 ; cb50
    db $08,$18,$10,$30,$20,$60,$40,$c0,$08,$18,$10,$30,$20,$60,$40,$c0 ; cb60
    db $00,$00,$00,$00,$20,$60,$40,$c0,$00,$00,$00,$00,$20,$60,$40,$c0 ; cb70
    db $00,$00,$00,$00,$00,$00,$00,$ff,$00,$00,$00,$00,$00,$00,$00,$ff ; cb80
    db $00,$18,$0c,$0c,$06,$04,$00,$00,$00,$26,$73,$f3,$f9,$fb,$7f,$3e ; cb90
    db $00,$00,$f0,$0c,$02,$00,$01,$01,$00,$01,$ff,$ff,$ff,$ff,$ff,$ff ; cba0
    db $00,$0c,$1e,$0f,$00,$00,$f8,$fc,$f0,$fc,$fe,$ff,$ff,$ff,$e7,$fb ; cbb0
    db $00,$00,$00,$00,$01,$63,$7f,$7f,$00,$00,$00,$00,$00,$e1,$fe,$ff ; cbc0
    db $00,$3c,$fa,$0f,$27,$7b,$4e,$00,$00,$3c,$46,$79,$3d,$85,$7e,$00 ; cbd0
    db $01,$07,$21,$16,$08,$66,$01,$27,$01,$04,$3e,$0b,$ff,$19,$07,$28 ; cbe0
    db $f8,$fe,$ff,$df,$6d,$7b,$b6,$fc,$f8,$0e,$43,$2d,$f3,$85,$ce,$7c ; cbf0
    db $00,$00,$08,$38,$1c,$10,$00,$00,$00,$00,$08,$38,$1c,$10,$00,$00 ; cc00
    db $00,$00,$24,$18,$18,$24,$00,$00,$00,$00,$24,$18,$18,$24,$00,$00 ; cc10
    db $00,$00,$00,$08,$04,$02,$01,$1f,$00,$00,$00,$08,$04,$02,$01,$1f ; cc20
    db $00,$00,$80,$80,$88,$90,$a0,$c0,$00,$00,$80,$80,$88,$90,$a0,$c0 ; cc30
    db $00,$00,$00,$09,$07,$03,$00,$00,$00,$00,$00,$09,$07,$03,$00,$00 ; cc40
    db $38,$38,$78,$f0,$e0,$c0,$00,$00,$38,$38,$78,$f0,$e0,$c0,$00,$00 ; cc50
    db $00,$00,$00,$20,$10,$18,$18,$18,$00,$00,$00,$20,$10,$18,$18,$18 ; cc60
    db $00,$00,$38,$7c,$7c,$7c,$7c,$38,$00,$00,$08,$04,$04,$04,$4c,$38 ; cc70
    db $07,$0f,$0f,$07,$00,$00,$00,$00,$07,$0f,$1f,$0f,$06,$00,$00,$00 ; cc80
    db $e0,$f8,$78,$38,$10,$00,$00,$00,$f0,$f8,$f8,$78,$30,$00,$00,$00 ; cc90
    db $07,$0e,$1f,$3e,$3f,$1f,$0f,$77,$07,$0e,$3f,$7f,$7f,$7f,$3f,$7f ; cca0
    db $78,$fc,$fe,$7c,$b8,$de,$df,$fe,$78,$fc,$fe,$fe,$fc,$fe,$ff,$ff ; ccb0
    db $7f,$7b,$77,$37,$1b,$0f,$06,$00,$ff,$ff,$ff,$ff,$7f,$3f,$1e,$0c ; ccc0
    db $fc,$d8,$bc,$fe,$fe,$7c,$38,$00,$ff,$fe,$fc,$fe,$fe,$fe,$fc,$38 ; ccd0
    db $00,$00,$03,$07,$0f,$1f,$1f,$1f,$00,$00,$03,$07,$0f,$1f,$1f,$1f ; cce0
    db $00,$00,$00,$18,$99,$18,$00,$00,$00,$00,$00,$66,$e7,$66,$00,$00 ; ccf0
    db $00,$00,$30,$30,$00,$00,$00,$41,$00,$3c,$0c,$0c,$3c,$18,$3e,$3e ; cd00
    db $38,$fe,$4f,$17,$6b,$5f,$b6,$3c,$38,$06,$73,$39,$95,$7b,$4e,$3c ; cd10
    db $18,$08,$3c,$3c,$7c,$38,$10,$82,$18,$18,$3c,$34,$64,$00,$6c,$7c ; cd20
    db $00,$00,$03,$03,$81,$61,$18,$06,$03,$07,$04,$04,$86,$62,$1b,$07 ; cd30
    db $00,$00,$00,$60,$40,$10,$30,$00,$00,$80,$e0,$90,$b8,$e8,$c8,$c0 ; cd40
    db $80,$30,$18,$00,$00,$00,$00,$00,$f8,$4c,$64,$3a,$01,$00,$00,$00 ; cd50
    db $00,$00,$80,$60,$18,$04,$02,$39,$00,$00,$80,$60,$18,$04,$7a,$c7 ; cd60
    db $60,$08,$12,$06,$00,$00,$00,$00,$9f,$f7,$ec,$78,$38,$00,$00,$00 ; cd70
    db $00,$00,$40,$60,$20,$00,$00,$00,$c0,$f0,$bc,$9a,$d1,$60,$00,$00 ; cd80
    db $00,$20,$12,$04,$20,$48,$04,$00,$00,$62,$36,$1c,$38,$6c,$46,$00 ; cd90
    db $0f,$07,$00,$00,$00,$0c,$1f,$3f,$09,$0f,$0f,$07,$07,$0f,$1f,$3f ; cda0
    db $f8,$f0,$30,$78,$7c,$7e,$3e,$9c,$9c,$fc,$fc,$fc,$fc,$fe,$3e,$9c ; cdb0
    db $00,$00,$00,$00,$00,$00,$0f,$0b,$00,$00,$00,$07,$0f,$0f,$09,$0d ; cdc0
    db $00,$00,$00,$00,$00,$00,$f0,$b8,$00,$00,$00,$f0,$f8,$fc,$9c,$dc ; cdd0
    db $0f,$27,$30,$38,$38,$3c,$1e,$00,$09,$2f,$3f,$3f,$3f,$3f,$1e,$00 ; cde0
    db $f8,$f0,$00,$00,$00,$1c,$3e,$3f,$9c,$fc,$fc,$fc,$fc,$fc,$3e,$3f ; cdf0
    db $00,$00,$00,$3c,$7e,$ff,$ff,$ff,$00,$00,$00,$3c,$7e,$ff,$df,$85 ; ce00
    db $07,$07,$04,$04,$04,$04,$04,$04,$00,$04,$0f,$1f,$3f,$3f,$3f,$3f ; ce10
    db $f0,$f0,$40,$40,$40,$c0,$60,$40,$70,$f0,$f0,$f8,$fc,$3c,$9c,$fc ; ce20
    db $04,$00,$10,$30,$21,$01,$01,$01,$7f,$7f,$6f,$cf,$df,$ff,$7f,$1f ; ce30
    db $40,$00,$00,$00,$00,$00,$00,$00,$f8,$f8,$f8,$fc,$fe,$fe,$fe,$fc ; ce40
    db $01,$01,$03,$03,$07,$07,$0f,$1f,$1f,$1f,$1d,$3d,$3b,$7b,$77,$ef ; ce50
    db $00,$00,$80,$80,$c0,$c0,$e0,$f0,$f8,$f8,$78,$7c,$bc,$be,$de,$ef ; ce60
    db $00,$00,$00,$00,$38,$18,$00,$00,$00,$00,$00,$01,$07,$07,$07,$07 ; ce70
    db $1f,$1f,$12,$12,$12,$12,$12,$02,$01,$13,$7f,$ff,$ff,$ff,$ff,$ff ; ce80
    db $c0,$c0,$00,$00,$00,$00,$00,$00,$c0,$c0,$c0,$e0,$e0,$f0,$f0,$f0 ; ce90
    db $00,$00,$00,$00,$00,$00,$00,$00,$07,$03,$03,$01,$00,$00,$00,$00 ; cea0
    db $00,$01,$03,$08,$08,$08,$08,$0c,$ff,$fe,$fc,$9f,$1f,$1f,$1f,$1b ; ceb0
    db $00,$80,$00,$00,$20,$20,$30,$10,$f0,$70,$f0,$e0,$e0,$e0,$f0,$f0 ; cec0
    db $1c,$1c,$3e,$3e,$3f,$3f,$1f,$03,$1b,$1b,$3d,$3d,$3e,$3e,$1f,$0f ; ced0
    db $10,$00,$00,$00,$00,$00,$00,$00,$f0,$f0,$f0,$f8,$f8,$fc,$fe,$ff ; cee0
    db $00,$00,$00,$04,$04,$04,$04,$04,$ff,$ff,$ff,$9f,$1f,$1f,$1f,$1f ; cef0
    db $00,$00,$00,$60,$e0,$60,$30,$10,$f8,$f8,$f8,$98,$10,$a0,$f0,$f0 ; cf00
    db $0e,$0e,$1e,$1f,$1f,$0f,$0f,$07,$15,$15,$0d,$0e,$1e,$0f,$0f,$07 ; cf10
    db $10,$00,$00,$00,$00,$80,$c0,$e0,$f0,$e0,$e0,$f0,$f0,$70,$b8,$dc ; cf20
    db $3c,$42,$89,$85,$85,$81,$42,$3c,$00,$3c,$76,$7a,$7a,$7e,$3c,$00 ; cf30
    db $3c,$7e,$ff,$fd,$fd,$fb,$76,$3c,$00,$00,$00,$02,$02,$04,$08,$00 ; cf40
    db $00,$00,$00,$1e,$03,$06,$00,$00,$00,$00,$00,$00,$fc,$38,$00,$00 ; cf50
    db $00,$00,$1c,$7e,$27,$3e,$00,$00,$00,$00,$1c,$02,$f9,$4e,$00,$00 ; cf60
    db $00,$00,$3c,$fe,$2f,$6b,$4e,$00,$00,$00,$3c,$06,$31,$9d,$76,$00 ; cf70
    db $00,$00,$f0,$e0,$c3,$07,$0f,$0f,$00,$00,$90,$60,$03,$c7,$ef,$ff ; cf80
    db $00,$00,$0f,$07,$c3,$e0,$f0,$f0,$00,$00,$09,$06,$c0,$e3,$f7,$ff ; cf90
    db $0f,$0f,$0f,$07,$04,$04,$04,$04,$fd,$fc,$f8,$fc,$ff,$ff,$ff,$ff ; cfa0
    db $f0,$f0,$d0,$40,$40,$40,$40,$40,$ff,$ff,$7f,$ff,$ff,$ff,$ff,$ff ; cfb0
    db $04,$04,$00,$10,$11,$11,$13,$13,$ff,$7f,$3f,$1f,$1f,$1f,$1d,$1d ; cfc0
    db $40,$40,$00,$08,$08,$08,$88,$88,$ff,$fe,$fc,$f8,$f8,$f8,$78,$78 ; cfd0
    db $03,$03,$07,$07,$07,$0f,$0f,$1f,$1d,$1d,$3b,$3b,$3b,$77,$77,$ef ; cfe0
    db $80,$80,$c0,$c0,$c0,$e0,$e0,$f8,$78,$78,$bc,$bc,$bc,$de,$de,$e7 ; cff0
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; d000
    db $00,$00,$00,$00,$00,$00,$00,$00,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; d010
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$00,$00,$00,$00,$00,$00,$00,$00 ; d020
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; d030
    db $ff,$00,$00,$ff,$00,$ff,$ff,$ff,$00,$ff,$ff,$00,$ff,$00,$ff,$ff ; d040
    db $ff,$41,$25,$11,$09,$05,$03,$01,$00,$00,$00,$00,$00,$00,$00,$00 ; d050
    db $ff,$82,$a4,$88,$90,$a0,$c0,$80,$00,$00,$00,$00,$00,$00,$00,$00 ; d060
    db $ff,$00,$00,$00,$00,$00,$00,$00,$00,$00,$ff,$ff,$ff,$ff,$ff,$ff ; d070
    db $ff,$00,$60,$30,$18,$0c,$06,$03,$00,$00,$df,$ef,$f7,$fb,$fd,$fe ; d080
    db $ff,$00,$e2,$e2,$e2,$e2,$e2,$e2,$00,$00,$dd,$dd,$dd,$dd,$dd,$dd ; d090
    db $ff,$00,$ff,$ff,$ff,$ff,$ff,$ff,$00,$00,$2f,$2f,$2f,$2f,$2f,$2f ; d0a0
    db $ff,$00,$06,$0c,$18,$30,$60,$c0,$00,$00,$fb,$f7,$ef,$df,$bf,$7f ; d0b0
    db $e2,$e2,$e2,$e2,$e2,$e2,$e2,$ff,$dd,$dd,$dd,$dd,$dd,$dd,$dd,$ff ; d0c0
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$2f,$2f,$2f,$2f,$2f,$2f,$2f,$ff ; d0d0
    db $00,$00,$00,$00,$00,$00,$00,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; d0e0
    db $ff,$00,$c0,$c0,$60,$60,$30,$30,$00,$00,$bf,$bf,$df,$df,$ef,$ef ; d0f0
    db $ff,$00,$03,$03,$06,$06,$0c,$0c,$00,$00,$fd,$fd,$fb,$fb,$f7,$f7 ; d100
    db $18,$18,$0c,$0c,$06,$06,$03,$03,$f7,$f7,$fb,$fb,$fd,$fd,$fe,$fe ; d110
    db $18,$18,$30,$30,$60,$60,$c0,$c0,$ef,$ef,$df,$df,$bf,$bf,$7f,$7f ; d120
    db $ff,$80,$80,$80,$80,$80,$80,$80,$ff,$80,$bf,$bf,$bf,$bf,$bf,$bf ; d130
    db $ff,$00,$00,$00,$00,$00,$00,$00,$ff,$00,$ff,$ff,$ff,$ff,$ff,$ff ; d140
    db $ff,$01,$01,$01,$01,$01,$01,$01,$ff,$01,$fd,$fd,$fd,$fd,$fd,$fd ; d150
    db $80,$80,$80,$80,$80,$80,$80,$80,$bf,$bf,$bf,$bf,$bf,$bf,$bf,$bf ; d160
    db $fe,$fe,$fe,$fe,$fe,$fe,$fe,$fe,$d1,$d1,$d1,$d1,$d1,$d1,$d1,$d1 ; d170
    db $82,$82,$82,$82,$82,$82,$82,$82,$7d,$7d,$7d,$7d,$7d,$7d,$7d,$7d ; d180
    db $5f,$5f,$5f,$5f,$5f,$5f,$5f,$5f,$a2,$a2,$a2,$a2,$a2,$a2,$a2,$a2 ; d190
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$6f,$6f,$6f,$6f,$6f,$6f,$6f,$6f ; d1a0
    db $01,$01,$01,$01,$01,$01,$01,$01,$fd,$fd,$fd,$fd,$fd,$fd,$fd,$fd ; d1b0
    db $88,$94,$94,$88,$80,$80,$80,$80,$bf,$bf,$bf,$bf,$bf,$bf,$bf,$bf ; d1c0
    db $11,$29,$29,$11,$01,$01,$01,$01,$fd,$fd,$fd,$fd,$fd,$fd,$fd,$fd ; d1d0
    db $bc,$a6,$83,$80,$80,$83,$a6,$b4,$83,$99,$80,$99,$bd,$bc,$99,$88 ; d1e0
    db $ff,$00,$fe,$fe,$fe,$fe,$fe,$fe,$00,$00,$d1,$d1,$d1,$d1,$d1,$d1 ; d1f0
    db $ff,$00,$82,$82,$82,$82,$82,$82,$00,$00,$7d,$7d,$7d,$7d,$7d,$7d ; d200
    db $ff,$00,$5f,$5f,$5f,$5f,$5f,$5f,$00,$00,$a2,$a2,$a2,$a2,$a2,$a2 ; d210
    db $ff,$00,$ff,$ff,$ff,$ff,$ff,$ff,$00,$00,$6f,$6f,$6f,$6f,$6f,$6f ; d220
    db $fe,$fe,$fe,$fe,$fe,$fe,$fe,$ff,$d1,$d1,$d1,$d1,$d1,$d1,$d1,$ff ; d230
    db $82,$82,$82,$82,$82,$82,$82,$ff,$7d,$7d,$7d,$7d,$7d,$7d,$7d,$ff ; d240
    db $5f,$5f,$5f,$5f,$5f,$5f,$5f,$ff,$a2,$a2,$a2,$a2,$a2,$a2,$a2,$ff ; d250
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$6f,$6f,$6f,$6f,$6f,$6f,$6f,$ff ; d260
    db $3c,$66,$43,$00,$00,$c3,$66,$34,$c3,$99,$80,$99,$3d,$3c,$99,$08 ; d270
    db $3d,$65,$41,$01,$01,$c1,$65,$35,$c1,$99,$81,$99,$3d,$3d,$99,$09 ; d280
    db $80,$80,$bc,$a6,$83,$80,$80,$ff,$99,$93,$83,$99,$bc,$bf,$80,$ff ; d290
    db $00,$00,$3c,$66,$43,$00,$00,$ff,$99,$d3,$c3,$99,$bc,$ff,$00,$ff ; d2a0
    db $01,$01,$3d,$65,$41,$01,$01,$ff,$99,$d1,$c1,$99,$bd,$fd,$01,$ff ; d2b0
    db $03,$1f,$7b,$ed,$75,$37,$3e,$18,$00,$01,$0f,$3f,$1f,$1c,$00,$00 ; d2c0
    db $c0,$f8,$de,$b7,$ae,$ec,$7c,$18,$00,$80,$f0,$fc,$f8,$38,$00,$00 ; d2d0
    db $ff,$ff,$ff,$ff,$ff,$ff,$00,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$00 ; d2e0
    db $00,$00,$40,$80,$80,$40,$e0,$e0,$00,$00,$00,$60,$60,$40,$80,$9f ; d2f0
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ee,$ee,$dd,$dd,$b9,$b9,$76,$76 ; d300
    db $27,$17,$97,$8f,$cf,$c7,$e7,$e7,$84,$84,$44,$44,$a4,$a4,$d4,$d4 ; d310
    db $e4,$e8,$e9,$f1,$f3,$e3,$e7,$e7,$81,$81,$82,$82,$85,$85,$8b,$8b ; d320
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$77,$77,$bb,$bb,$9d,$9d,$6e,$6e ; d330
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ef,$ef,$df,$df,$9f,$9f,$6f,$6f ; d340
    db $f7,$f7,$fb,$fb,$fd,$fd,$fe,$fe,$6c,$6c,$b4,$b4,$da,$da,$ed,$ed ; d350
    db $02,$44,$04,$22,$87,$57,$47,$2f,$40,$23,$23,$12,$14,$0c,$0c,$04 ; d360
    db $40,$82,$80,$45,$e1,$ea,$e2,$f4,$02,$64,$64,$48,$88,$90,$90,$80 ; d370
    db $ef,$ef,$df,$df,$bf,$bf,$7f,$7f,$96,$96,$ad,$ad,$db,$db,$b7,$b7 ; d380
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$f7,$f7,$fb,$fb,$f9,$f9,$f6,$f6 ; d390
    db $7f,$7f,$3f,$3f,$1f,$1f,$0f,$0f,$77,$77,$3b,$3b,$1d,$1d,$0e,$0e ; d3a0
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$f7,$f7,$eb,$eb,$dd,$dd,$be,$be ; d3b0
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$6f,$6f,$d7,$d7,$bb,$bb,$7d,$7d ; d3c0
    db $fe,$fe,$fc,$fc,$f8,$f8,$f0,$f0,$ee,$ee,$dc,$dc,$b8,$b8,$70,$70 ; d3d0
    db $07,$07,$03,$03,$01,$01,$00,$00,$07,$07,$03,$03,$01,$01,$00,$00 ; d3e0
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$7f,$7f,$bf,$bf,$df,$df,$ef,$ef ; d3f0
    db $00,$00,$02,$04,$04,$02,$07,$07,$00,$00,$00,$03,$03,$02,$04,$fc ; d400
    db $e0,$e0,$c0,$c0,$80,$80,$00,$00,$e0,$e0,$c0,$c0,$80,$80,$00,$00 ; d410
    db $00,$00,$00,$00,$00,$00,$00,$80,$00,$00,$00,$00,$00,$80,$80,$40 ; d420
    db $00,$00,$00,$00,$00,$00,$00,$01,$00,$00,$00,$00,$00,$01,$01,$02 ; d430
    db $ff,$e4,$e4,$e4,$e4,$e4,$e4,$ff,$80,$84,$84,$84,$84,$84,$84,$80 ; d440
    db $ff,$27,$27,$27,$27,$27,$27,$ff,$04,$24,$24,$24,$24,$24,$24,$04 ; d450
    db $e0,$e0,$e0,$e0,$e0,$e0,$e0,$e0,$80,$80,$80,$80,$80,$80,$80,$80 ; d460
    db $07,$07,$07,$07,$07,$07,$07,$07,$04,$04,$04,$04,$04,$04,$04,$04 ; d470
    db $00,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$00,$ff,$ff,$ff,$ff,$ff,$ff ; d480
    db $bf,$bf,$bf,$bf,$bf,$bf,$80,$ff,$7f,$7f,$7f,$7f,$7f,$7f,$7f,$00 ; d490
    db $ff,$01,$fd,$fd,$fd,$fd,$fd,$fd,$00,$fe,$fe,$fe,$fe,$fe,$fe,$fe ; d4a0
    db $ff,$00,$ff,$ff,$ff,$ff,$ff,$ff,$00,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; d4b0
    db $ff,$80,$bf,$bf,$bf,$bf,$bf,$bf,$00,$7f,$7f,$7f,$7f,$7f,$7f,$7f ; d4c0
    db $f9,$f9,$f9,$f9,$f9,$f9,$f9,$f9,$f6,$f6,$d6,$d6,$d6,$d6,$d6,$d6 ; d4d0
    db $fd,$fd,$fd,$fd,$fd,$fd,$01,$ff,$fe,$fe,$fe,$fe,$fe,$fe,$fe,$00 ; d4e0
    db $f9,$f9,$f9,$f9,$f9,$f9,$f9,$f9,$d6,$d6,$d6,$d6,$d6,$d6,$d6,$d6 ; d4f0
    db $ff,$ff,$fb,$fb,$f9,$f9,$f9,$f9,$d7,$d7,$d7,$d7,$d7,$d7,$d6,$d6 ; d500
    db $ff,$ff,$fd,$fd,$f9,$f9,$f9,$f9,$ee,$ee,$de,$de,$be,$be,$76,$76 ; d510
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$f7,$f7,$fb,$fb,$dd,$dd,$de,$de ; d520
    db $ff,$00,$00,$00,$00,$00,$00,$00,$ff,$ff,$00,$00,$00,$00,$00,$00 ; d530
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$fe,$00,$00,$00,$00,$00,$00,$01,$03 ; d540
    db $fe,$fe,$f1,$e6,$c8,$91,$22,$44,$03,$0f,$1f,$3e,$78,$f1,$e2,$c4 ; d550
    db $88,$91,$22,$44,$89,$13,$a7,$4f,$88,$91,$22,$44,$89,$13,$a7,$4f ; d560
    db $9e,$3c,$78,$f0,$e0,$c0,$80,$00,$9f,$3f,$7f,$ff,$ff,$ff,$ff,$ff ; d570
    db $9e,$3e,$7a,$f2,$e2,$e2,$e2,$e2,$9f,$3d,$7f,$ff,$ff,$df,$df,$df ; d580
    db $9f,$3f,$7f,$ff,$ff,$ff,$ff,$ff,$9f,$3f,$7f,$ff,$ef,$ef,$af,$2f ; d590
    db $7b,$3e,$1e,$0f,$07,$03,$03,$02,$fb,$fe,$fe,$ff,$ff,$ff,$ff,$ff ; d5a0
    db $13,$8b,$46,$22,$93,$ca,$e6,$f2,$13,$8b,$46,$22,$93,$ca,$e6,$f2 ; d5b0
    db $7f,$7f,$8f,$67,$13,$8b,$46,$22,$c2,$f2,$fa,$7e,$1e,$8f,$47,$23 ; d5c0
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$7f,$02,$02,$02,$02,$02,$02,$82,$c2 ; d5d0
    db $fb,$fe,$fe,$ef,$e7,$e3,$e3,$e2,$fb,$fe,$de,$df,$df,$df,$df,$df ; d5e0
    db $fb,$fe,$fe,$ff,$ff,$ff,$ff,$ff,$7b,$3e,$3e,$2f,$2f,$2f,$2f,$2f ; d5f0
    db $fb,$3e,$1e,$ff,$07,$ff,$ff,$ff,$7b,$fe,$fe,$0f,$ff,$03,$ff,$ff ; d600
    db $9f,$3e,$7a,$ff,$e2,$ff,$ff,$ff,$9e,$3f,$7f,$f2,$ff,$c2,$ff,$ff ; d610
    db $83,$c3,$7e,$02,$ff,$02,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$02,$ff,$ff ; d620
    db $ff,$02,$02,$02,$ff,$02,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$02,$ff,$ff ; d630
    db $02,$ff,$02,$02,$ff,$ff,$ff,$ff,$02,$ff,$02,$02,$ff,$ff,$ff,$ff ; d640
    db $ff,$ff,$ff,$fe,$fe,$fe,$fe,$fe,$03,$03,$03,$02,$02,$02,$02,$02 ; d650
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$02,$82,$82,$82,$82,$82,$82,$82 ; d660
    db $02,$02,$fe,$fe,$fe,$fe,$fe,$fe,$02,$02,$fe,$82,$82,$82,$82,$82 ; d670
    db $82,$82,$ff,$fe,$fe,$fe,$fe,$fe,$82,$82,$ff,$82,$82,$82,$82,$82 ; d680
    db $fe,$82,$fe,$fe,$fe,$fe,$fe,$fe,$82,$82,$fe,$82,$82,$82,$82,$82 ; d690
    db $ff,$ff,$ff,$ff,$ff,$fa,$c2,$0f,$02,$02,$02,$02,$02,$07,$3f,$f2 ; d6a0
    db $ff,$ff,$fe,$f2,$02,$1b,$73,$ef,$02,$02,$03,$0f,$ff,$e6,$8e,$12 ; d6b0
    db $df,$07,$03,$02,$82,$a6,$73,$ff,$22,$fa,$fe,$ff,$7f,$5b,$8e,$02 ; d6c0
    db $ff,$ff,$ff,$7f,$1f,$03,$c2,$ff,$02,$02,$02,$82,$e2,$fe,$3f,$02 ; d6d0
    db $ff,$ff,$ff,$ff,$ff,$fe,$7a,$c7,$02,$02,$02,$02,$02,$03,$87,$3a ; d6e0
    db $ff,$ff,$ff,$ff,$ff,$ff,$07,$ff,$02,$02,$02,$02,$02,$02,$fa,$02 ; d6f0
    db $ff,$f3,$fb,$fa,$fe,$fe,$fe,$fe,$02,$0e,$07,$07,$03,$03,$03,$03 ; d700
    db $ef,$27,$16,$96,$aa,$aa,$ab,$a6,$1a,$fe,$ff,$ff,$ff,$ff,$ff,$ff ; d710
    db $fe,$fe,$fe,$fe,$fe,$fe,$e6,$c2,$03,$03,$03,$03,$03,$03,$1b,$3f ; d720
    db $ab,$a6,$aa,$a2,$83,$87,$1f,$9f,$ff,$ff,$ff,$ff,$fe,$fa,$f2,$f2 ; d730
    db $cb,$e6,$ea,$f6,$f2,$fa,$9a,$8a,$3f,$1f,$1f,$0f,$0f,$07,$67,$77 ; d740
    db $23,$07,$4f,$0f,$2b,$87,$2f,$67,$fe,$fe,$fa,$f2,$f6,$fe,$fa,$fa ; d750
    db $ce,$c6,$e6,$e2,$f2,$f3,$3b,$1f,$3f,$3f,$3f,$3f,$7f,$7f,$ff,$ff ; d760
    db $43,$4f,$4f,$4b,$4b,$5e,$1f,$1f,$fe,$fe,$fa,$fe,$fe,$ff,$fb,$f2 ; d770
    db $ff,$ff,$ff,$7f,$3f,$c7,$03,$3f,$02,$02,$02,$82,$c2,$fa,$fe,$fa ; d780
    db $c3,$03,$7f,$ff,$ff,$ff,$ff,$ff,$fe,$fe,$82,$02,$02,$02,$02,$02 ; d790
    db $ff,$ff,$ff,$ff,$ff,$7f,$0f,$87,$02,$02,$02,$02,$02,$82,$fa,$fe ; d7a0
    db $9e,$ce,$e3,$f2,$ff,$fe,$ff,$ff,$7f,$3f,$1f,$0f,$0f,$07,$03,$03 ; d7b0
    db $9f,$8f,$66,$67,$8b,$06,$03,$f2,$f2,$fb,$ff,$fb,$ff,$ff,$ff,$ff ; d7c0
    db $87,$0f,$1f,$ff,$ff,$07,$ff,$1f,$fe,$fe,$fa,$fa,$52,$fa,$f2,$e2 ; d7d0
    db $ff,$ff,$ff,$fe,$fe,$e3,$c2,$fe,$02,$02,$02,$03,$03,$1f,$3f,$1f ; d7e0
    db $f7,$e6,$6a,$2b,$17,$07,$c7,$27,$1a,$3f,$bf,$ff,$ff,$ff,$ff,$ff ; d7f0
    db $ff,$cf,$9f,$1f,$3f,$3f,$3f,$7f,$02,$72,$e2,$e2,$c2,$c2,$c2,$82 ; d800
    db $c3,$c2,$fe,$ff,$ff,$ff,$ff,$ff,$3f,$3f,$03,$02,$02,$02,$02,$02 ; d810
    db $97,$67,$17,$c7,$e3,$fb,$fa,$db,$ff,$ff,$ff,$3f,$1f,$0f,$0f,$2f ; d820
    db $7f,$7f,$7f,$7f,$7f,$7f,$67,$43,$82,$82,$82,$82,$82,$c2,$da,$fe ; d830
    db $c6,$e2,$f2,$f2,$d6,$e3,$f6,$a6,$3f,$3f,$1f,$0f,$2f,$3f,$1f,$5f ; d840
    db $93,$27,$57,$2f,$4f,$1f,$1b,$13,$fe,$fa,$fa,$f2,$f2,$e2,$e6,$ee ; d850
    db $c2,$f2,$f2,$d2,$92,$7a,$fa,$fa,$7f,$3f,$1f,$3f,$7f,$ff,$9f,$0f ; d860
    db $73,$63,$67,$47,$4f,$cf,$9e,$ba,$fe,$fe,$fe,$fe,$fe,$fe,$ff,$ff ; d870
    db $ff,$ff,$ff,$ff,$ff,$fe,$f2,$e3,$02,$02,$02,$02,$02,$03,$1f,$3f ; d880
    db $e3,$f2,$fa,$ff,$ff,$e2,$ff,$fa,$3f,$3f,$1f,$1f,$0a,$1f,$0f,$07 ; d890
    db $fb,$f3,$66,$e6,$d3,$22,$c2,$0f,$0f,$9f,$ff,$df,$bf,$ff,$ff,$ff ; d8a0
    db $3b,$73,$c7,$0f,$ff,$7f,$ff,$ff,$fe,$fe,$fa,$f2,$f2,$e2,$c2,$82 ; d8b0
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$fe,$fe,$ff,$ff,$fb,$fb,$f7,$f7 ; d8c0
    db $e2,$e6,$c6,$e2,$87,$d7,$47,$2f,$e2,$e3,$e3,$d2,$96,$8e,$0e,$06 ; d8d0
    db $47,$87,$83,$47,$e3,$eb,$e2,$f6,$07,$67,$67,$4b,$8b,$93,$92,$82 ; d8e0
    db $ff,$ff,$e7,$c3,$83,$83,$83,$83,$02,$1a,$3e,$7e,$e7,$db,$db,$e7 ; d8f0
    db $0a,$f2,$ef,$83,$02,$82,$c2,$da,$f7,$0f,$12,$7e,$ff,$ff,$ff,$ff ; d900
    db $02,$02,$02,$02,$02,$02,$06,$07,$02,$02,$02,$02,$1f,$3f,$7b,$3a ; d910
    db $02,$03,$87,$82,$e7,$ee,$7a,$73,$02,$02,$7a,$7f,$1a,$13,$87,$8e ; d920
    db $fa,$f2,$da,$1e,$17,$03,$06,$02,$02,$0e,$27,$e3,$ea,$fe,$fb,$ff ; d930
    db $02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$c2,$e2,$f2,$e2,$c2 ; d940
    db $02,$02,$02,$02,$02,$02,$03,$03,$02,$02,$02,$02,$02,$02,$06,$3e ; d950
    db $06,$1f,$1f,$3e,$02,$be,$ff,$72,$1b,$02,$02,$03,$3f,$43,$02,$8f ; d960
    db $ff,$3f,$f2,$13,$03,$4f,$ba,$fe,$02,$c2,$0f,$ee,$fe,$be,$4f,$33 ; d970
    db $02,$02,$02,$fa,$fb,$4f,$03,$06,$c2,$fa,$fe,$06,$06,$b2,$fe,$fa ; d980
    db $02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$03,$03,$03,$07,$1f ; d990
    db $7e,$07,$03,$27,$ff,$7f,$f7,$e2,$83,$fa,$ff,$db,$07,$8f,$3f,$ff ; d9a0
    db $e2,$fa,$fe,$bf,$7f,$8f,$ee,$62,$7f,$f7,$c3,$c7,$9b,$fe,$f3,$ff ; d9b0
    db $06,$02,$0a,$fe,$fa,$9a,$3a,$1f,$ff,$ff,$ff,$f3,$07,$67,$c7,$e2 ; d9c0
    db $02,$02,$02,$02,$02,$02,$02,$f2,$f2,$fe,$ff,$f2,$e2,$fa,$fe,$0e ; d9d0
    db $02,$a2,$e3,$8f,$fa,$f2,$ea,$ff,$ff,$5f,$1e,$72,$1f,$ff,$ff,$ff ; d9e0
    db $03,$03,$cb,$ff,$7f,$3a,$1e,$fe,$ff,$ff,$3f,$ff,$fe,$ff,$e3,$03 ; d9f0
    db $e2,$a2,$e2,$f2,$ff,$7f,$3f,$7f,$ff,$ff,$9f,$0f,$02,$82,$c2,$82 ; da00
    db $1a,$df,$83,$07,$83,$bb,$fe,$3e,$e7,$22,$7e,$fa,$7e,$46,$03,$c3 ; da10
    db $0a,$f2,$e6,$83,$02,$02,$02,$02,$f7,$0f,$1b,$7e,$ff,$ff,$ff,$ff ; da20
    db $7a,$02,$22,$1f,$06,$e3,$63,$1e,$86,$ff,$df,$e2,$fa,$1e,$9e,$e2 ; da30
    db $3f,$0f,$9f,$c7,$fa,$f2,$f2,$e2,$f2,$f2,$e2,$fa,$87,$0a,$02,$02 ; da40
    db $e2,$f2,$bf,$1f,$0a,$12,$36,$02,$1f,$0f,$42,$e2,$f7,$e7,$02,$02 ; da50
    db $d3,$82,$02,$02,$02,$02,$02,$02,$2e,$7f,$ff,$f7,$e2,$c2,$02,$02 ; da60
    db $fe,$16,$02,$02,$02,$02,$02,$02,$03,$e2,$a2,$02,$02,$02,$02,$02 ; da70
    db $0a,$0f,$12,$02,$02,$02,$02,$02,$f7,$f2,$6e,$3e,$12,$02,$02,$02 ; da80
    db $8e,$fa,$f2,$02,$02,$02,$02,$02,$72,$02,$02,$02,$02,$02,$02,$02 ; da90
    db $02,$02,$02,$02,$23,$77,$3f,$1f,$03,$0f,$1f,$3f,$1e,$0a,$42,$e2 ; daa0
    db $bf,$9f,$0f,$1f,$33,$73,$e2,$82,$4e,$63,$f2,$e2,$ce,$8e,$1f,$7f ; dab0
    db $fa,$fe,$ff,$fb,$df,$8e,$0e,$3f,$07,$03,$22,$36,$3a,$7b,$fb,$c6 ; dac0
    db $03,$03,$07,$03,$e3,$ff,$4f,$03,$02,$06,$1a,$7e,$1e,$02,$32,$7e ; dad0
    db $83,$e7,$fb,$c2,$9f,$ff,$ff,$ff,$7e,$1a,$06,$3f,$7f,$f2,$02,$02 ; dae0
    db $3a,$7e,$c2,$e2,$f3,$ef,$9e,$fe,$c7,$83,$3f,$1f,$ff,$17,$63,$03 ; daf0
    db $3f,$6e,$fe,$1e,$0f,$ff,$fb,$73,$c2,$97,$07,$e3,$f3,$ab,$96,$9f ; db00
    db $0e,$ff,$c3,$0b,$cf,$fb,$f3,$ff,$f3,$02,$3e,$f6,$32,$86,$8e,$c2 ; db10
    db $03,$03,$03,$03,$03,$02,$02,$02,$3e,$1e,$1e,$06,$02,$02,$02,$02 ; db20
    db $ff,$f3,$e2,$fa,$fe,$13,$3f,$fe,$07,$0f,$1f,$07,$03,$ee,$c2,$03 ; db30
    db $ff,$ff,$7e,$1f,$0f,$9f,$bf,$ff,$f2,$fa,$ff,$ff,$ff,$6f,$43,$02 ; db40
    db $8f,$7f,$06,$c2,$ff,$ff,$ff,$ff,$72,$82,$fb,$ff,$ff,$ff,$ff,$3f ; db50
    db $02,$03,$1e,$0b,$07,$02,$02,$02,$02,$02,$03,$06,$02,$02,$02,$02 ; db60
    db $67,$c3,$c2,$82,$0e,$02,$02,$02,$9a,$3e,$3f,$7f,$f3,$cf,$03,$02 ; db70
    db $02,$c2,$aa,$be,$eb,$7f,$ef,$63,$02,$02,$43,$e3,$16,$8b,$52,$fe ; db80
    db $8a,$ca,$ce,$fa,$d3,$4b,$7b,$6f,$02,$07,$13,$07,$6e,$b6,$8e,$b6 ; db90
    db $0a,$0a,$ee,$42,$6b,$fb,$db,$9f,$02,$17,$13,$bf,$96,$56,$b6,$66 ; dba0
    db $02,$03,$87,$8b,$c6,$cf,$4e,$9a,$02,$02,$03,$06,$9f,$bb,$b7,$7f ; dbb0
    db $76,$1e,$5f,$f7,$f3,$6a,$26,$8e,$ab,$e3,$b7,$5f,$ee,$bf,$df,$ff ; dbc0
    db $2b,$9b,$8e,$32,$a7,$ab,$4f,$de,$fe,$ff,$fb,$cf,$7b,$df,$ff,$ff ; dbd0
    db $bf,$de,$a6,$4f,$bb,$f3,$ff,$f7,$4e,$3b,$db,$bb,$f7,$ff,$ff,$ff ; dbe0
    db $fe,$ea,$4b,$1b,$cb,$a7,$ff,$fb,$b3,$ff,$b7,$ef,$ff,$ff,$ff,$ff ; dbf0
    db $62,$4e,$d7,$de,$ff,$ef,$4b,$02,$df,$f3,$be,$7f,$e6,$3f,$be,$ff ; dc00
    db $de,$b7,$bf,$b7,$ff,$db,$6a,$02,$ab,$da,$63,$ce,$ab,$a6,$d7,$ff ; dc10
    db $9f,$b6,$bb,$9a,$df,$b7,$07,$22,$f7,$cb,$d6,$67,$72,$7a,$ff,$ff ; dc20
    db $be,$d7,$df,$6f,$fa,$7f,$82,$02,$67,$6b,$6e,$da,$2f,$9a,$ff,$ff ; dc30
    db $ff,$ff,$ff,$bf,$1f,$87,$c3,$f2,$02,$02,$de,$ff,$ff,$ff,$ff,$ff ; dc40
    db $ff,$ff,$ff,$ff,$cf,$eb,$3b,$33,$02,$02,$5b,$ff,$ff,$ff,$ff,$ff ; dc50
    db $ff,$ff,$ff,$fe,$fa,$fa,$9e,$07,$02,$82,$ef,$ff,$ff,$ff,$ff,$ff ; dc60
    db $ff,$ff,$ff,$fe,$72,$73,$e3,$e7,$02,$02,$e7,$ff,$ff,$ff,$ff,$ff ; dc70
    db $f3,$a2,$f2,$f3,$df,$8e,$ee,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dc80
    db $03,$83,$0f,$ff,$fb,$33,$1f,$df,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dc90
    db $83,$c7,$fe,$ce,$5f,$ff,$fb,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dca0
    db $33,$33,$67,$ff,$d2,$03,$f7,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dcb0
    db $1a,$df,$83,$07,$c3,$fb,$ff,$ff,$e7,$22,$7e,$fa,$7e,$4e,$cf,$ef ; dcc0
    db $0a,$f2,$ef,$83,$02,$0a,$8f,$af,$f7,$0f,$12,$7e,$ff,$ff,$ff,$ff ; dcd0
    db $e7,$e7,$cf,$df,$bf,$7f,$ff,$ff,$ff,$ff,$ff,$fb,$fb,$f7,$a6,$02 ; dce0
    db $cf,$e3,$7b,$7f,$3f,$bf,$9f,$df,$ff,$ff,$ff,$ff,$fb,$77,$e7,$62 ; dcf0
    db $c2,$f2,$f2,$fe,$ff,$fe,$ea,$cf,$ff,$ff,$ff,$ff,$ff,$ef,$b7,$b7 ; dd00
    db $f7,$f3,$37,$1e,$0e,$27,$fe,$fe,$ff,$ff,$ff,$f7,$f7,$fb,$db,$97 ; dd10
    db $c3,$c3,$e2,$72,$b2,$fb,$7f,$3f,$ff,$ff,$ff,$ff,$ff,$fe,$f6,$e2 ; dd20
    db $83,$c7,$c3,$fb,$7e,$3e,$1f,$1f,$ff,$ff,$ff,$ff,$fb,$f3,$f7,$e7 ; dd30
    db $f2,$fa,$fa,$fa,$fb,$f3,$f3,$f3,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dd40
    db $86,$83,$c3,$c3,$87,$9f,$9f,$cf,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dd50
    db $8a,$8a,$8a,$82,$82,$82,$c2,$c2,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dd60
    db $6a,$62,$62,$7e,$6e,$6f,$ef,$e7,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dd70
    db $16,$12,$02,$02,$03,$03,$83,$83,$eb,$ef,$ff,$ff,$ff,$ff,$ff,$ff ; dd80
    db $cb,$ab,$1b,$03,$1b,$9b,$9b,$8b,$37,$57,$e7,$ff,$f7,$ff,$ff,$ff ; dd90
    db $f7,$7f,$fe,$7b,$7e,$7a,$f6,$fa,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dda0
    db $3e,$5b,$db,$fa,$de,$ca,$aa,$c2,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ddb0
    db $82,$ab,$aa,$ea,$cb,$ca,$8a,$8a,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ddc0
    db $66,$66,$66,$62,$62,$6a,$6a,$6a,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ddd0
    db $ca,$63,$6a,$4a,$02,$22,$02,$02,$b7,$de,$d7,$f7,$ff,$ff,$ff,$ff ; dde0
    db $43,$57,$92,$0b,$92,$87,$a3,$53,$bf,$ab,$6f,$f7,$6f,$7b,$5f,$af ; ddf0
    db $7e,$ff,$7b,$73,$ff,$f7,$7b,$7f,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; de00
    db $aa,$32,$96,$83,$ab,$bf,$7a,$9a,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; de10
    db $ae,$8a,$9a,$92,$d2,$92,$92,$92,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; de20
    db $06,$2f,$2b,$23,$62,$6a,$63,$62,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; de30
    db $46,$23,$8b,$23,$0a,$12,$82,$82,$bb,$de,$76,$fe,$f7,$ef,$7f,$ff ; de40
    db $ab,$32,$43,$e3,$a7,$83,$b7,$62,$57,$cf,$bf,$1f,$5b,$7f,$4b,$9f ; de50
    db $fe,$f6,$7f,$ff,$ff,$ff,$fb,$77,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; de60
    db $b7,$6f,$47,$d2,$52,$7a,$f3,$62,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; de70
    db $03,$43,$62,$ea,$4a,$4a,$0e,$2a,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; de80
    db $13,$13,$1b,$57,$46,$46,$47,$86,$ff,$ff,$ff,$fb,$ff,$ff,$be,$ff ; de90
    db $86,$02,$62,$23,$07,$a6,$ea,$96,$fb,$ff,$bf,$de,$fa,$db,$97,$eb ; dea0
    db $13,$83,$13,$17,$43,$ab,$63,$2f,$ef,$7f,$ef,$eb,$bf,$57,$9f,$d3 ; deb0
    db $fa,$fe,$fa,$ff,$fe,$f7,$f7,$fa,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dec0
    db $56,$da,$7a,$d2,$e2,$96,$e6,$d6,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ded0
    db $52,$12,$b2,$6a,$aa,$a2,$a2,$63,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; dee0
    db $12,$33,$23,$2b,$a3,$06,$02,$02,$ff,$fe,$ff,$f7,$ff,$ff,$ff,$ff ; def0
    db $4b,$03,$2b,$03,$83,$82,$12,$02,$ff,$ff,$f7,$ff,$ff,$ff,$ef,$ff ; df00
    db $83,$83,$23,$83,$03,$03,$83,$23,$ff,$ff,$df,$7f,$ff,$ff,$7f,$df ; df10
    db $f7,$f7,$f7,$f7,$fb,$fb,$ff,$fa,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; df20
    db $f3,$f7,$d7,$97,$57,$b6,$66,$4e,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; df30
    db $cb,$cb,$cb,$cb,$4f,$4f,$1e,$16,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; df40
    db $ca,$ca,$8a,$8b,$1a,$2a,$2a,$2a,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; df50
    db $ef,$ee,$6a,$4e,$07,$42,$4a,$4b,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; df60
    db $2b,$2b,$2f,$ab,$0b,$03,$0b,$4b,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; df70
    db $02,$02,$02,$02,$82,$02,$82,$d2,$02,$02,$02,$02,$02,$e2,$72,$2a ; df80
    db $1a,$df,$83,$07,$83,$bb,$ff,$ff,$e7,$22,$7e,$fa,$7e,$c6,$c7,$d7 ; df90
    db $0a,$72,$ef,$83,$42,$62,$e2,$f3,$f7,$0f,$12,$7e,$ff,$ff,$ff,$ff ; dfa0
    db $1a,$df,$83,$07,$83,$bb,$ff,$ff,$e7,$22,$7e,$fa,$fe,$c6,$c3,$cb ; dfb0
    db $e2,$e2,$e2,$e2,$e2,$e2,$e2,$e2,$df,$df,$df,$df,$df,$df,$df,$df ; dfc0
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$2f,$2f,$2f,$2f,$2f,$2f,$2f,$2f ; dfd0
    db $e2,$22,$02,$e2,$02,$e2,$e2,$e2,$5f,$df,$ff,$1f,$ff,$1f,$df,$df ; dfe0
    db $ff,$fe,$fa,$ff,$fa,$ff,$ff,$ff,$2e,$2f,$2f,$2a,$2f,$2a,$2f,$2f ; dff0
    db $06,$03,$7f,$ff,$8f,$7f,$7f,$7f,$06,$0f,$7f,$bf,$ff,$0b,$0b,$0f ; e000
    db $03,$07,$07,$73,$33,$03,$03,$07,$02,$0e,$1e,$0e,$0f,$1f,$07,$07 ; e010
    db $c2,$c2,$82,$82,$82,$02,$02,$e2,$fe,$fe,$fe,$fe,$fe,$fa,$f2,$e2 ; e020
    db $02,$02,$02,$06,$0e,$0e,$1e,$1e,$07,$0f,$0f,$0b,$03,$02,$02,$02 ; e030
    db $02,$02,$02,$32,$72,$7a,$7a,$3a,$e2,$f2,$f2,$ca,$8a,$02,$02,$02 ; e040
    db $3e,$1e,$1e,$0e,$0e,$07,$0f,$1e,$02,$1e,$02,$0e,$02,$07,$07,$0a ; e050
    db $3a,$1a,$1e,$0e,$0e,$0e,$1e,$3e,$02,$1a,$02,$0e,$02,$0e,$0a,$16 ; e060
    db $03,$03,$0e,$3a,$62,$02,$02,$02,$02,$03,$0e,$3a,$62,$02,$02,$02 ; e070
    db $7f,$be,$be,$3e,$1e,$0a,$06,$0f,$0f,$67,$67,$e7,$77,$3f,$0f,$0f ; e080
    db $02,$02,$02,$02,$02,$02,$02,$c2,$02,$82,$82,$82,$82,$82,$c2,$c2 ; e090
    db $02,$02,$72,$fa,$f2,$72,$3a,$3e,$0f,$3f,$0f,$07,$03,$72,$02,$3e ; e0a0
    db $02,$02,$02,$02,$22,$e2,$e2,$e2,$c2,$e2,$e2,$e2,$c2,$02,$02,$02 ; e0b0
    db $1e,$0e,$06,$0e,$1e,$02,$02,$02,$02,$0e,$02,$06,$0a,$02,$02,$02 ; e0c0
    db $e2,$f2,$f2,$72,$3a,$1a,$3a,$7a,$02,$f2,$02,$72,$02,$1a,$2a,$32 ; e0d0
    db $03,$03,$03,$03,$06,$0e,$1a,$12,$02,$02,$03,$03,$06,$0e,$1a,$12 ; e0e0
    db $02,$02,$72,$fe,$7e,$7e,$7f,$3f,$0f,$3f,$0f,$03,$07,$0a,$12,$16 ; e0f0
    db $02,$02,$02,$02,$02,$02,$02,$82,$c2,$e2,$e2,$c2,$82,$02,$02,$82 ; e100
    db $0f,$03,$03,$03,$03,$02,$02,$02,$07,$03,$02,$03,$03,$02,$02,$02 ; e110
    db $e2,$f2,$e2,$c2,$02,$02,$02,$02,$a2,$72,$22,$42,$02,$02,$02,$02 ; e120
    db $1e,$0e,$7f,$ff,$87,$7f,$7f,$7f,$1e,$3e,$7f,$cf,$ff,$07,$07,$07 ; e130
    db $07,$07,$17,$3f,$3f,$06,$06,$0f,$3e,$7e,$ee,$c7,$47,$7f,$0f,$0f ; e140
    db $82,$82,$82,$82,$02,$02,$02,$c2,$fa,$fe,$fe,$fe,$fe,$f2,$e2,$c2 ; e150
    db $03,$03,$1f,$3f,$7f,$3f,$02,$03,$06,$0f,$02,$07,$02,$02,$02,$03 ; e160
    db $c2,$e2,$f2,$fa,$f2,$e2,$e2,$e2,$32,$da,$2a,$e2,$02,$e2,$e2,$62 ; e170
    db $02,$02,$02,$02,$02,$0e,$0e,$0e,$1f,$1f,$3f,$3f,$1e,$02,$02,$02 ; e180
    db $42,$e2,$e2,$e2,$e2,$e2,$f2,$7a,$82,$e2,$02,$e2,$02,$e2,$e2,$6a ; e190
    db $0e,$0e,$0e,$0e,$0e,$0e,$1e,$3e,$02,$0e,$02,$0e,$02,$0e,$0e,$16 ; e1a0
    db $02,$02,$42,$6e,$7e,$7e,$7e,$7e,$7e,$7f,$3f,$13,$03,$02,$02,$06 ; e1b0
    db $3f,$3b,$32,$72,$72,$e2,$c2,$02,$3f,$03,$32,$02,$72,$22,$c2,$02 ; e1c0
    db $02,$02,$02,$02,$02,$e2,$e2,$e2,$e2,$f2,$f2,$f2,$f2,$02,$02,$02 ; e1d0
    db $e2,$e2,$e2,$e2,$e2,$e2,$f2,$fa,$02,$e2,$02,$e2,$02,$e2,$a2,$f2 ; e1e0
    db $07,$07,$0f,$7f,$ff,$07,$03,$0f,$0e,$3e,$32,$02,$02,$1a,$1e,$0f ; e1f0
    db $92,$82,$86,$8e,$0e,$fe,$fa,$e2,$f2,$fa,$fa,$f2,$f2,$02,$02,$e2 ; e200
    db $03,$03,$07,$07,$07,$07,$07,$03,$03,$03,$07,$07,$07,$07,$3f,$3f ; e210
    db $82,$c2,$e2,$e2,$e2,$e2,$e2,$c2,$82,$c2,$e2,$e2,$e2,$e2,$e2,$e2 ; e220
    db $03,$03,$03,$02,$02,$02,$06,$03,$3f,$1f,$1f,$0f,$07,$07,$07,$0f ; e230
    db $c2,$c2,$82,$02,$02,$02,$02,$c2,$f2,$fa,$fa,$f2,$e2,$e2,$e2,$c2 ; e240
    db $12,$1a,$3e,$7e,$f2,$e2,$f2,$72,$0f,$07,$03,$03,$02,$e2,$22,$52 ; e250
    db $3a,$3a,$1e,$3a,$72,$02,$02,$02,$22,$1a,$0e,$1a,$32,$02,$02,$02 ; e260
    db $02,$02,$02,$02,$02,$02,$02,$02,$07,$0f,$0f,$07,$07,$07,$03,$03 ; e270
    db $72,$32,$32,$02,$02,$02,$32,$c2,$fa,$fa,$f2,$f2,$f2,$f2,$f2,$fa ; e280
    db $02,$02,$02,$06,$0e,$0f,$0e,$0e,$03,$03,$07,$03,$03,$02,$02,$02 ; e290
    db $02,$06,$06,$0e,$1a,$3a,$3a,$3e,$fa,$fa,$fe,$f2,$fa,$22,$32,$3e ; e2a0
    db $0e,$0e,$0e,$0e,$0e,$1e,$3e,$02,$0e,$02,$0e,$02,$0e,$0e,$16,$02 ; e2b0
    db $07,$03,$03,$03,$33,$7b,$73,$63,$06,$02,$1e,$3e,$0e,$06,$06,$07 ; e2c0
    db $fa,$fa,$fa,$fa,$c2,$c6,$ce,$fe,$3a,$2a,$2a,$3a,$7e,$7a,$72,$02 ; e2d0
    db $63,$e2,$e2,$1e,$3f,$3f,$1e,$02,$03,$07,$0f,$03,$02,$02,$02,$02 ; e2e0
    db $fe,$9e,$1e,$3e,$3e,$72,$7a,$02,$02,$62,$fe,$c2,$3a,$62,$72,$02 ; e2f0
    db $1e,$26,$63,$63,$63,$32,$1e,$02,$1e,$26,$63,$63,$63,$32,$1e,$02 ; e300
    db $0e,$1e,$0e,$0e,$0e,$0e,$3f,$02,$0e,$1e,$0e,$0e,$0e,$0e,$3f,$02 ; e310
    db $3e,$63,$07,$1e,$3e,$72,$7f,$02,$3e,$63,$07,$1e,$3e,$72,$7f,$02 ; e320
    db $3f,$06,$0e,$1e,$03,$63,$3e,$02,$3f,$06,$0e,$1e,$03,$63,$3e,$02 ; e330
    db $0e,$1e,$36,$66,$7f,$06,$06,$02,$0e,$1e,$36,$66,$7f,$06,$06,$02 ; e340
    db $7e,$62,$7e,$03,$03,$63,$3e,$02,$7e,$62,$7e,$03,$03,$63,$3e,$02 ; e350
    db $1e,$32,$62,$7e,$63,$63,$3e,$02,$1e,$32,$62,$7e,$63,$63,$3e,$02 ; e360
    db $7f,$63,$06,$0e,$1a,$1a,$1a,$02,$7f,$63,$06,$0e,$1a,$1a,$1a,$02 ; e370
    db $3e,$62,$72,$3e,$4f,$43,$3e,$02,$3e,$62,$72,$3e,$4f,$43,$3e,$02 ; e380
    db $3e,$63,$63,$3f,$03,$06,$3e,$02,$3e,$63,$63,$3f,$03,$06,$3e,$02 ; e390
    db $7e,$63,$63,$63,$7e,$62,$62,$02,$7e,$63,$63,$63,$7e,$62,$62,$02 ; e3a0
    db $1e,$36,$63,$63,$7f,$63,$63,$02,$1e,$36,$63,$63,$7f,$63,$63,$02 ; e3b0
    db $63,$63,$63,$63,$63,$63,$3e,$02,$63,$63,$63,$63,$63,$63,$3e,$02 ; e3c0
    db $3e,$66,$62,$3e,$03,$63,$3e,$02,$3e,$66,$62,$3e,$03,$63,$3e,$02 ; e3d0
    db $3f,$32,$32,$3e,$32,$32,$3f,$02,$3f,$32,$32,$3e,$32,$32,$3f,$02 ; e3e0
    db $02,$46,$2a,$12,$2a,$46,$02,$02,$02,$46,$2a,$12,$2a,$46,$02,$02 ; e3f0
    db $02,$0e,$3f,$7f,$7f,$7f,$bf,$be,$02,$0e,$3e,$7e,$7f,$7f,$ff,$ff ; e400
    db $03,$03,$ea,$fe,$e2,$be,$7f,$7f,$02,$1e,$ff,$3f,$7f,$c3,$82,$82 ; e410
    db $e2,$f2,$3a,$1e,$3f,$3f,$ff,$ff,$02,$72,$82,$de,$c2,$c2,$02,$02 ; e420
    db $02,$02,$02,$02,$03,$c3,$ff,$ff,$02,$02,$02,$02,$03,$03,$2b,$2f ; e430
    db $62,$e2,$f2,$1a,$0e,$06,$03,$03,$02,$02,$12,$1a,$0e,$06,$03,$03 ; e440
    db $83,$c3,$e3,$e2,$76,$36,$1e,$1a,$03,$03,$03,$02,$06,$06,$06,$02 ; e450
    db $02,$32,$3a,$3a,$3a,$3a,$32,$72,$02,$02,$02,$02,$02,$02,$02,$02 ; e460
    db $e2,$e2,$32,$1a,$0e,$06,$03,$03,$02,$02,$32,$1a,$0e,$06,$03,$03 ; e470
    db $03,$07,$07,$0e,$1e,$3a,$e2,$c2,$02,$02,$02,$02,$02,$02,$02,$02 ; e480
    db $c2,$62,$32,$1a,$0e,$06,$02,$02,$c0,$60,$30,$18,$0c,$04,$00,$00 ; e490
    db $80,$e0,$38,$0e,$03,$07,$07,$03,$80,$e0,$38,$0e,$03,$00,$00,$00 ; e4a0
    db $03,$03,$03,$03,$03,$07,$07,$03,$00,$00,$00,$00,$00,$00,$00,$00 ; e4b0
    db $70,$fc,$7c,$1c,$78,$e0,$ff,$00,$00,$00,$00,$00,$00,$00,$3f,$00 ; e4c0
    db $00,$00,$00,$00,$00,$7f,$ff,$f0,$00,$00,$00,$00,$00,$00,$00,$00 ; e4d0
    db $00,$00,$00,$00,$00,$f0,$00,$00,$00,$00,$00,$00,$00,$70,$00,$00 ; e4e0
    db $00,$00,$00,$03,$03,$03,$7f,$3e,$00,$00,$00,$00,$00,$00,$00,$00 ; e4f0
    db $00,$00,$02,$02,$02,$02,$03,$03,$00,$00,$02,$02,$02,$00,$00,$00 ; e500
    db $07,$ff,$06,$06,$06,$06,$07,$07,$00,$f8,$00,$00,$00,$00,$00,$00 ; e510
    db $30,$70,$78,$2c,$26,$63,$e1,$c0,$00,$00,$18,$0c,$06,$03,$01,$00 ; e520
    db $07,$ff,$0e,$0c,$1c,$1c,$1c,$00,$00,$f0,$00,$00,$00,$00,$00,$00 ; e530
    db $30,$3c,$2e,$27,$63,$40,$c0,$80,$00,$00,$20,$20,$60,$40,$c0,$80 ; e540
    db $00,$06,$03,$7f,$ff,$8f,$7f,$7f,$00,$06,$0f,$7f,$bf,$ff,$0b,$0b ; e550
    db $18,$1c,$1e,$0e,$1e,$fc,$e0,$30,$00,$00,$00,$00,$00,$00,$00,$30 ; e560
    db $18,$0c,$06,$03,$01,$00,$00,$00,$18,$0c,$06,$03,$01,$00,$00,$00 ; e570
    db $ff,$00,$00,$00,$00,$00,$00,$00,$fc,$00,$00,$00,$00,$00,$00,$00 ; e580
    db $60,$70,$78,$78,$f8,$f8,$f8,$f8,$e0,$f0,$f8,$f8,$f8,$f8,$f8,$f8 ; e590
    db $01,$02,$04,$08,$10,$20,$40,$f8,$00,$01,$03,$07,$0f,$1f,$3f,$07 ; e5a0
    db $81,$81,$81,$81,$81,$81,$81,$ff,$7e,$7e,$7e,$7e,$7e,$7e,$7e,$00 ; e5b0
    db $10,$80,$00,$44,$20,$21,$70,$fa,$10,$00,$00,$44,$00,$00,$40,$f2 ; e5c0
    db $01,$40,$00,$27,$4e,$5c,$fc,$fe,$01,$00,$00,$20,$02,$04,$4c,$fe ; e5d0
    db $00,$10,$00,$00,$00,$00,$3c,$7e,$10,$10,$10,$10,$10,$10,$3c,$7e ; e5e0
    db $00,$00,$00,$00,$10,$00,$00,$00,$00,$00,$00,$00,$10,$10,$10,$10 ; e5f0
    db $3c,$3c,$3c,$3c,$3c,$3c,$20,$a0,$ff,$ff,$ff,$ff,$ff,$7d,$18,$50 ; e600
    db $fc,$fc,$7e,$3e,$1e,$02,$06,$0c,$fc,$fc,$fe,$fe,$fe,$ff,$79,$02 ; e610
    db $0f,$0e,$1e,$3c,$3d,$7d,$3d,$3c,$1f,$3f,$7f,$ff,$ff,$ff,$ff,$7f ; e620
    db $e0,$f0,$f0,$f8,$f8,$fc,$fe,$fe,$e0,$f0,$f0,$f8,$f8,$fc,$fe,$fe ; e630
    db $0e,$04,$08,$00,$00,$00,$00,$00,$0f,$03,$07,$00,$00,$00,$00,$00 ; e640
    db $ff,$ff,$7f,$3f,$3e,$1c,$28,$70,$ff,$ff,$ff,$ff,$3e,$1c,$14,$08 ; e650
    db $03,$06,$1c,$19,$13,$07,$0f,$1f,$0f,$1f,$3f,$3f,$3f,$1f,$3f,$7f ; e660
    db $e0,$f0,$f0,$f0,$f0,$e0,$c0,$80,$e0,$f0,$f0,$f0,$f0,$e0,$c0,$80 ; e670
    db $1f,$3f,$3e,$1e,$0e,$0c,$38,$a0,$7f,$ff,$fe,$fe,$7e,$3c,$00,$58 ; e680
    db $06,$0c,$3c,$39,$31,$13,$01,$00,$1f,$7f,$7f,$7f,$3f,$1f,$0f,$0f ; e690
    db $30,$f8,$fc,$fc,$fe,$ff,$fe,$fc,$f0,$f8,$fc,$fc,$ff,$fe,$fd,$fa ; e6a0
    db $00,$00,$00,$f9,$f1,$ff,$7f,$7f,$00,$00,$00,$7f,$1f,$61,$80,$80 ; e6b0
    db $00,$20,$78,$fe,$00,$ff,$ff,$ff,$30,$7c,$fe,$ff,$ff,$ff,$1f,$07 ; e6c0
    db $00,$00,$00,$00,$01,$82,$fd,$fc,$00,$00,$00,$80,$c0,$f9,$fe,$ff ; e6d0
    db $04,$0c,$18,$30,$60,$00,$00,$00,$04,$0c,$18,$30,$60,$00,$00,$00 ; e6e0
    db $07,$07,$0e,$0e,$1c,$1c,$1c,$3c,$0f,$1f,$1f,$3f,$3f,$7f,$7f,$ff ; e6f0
    db $20,$20,$20,$2c,$0c,$18,$38,$20,$04,$04,$0c,$10,$34,$20,$18,$00 ; e700
    db $0f,$0d,$0d,$0d,$0d,$0d,$0d,$0d,$07,$03,$03,$43,$43,$43,$c3,$c3 ; e710
    db $46,$46,$46,$46,$46,$46,$46,$46,$3c,$3c,$3c,$3c,$3c,$3c,$3c,$3c ; e720
    db $00,$00,$00,$00,$3f,$00,$1f,$00,$00,$00,$00,$00,$3f,$00,$1f,$00 ; e730
    db $00,$00,$00,$00,$fc,$00,$fe,$00,$00,$00,$00,$00,$ff,$03,$ff,$01 ; e740
    db $00,$00,$00,$08,$08,$0c,$06,$03,$00,$00,$00,$08,$08,$0c,$06,$03 ; e750
    db $f8,$f0,$f0,$f0,$f4,$f0,$fa,$f8,$f8,$f0,$00,$40,$74,$10,$02,$00 ; e760
    db $a0,$a2,$67,$47,$4f,$4e,$1e,$ec,$7f,$7e,$ff,$ff,$ff,$f2,$f2,$ec ; e770
    db $0c,$1e,$1e,$0c,$00,$00,$00,$00,$08,$0e,$1c,$04,$00,$00,$00,$00 ; e780
    db $00,$00,$00,$0e,$18,$1c,$1c,$0e,$00,$00,$00,$0a,$17,$0b,$17,$0b ; e790
    db $00,$00,$00,$00,$00,$00,$f0,$f8,$00,$00,$00,$00,$00,$00,$00,$00 ; e7a0
    db $f0,$f8,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; e7b0
    db $00,$00,$00,$20,$30,$10,$98,$c8,$00,$00,$00,$20,$30,$10,$98,$c8 ; e7c0
    db $4c,$64,$26,$32,$12,$18,$08,$08,$4c,$64,$26,$33,$13,$18,$0f,$0f ; e7d0
    db $00,$00,$00,$00,$00,$00,$10,$18,$00,$00,$00,$00,$00,$00,$10,$18 ; e7e0
    db $08,$0c,$04,$06,$02,$03,$01,$01,$08,$0c,$04,$06,$02,$03,$01,$01 ; e7f0
    db $ff,$ff,$ff,$ff,$ff,$ff,$7f,$1f,$f8,$f0,$08,$18,$08,$8c,$46,$02 ; e800
    db $00,$03,$07,$07,$03,$03,$03,$01,$00,$03,$07,$05,$01,$00,$00,$00 ; e810
    db $00,$1f,$ff,$ff,$ff,$ff,$3f,$00,$00,$1f,$ff,$ff,$7f,$7f,$3f,$00 ; e820
    db $18,$18,$98,$d8,$98,$98,$30,$30,$00,$20,$b8,$f8,$f8,$f8,$f0,$f0 ; e830
    db $18,$1f,$0f,$0f,$07,$03,$03,$0f,$0f,$3f,$3f,$3f,$1f,$1f,$0f,$0f ; e840
    db $60,$40,$c0,$e0,$f0,$f0,$fe,$ff,$e0,$c0,$c0,$e0,$f0,$f0,$f0,$f8 ; e850
    db $01,$03,$07,$07,$0f,$1f,$1f,$1f,$00,$00,$00,$00,$00,$01,$01,$01 ; e860
    db $f8,$fc,$fe,$fe,$fe,$fe,$fe,$fe,$00,$00,$00,$00,$00,$00,$00,$00 ; e870
    db $3f,$3f,$3f,$3f,$3f,$3f,$12,$14,$01,$01,$03,$03,$03,$07,$0e,$28 ; e880
    db $fe,$ff,$ff,$ff,$ff,$7f,$3e,$01,$00,$00,$00,$00,$80,$40,$21,$06 ; e890
    db $7f,$7f,$7f,$ff,$ff,$ff,$7f,$1f,$1f,$0f,$40,$80,$00,$00,$30,$1f ; e8a0
    db $f8,$f8,$f8,$fc,$fe,$fe,$fc,$f5,$80,$08,$38,$c0,$00,$01,$03,$0a ; e8b0
    db $00,$0c,$3f,$7f,$7f,$7f,$bf,$a0,$00,$0c,$3e,$7e,$7f,$7f,$ff,$ff ; e8c0
    db $00,$00,$00,$c1,$81,$3f,$7f,$7f,$00,$00,$00,$3f,$7f,$ff,$ff,$ff ; e8d0
    db $30,$7c,$fe,$ff,$ff,$ff,$ff,$ff,$00,$00,$18,$64,$00,$1c,$e7,$e7 ; e8e0
    db $00,$00,$00,$80,$c1,$fa,$fd,$fc,$00,$00,$00,$00,$00,$01,$02,$83 ; e8f0
    db $00,$00,$00,$07,$07,$00,$00,$00,$03,$07,$07,$00,$00,$07,$07,$03 ; e900
    db $06,$07,$03,$83,$03,$03,$07,$23,$c0,$e0,$f3,$73,$f3,$f3,$ef,$ff ; e910
    db $00,$00,$00,$01,$01,$02,$14,$1f,$0f,$1f,$3f,$3f,$3f,$1f,$0f,$07 ; e920
    db $41,$40,$80,$00,$00,$00,$00,$e0,$ff,$fe,$fc,$f8,$f8,$f0,$e0,$e0 ; e930
    db $00,$00,$00,$00,$00,$00,$00,$00,$0f,$0f,$1f,$1f,$1f,$1e,$3e,$3c ; e940
    db $00,$00,$00,$00,$00,$00,$00,$00,$e0,$f0,$f0,$f8,$f8,$7c,$3c,$3c ; e950
    db $1c,$1e,$0e,$0e,$06,$03,$07,$1f,$1c,$1e,$0e,$0e,$06,$03,$05,$0b ; e960
    db $1c,$1c,$1c,$0c,$0c,$0c,$0e,$1f,$1c,$1c,$1c,$0c,$0c,$0c,$0c,$1a ; e970
    db $00,$00,$00,$80,$00,$00,$08,$18,$c0,$e0,$f0,$70,$f0,$f0,$e0,$e0 ; e980
    db $00,$00,$00,$31,$31,$12,$04,$07,$07,$0f,$1f,$0f,$0f,$0f,$0f,$07 ; e990
    db $3c,$4c,$8c,$0e,$06,$00,$00,$e0,$e4,$fc,$fe,$fe,$fe,$fe,$f0,$e0 ; e9a0
    db $00,$00,$00,$80,$00,$00,$00,$00,$c0,$e0,$f0,$70,$f0,$f0,$e0,$e0 ; e9b0
    db $00,$00,$00,$01,$61,$62,$3f,$3f,$07,$0f,$0f,$1f,$1f,$1f,$07,$0f ; e9c0
    db $20,$40,$80,$00,$00,$00,$e0,$e0,$f0,$f8,$fc,$fc,$fc,$fc,$f8,$f0 ; e9d0
    db $00,$00,$00,$01,$07,$1f,$fc,$7f,$03,$07,$07,$07,$07,$1f,$3f,$1f ; e9e0
    db $00,$00,$00,$00,$00,$00,$00,$e0,$f0,$f8,$f8,$f8,$f0,$f0,$e0,$e0 ; e9f0
    db $0f,$13,$27,$27,$47,$47,$42,$7e,$7c,$ff,$ff,$ff,$ff,$ff,$7e,$7e ; ea00
    db $00,$00,$60,$70,$38,$3c,$1c,$0e,$3f,$7f,$7f,$7f,$3f,$3c,$1c,$0e ; ea10
    db $00,$00,$00,$00,$00,$00,$00,$04,$e0,$f0,$f0,$f0,$f0,$f8,$78,$3c ; ea20
    db $06,$0e,$3e,$00,$00,$00,$00,$00,$06,$0e,$3e,$00,$00,$00,$00,$00 ; ea30
    db $1c,$1c,$0e,$0e,$06,$07,$0e,$18,$1c,$1c,$0e,$0e,$06,$03,$06,$08 ; ea40
    db $00,$00,$00,$00,$00,$00,$08,$3c,$3f,$3f,$7f,$7e,$fc,$f8,$f8,$fc ; ea50
    db $3e,$0f,$07,$03,$07,$0e,$00,$00,$3e,$0f,$07,$03,$03,$04,$00,$00 ; ea60
    db $00,$00,$00,$04,$07,$03,$00,$00,$03,$07,$0f,$0b,$08,$0c,$07,$03 ; ea70
    db $00,$00,$00,$20,$e8,$cc,$0c,$0c,$c0,$e0,$f0,$d0,$10,$30,$e0,$cc ; ea80
    db $00,$00,$00,$01,$12,$0a,$0c,$0f,$0f,$1f,$1f,$1f,$1f,$0f,$0f,$0f ; ea90
    db $2e,$4e,$8e,$06,$00,$00,$00,$e0,$fe,$fe,$fe,$fe,$fc,$f0,$e0,$e0 ; eaa0
    db $00,$00,$00,$00,$00,$00,$04,$1c,$0f,$1f,$1f,$3f,$3e,$3c,$3c,$1c ; eab0
    db $1c,$0e,$0e,$06,$0e,$1e,$00,$00,$1c,$0e,$0e,$06,$06,$1a,$00,$00 ; eac0
    db $0f,$1f,$1d,$38,$30,$70,$f0,$00,$0f,$1f,$1d,$38,$30,$30,$50,$00 ; ead0
    db $c0,$e0,$e0,$78,$18,$38,$70,$00,$c0,$e0,$e0,$78,$18,$18,$30,$00 ; eae0
    db $08,$08,$24,$c0,$03,$24,$10,$10,$18,$18,$3c,$ff,$ff,$3c,$18,$18 ; eaf0
    db $20,$40,$80,$00,$00,$00,$00,$e0,$ff,$ff,$ff,$ff,$fc,$f8,$f0,$e0 ; eb00
    db $3f,$3e,$60,$00,$00,$00,$00,$00,$fc,$f8,$e0,$00,$00,$00,$00,$00 ; eb10
    db $3f,$1f,$00,$00,$00,$00,$00,$00,$0f,$07,$00,$00,$00,$00,$00,$00 ; eb20
    db $c0,$c0,$c0,$00,$02,$04,$04,$07,$ff,$ff,$ff,$0f,$07,$07,$07,$07 ; eb30
    db $00,$00,$00,$00,$00,$00,$00,$e0,$f0,$f8,$f8,$f8,$f0,$f0,$e0,$e0 ; eb40
    db $03,$06,$0c,$00,$00,$00,$00,$00,$03,$06,$0c,$00,$20,$60,$40,$00 ; eb50
    db $08,$18,$10,$30,$20,$60,$40,$c0,$08,$18,$10,$30,$20,$60,$40,$c0 ; eb60
    db $00,$00,$00,$00,$20,$60,$40,$c0,$00,$00,$00,$00,$20,$60,$40,$c0 ; eb70
    db $00,$00,$00,$00,$00,$00,$00,$ff,$00,$00,$00,$00,$00,$00,$00,$ff ; eb80
    db $00,$18,$0c,$0c,$06,$04,$00,$00,$00,$26,$73,$f3,$f9,$fb,$7f,$3e ; eb90
    db $00,$00,$f0,$0c,$02,$00,$01,$01,$00,$01,$ff,$ff,$ff,$ff,$ff,$ff ; eba0
    db $00,$0c,$1e,$0f,$00,$00,$f8,$fc,$f0,$fc,$fe,$ff,$ff,$ff,$e7,$fb ; ebb0
    db $00,$00,$00,$00,$01,$63,$7f,$7f,$00,$00,$00,$00,$00,$e1,$fe,$ff ; ebc0
    db $3f,$0c,$0c,$0c,$0c,$0c,$0c,$00,$3f,$0c,$0c,$0c,$0c,$0c,$0c,$00 ; ebd0
    db $63,$63,$63,$7f,$63,$63,$63,$00,$63,$63,$63,$7f,$63,$63,$63,$00 ; ebe0
    db $3e,$63,$63,$63,$63,$63,$3e,$00,$3e,$63,$63,$63,$63,$63,$3e,$00 ; ebf0
    db $00,$00,$08,$38,$1c,$10,$00,$00,$00,$00,$08,$38,$1c,$10,$00,$00 ; ec00
    db $00,$00,$24,$18,$18,$24,$00,$00,$00,$00,$24,$18,$18,$24,$00,$00 ; ec10
    db $00,$00,$00,$08,$04,$02,$01,$1f,$00,$00,$00,$08,$04,$02,$01,$1f ; ec20
    db $00,$00,$80,$80,$88,$90,$a0,$c0,$00,$00,$80,$80,$88,$90,$a0,$c0 ; ec30
    db $00,$00,$00,$09,$07,$03,$00,$00,$00,$00,$00,$09,$07,$03,$00,$00 ; ec40
    db $38,$38,$78,$f0,$e0,$c0,$00,$00,$38,$38,$78,$f0,$e0,$c0,$00,$00 ; ec50
    db $00,$00,$00,$20,$10,$18,$18,$18,$00,$00,$00,$20,$10,$18,$18,$18 ; ec60
    db $00,$00,$38,$7c,$7c,$7c,$7c,$38,$00,$00,$08,$04,$04,$04,$4c,$38 ; ec70
    db $07,$0f,$0f,$07,$00,$00,$00,$00,$07,$0f,$1f,$0f,$06,$00,$00,$00 ; ec80
    db $e0,$f8,$78,$38,$10,$00,$00,$00,$f0,$f8,$f8,$78,$30,$00,$00,$00 ; ec90
    db $07,$0e,$1f,$3e,$3f,$1f,$0f,$77,$07,$0e,$3f,$7f,$7f,$7f,$3f,$7f ; eca0
    db $78,$fc,$fe,$7c,$b8,$de,$df,$fe,$78,$fc,$fe,$fe,$fc,$fe,$ff,$ff ; ecb0
    db $7f,$7b,$77,$37,$1b,$0f,$06,$00,$ff,$ff,$ff,$ff,$7f,$3f,$1e,$0c ; ecc0
    db $fc,$d8,$bc,$fe,$fe,$7c,$38,$00,$ff,$fe,$fc,$fe,$fe,$fe,$fc,$38 ; ecd0
    db $00,$00,$03,$07,$0f,$1f,$1f,$1f,$00,$00,$03,$07,$0f,$1f,$1f,$1f ; ece0
    db $00,$00,$00,$18,$99,$18,$00,$00,$00,$00,$00,$66,$e7,$66,$00,$00 ; ecf0
    db $00,$00,$30,$30,$00,$00,$00,$01,$00,$3c,$0c,$0c,$3c,$18,$3e,$7e ; ed00
    db $7f,$60,$60,$7e,$60,$60,$60,$00,$7f,$60,$60,$7e,$60,$60,$60,$00 ; ed10
    db $18,$08,$3c,$3c,$7c,$38,$10,$82,$18,$18,$3c,$34,$64,$00,$6c,$7c ; ed20
    db $00,$00,$03,$03,$81,$61,$18,$06,$03,$07,$04,$04,$86,$62,$1b,$07 ; ed30
    db $00,$00,$00,$60,$40,$10,$30,$00,$00,$80,$e0,$90,$b8,$e8,$c8,$c0 ; ed40
    db $80,$30,$18,$00,$00,$00,$00,$00,$f8,$4c,$64,$3a,$01,$00,$00,$00 ; ed50
    db $00,$00,$80,$60,$18,$04,$02,$39,$00,$00,$80,$60,$18,$04,$7a,$c7 ; ed60
    db $60,$08,$12,$06,$00,$00,$00,$00,$9f,$f7,$ec,$78,$38,$00,$00,$00 ; ed70
    db $00,$00,$40,$60,$20,$00,$00,$00,$c0,$f0,$bc,$9a,$d1,$60,$00,$00 ; ed80
    db $00,$20,$12,$04,$20,$48,$04,$00,$00,$62,$36,$1c,$38,$6c,$46,$00 ; ed90
    db $0f,$07,$00,$00,$00,$0c,$1f,$3f,$09,$0f,$0f,$07,$07,$0f,$1f,$3f ; eda0
    db $f8,$f0,$30,$78,$7c,$7e,$3e,$9c,$9c,$fc,$fc,$fc,$fc,$fe,$3e,$9c ; edb0
    db $00,$00,$00,$00,$00,$00,$0f,$0b,$00,$00,$00,$07,$0f,$0f,$09,$0d ; edc0
    db $00,$00,$00,$00,$00,$00,$f0,$b8,$00,$00,$00,$f0,$f8,$fc,$9c,$dc ; edd0
    db $0f,$27,$30,$38,$38,$3c,$1e,$00,$09,$2f,$3f,$3f,$3f,$3f,$1e,$00 ; ede0
    db $f8,$f0,$00,$00,$00,$1c,$3e,$3f,$9c,$fc,$fc,$fc,$fc,$fc,$3e,$3f ; edf0
    db $00,$01,$03,$07,$07,$07,$07,$03,$07,$0f,$1f,$3e,$3c,$1c,$0c,$00 ; ee00
    db $60,$30,$f8,$f8,$f8,$f8,$f8,$f8,$f8,$fc,$ff,$3f,$3f,$3e,$3e,$3c ; ee10
    db $03,$63,$f3,$f2,$72,$3a,$18,$07,$3e,$7e,$3e,$3f,$7f,$3f,$1f,$07 ; ee20
    db $a0,$a2,$67,$47,$4f,$4e,$1c,$e0,$7f,$7e,$fc,$fc,$ff,$fe,$fc,$e0 ; ee30
    db $0f,$1f,$1f,$3f,$3f,$3f,$3f,$3f,$00,$10,$12,$32,$22,$22,$02,$02 ; ee40
    db $f0,$f8,$fc,$fe,$fe,$fe,$fe,$fe,$10,$18,$04,$02,$02,$00,$00,$00 ; ee50
    db $3f,$3f,$3f,$3f,$3f,$3f,$13,$28,$02,$02,$02,$02,$03,$01,$0d,$14 ; ee60
    db $fe,$fe,$fe,$fe,$fe,$fe,$f0,$01,$00,$00,$00,$00,$00,$00,$8c,$0e ; ee70
    db $06,$77,$fb,$ff,$7f,$7e,$7c,$39,$06,$7f,$ff,$bf,$3f,$1b,$1b,$0f ; ee80
    db $00,$06,$8e,$9c,$3c,$7c,$fc,$f8,$00,$20,$e0,$d8,$fc,$fc,$fc,$f8 ; ee90
    db $1b,$1b,$0b,$09,$04,$02,$01,$0f,$0f,$2f,$3f,$3f,$1f,$1f,$0e,$0e ; eea0
    db $f0,$e0,$c0,$80,$00,$00,$fe,$ff,$f0,$e0,$c0,$c0,$c0,$c0,$00,$00 ; eeb0
    db $3f,$7f,$ff,$ff,$ff,$ff,$7f,$1f,$06,$0c,$08,$18,$88,$8c,$46,$01 ; eec0
    db $c0,$e0,$f0,$f8,$fc,$fc,$fe,$fe,$40,$60,$10,$08,$04,$04,$02,$02 ; eed0
    db $ff,$ff,$7f,$7f,$3e,$3e,$08,$50,$01,$00,$00,$00,$00,$00,$14,$2c ; eee0
    db $00,$03,$07,$07,$c3,$e3,$fb,$fd,$00,$03,$07,$05,$01,$60,$f8,$fc ; eef0
    db $30,$b8,$dc,$fc,$fc,$fc,$f8,$e0,$30,$f9,$fd,$fd,$ff,$df,$de,$7e ; ef00
    db $ff,$7f,$3f,$0f,$03,$02,$07,$0f,$ff,$7f,$3f,$0f,$03,$03,$07,$03 ; ef10
    db $00,$80,$c0,$c0,$c0,$80,$0f,$ff,$fc,$fc,$fc,$fc,$fc,$fc,$f0,$f0 ; ef20
    db $00,$00,$80,$80,$80,$80,$00,$00,$00,$20,$a0,$a0,$e0,$c0,$c0,$80 ; ef30
    db $20,$2c,$1e,$1e,$3e,$7e,$ff,$ff,$1f,$1f,$3f,$3f,$3f,$7f,$fc,$fc ; ef40
    db $00,$00,$00,$00,$00,$00,$fe,$ff,$80,$80,$80,$80,$80,$80,$00,$00 ; ef50
    db $00,$00,$00,$01,$03,$03,$07,$0f,$00,$00,$00,$00,$00,$00,$00,$00 ; ef60
    db $ff,$ff,$ff,$fe,$fe,$fe,$fc,$fc,$f9,$f1,$03,$02,$00,$00,$02,$03 ; ef70
    db $1f,$3f,$3f,$3f,$1f,$0b,$20,$50,$00,$00,$00,$00,$00,$04,$1c,$28 ; ef80
    db $f8,$f0,$f0,$f0,$e0,$80,$00,$00,$06,$00,$00,$00,$00,$00,$00,$00 ; ef90
    db $07,$0f,$1f,$1f,$1f,$1f,$1f,$1f,$00,$08,$18,$11,$11,$11,$01,$01 ; efa0
    db $f0,$f8,$f8,$fc,$fc,$fc,$fe,$fe,$00,$08,$08,$0c,$04,$04,$02,$02 ; efb0
    db $1f,$0f,$0f,$07,$01,$02,$00,$00,$01,$00,$09,$03,$03,$05,$00,$00 ; efc0
    db $fe,$fe,$fe,$fe,$fe,$fc,$68,$10,$80,$80,$80,$80,$82,$40,$50,$2c ; efd0
    db $06,$77,$fb,$ff,$7f,$7f,$7f,$3c,$06,$7f,$ff,$bf,$3f,$1b,$1b,$0f ; efe0
    db $60,$40,$80,$80,$3c,$7c,$fc,$f8,$00,$60,$e0,$c0,$fc,$fc,$fc,$f8 ; eff0
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; f000
    db $00,$00,$00,$00,$00,$00,$00,$00,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; f010
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$00,$00,$00,$00,$00,$00,$00,$00 ; f020
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; f030
    db $01,$01,$01,$01,$01,$01,$7f,$00,$7f,$7f,$7f,$7f,$7f,$7f,$7f,$00 ; f040
    db $10,$10,$10,$10,$10,$10,$f7,$00,$f7,$f7,$f7,$f7,$f7,$f7,$f7,$00 ; f050
    db $1c,$3f,$7f,$7f,$ef,$ed,$a9,$28,$63,$40,$00,$00,$10,$12,$56,$00 ; f060
    db $13,$37,$ff,$df,$ff,$fd,$ff,$ff,$6c,$48,$00,$00,$00,$00,$00,$00 ; f070
    db $05,$8f,$ef,$fd,$ff,$ff,$ff,$ff,$7a,$70,$10,$00,$00,$00,$00,$00 ; f080
    db $8d,$df,$fd,$ff,$df,$ff,$ff,$ff,$72,$20,$00,$00,$00,$00,$00,$00 ; f090
    db $c3,$e7,$ff,$df,$fd,$ff,$ff,$ff,$3c,$18,$00,$00,$00,$00,$00,$00 ; f0a0
    db $ff,$ff,$ff,$ff,$70,$04,$00,$50,$ff,$ff,$73,$20,$8f,$fb,$ff,$af ; f0b0
    db $ff,$ff,$ff,$9f,$07,$53,$80,$00,$ff,$9f,$0f,$63,$f9,$ac,$7f,$ff ; f0c0
    db $ff,$ff,$ff,$f8,$e0,$82,$2e,$04,$ff,$fd,$f0,$c7,$1f,$7d,$d1,$fb ; f0d0
    db $ff,$ff,$ff,$e7,$00,$0c,$1c,$00,$ff,$e7,$42,$18,$ff,$f3,$e3,$ff ; f0e0
    db $30,$1d,$06,$10,$40,$e0,$f9,$ff,$cf,$e2,$f9,$ef,$bf,$1f,$06,$00 ; f0f0
    db $88,$01,$00,$48,$18,$be,$fe,$ff,$77,$fe,$ff,$b7,$e7,$41,$01,$00 ; f100
    db $80,$90,$e8,$20,$04,$0c,$5f,$ff,$7f,$6f,$17,$df,$fb,$f3,$a0,$00 ; f110
    db $60,$ec,$70,$01,$08,$dc,$ff,$ff,$9f,$13,$8f,$fe,$f7,$23,$00,$00 ; f120
    db $00,$00,$00,$ff,$00,$ff,$ff,$ff,$ff,$ff,$ff,$00,$ff,$00,$00,$00 ; f130
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$00,$ff,$ff,$ff,$ff,$ff,$ff ; f140
    db $38,$10,$00,$00,$00,$00,$00,$00,$c7,$ef,$ff,$ff,$ff,$ff,$ff,$ff ; f150
    db $60,$c0,$80,$82,$02,$06,$3e,$00,$83,$1d,$3d,$3c,$7c,$78,$80,$c1 ; f160
    db $00,$07,$3d,$00,$00,$00,$10,$10,$ff,$f8,$00,$c2,$f7,$f7,$e7,$e7 ; f170
    db $00,$00,$02,$02,$06,$04,$1c,$08,$db,$bc,$7c,$7c,$78,$b9,$c1,$e3 ; f180
    db $10,$20,$c0,$42,$03,$0c,$00,$00,$e7,$cb,$1d,$1c,$bc,$c0,$f3,$f7 ; f190
    db $1e,$3f,$7f,$ff,$ff,$ed,$23,$01,$ff,$ff,$ff,$ff,$f5,$a1,$f1,$f7 ; f1a0
    db $00,$00,$02,$c2,$f3,$ff,$ff,$ff,$db,$bc,$7c,$fc,$fd,$ff,$ff,$ff ; f1b0
    db $10,$20,$c4,$76,$bf,$ef,$fd,$ff,$e7,$cb,$19,$3a,$bf,$ef,$ff,$ff ; f1c0
    db $00,$00,$00,$06,$ce,$fb,$ef,$ff,$e3,$dd,$bd,$bc,$fe,$ff,$ff,$ff ; f1d0
    db $00,$07,$3d,$0e,$1f,$7f,$ef,$ff,$ff,$f8,$00,$ce,$ff,$ff,$ff,$ff ; f1e0
    db $00,$dd,$00,$dd,$00,$00,$dd,$dd,$ff,$ff,$ff,$ff,$00,$00,$ff,$ff ; f1f0
    db $ff,$80,$80,$80,$ff,$08,$08,$08,$ff,$80,$80,$80,$ff,$08,$08,$08 ; f200
    db $ff,$ff,$ff,$f7,$00,$00,$00,$00,$ff,$ff,$ff,$ff,$ff,$10,$10,$10 ; f210
    db $99,$ff,$99,$00,$00,$00,$00,$00,$ff,$ff,$99,$00,$00,$00,$00,$00 ; f220
    db $ff,$00,$ff,$ff,$00,$dd,$00,$dd,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; f230
    db $80,$80,$80,$80,$80,$80,$80,$80,$9e,$9e,$9e,$9e,$9e,$9e,$9e,$9e ; f240
    db $0b,$0b,$0b,$0b,$0b,$0b,$0b,$0b,$8b,$8b,$8b,$8b,$8b,$8b,$8b,$8b ; f250
    db $5e,$c3,$81,$81,$80,$00,$00,$00,$00,$00,$00,$10,$10,$7d,$7c,$38 ; f260
    db $00,$00,$80,$80,$80,$c0,$40,$60,$00,$00,$00,$00,$00,$00,$00,$00 ; f270
    db $30,$30,$20,$00,$00,$00,$00,$00,$21,$81,$81,$81,$81,$85,$85,$dd ; f280
    db $20,$00,$00,$00,$00,$00,$00,$00,$40,$a0,$b0,$b8,$d8,$e0,$f8,$fc ; f290
    db $60,$fc,$fd,$fd,$ff,$7f,$7f,$70,$9d,$1d,$7d,$fd,$ff,$df,$8f,$8f ; f2a0
    db $00,$00,$00,$00,$07,$18,$24,$2e,$fc,$fc,$fe,$fe,$f8,$e7,$db,$d1 ; f2b0
    db $20,$20,$20,$30,$30,$30,$3c,$3c,$df,$df,$df,$ef,$ef,$ef,$f3,$f3 ; f2c0
    db $46,$4e,$42,$40,$44,$4c,$2c,$2c,$b9,$b1,$bd,$be,$b8,$b0,$d0,$d2 ; f2d0
    db $30,$30,$30,$30,$30,$30,$30,$30,$f0,$f0,$f0,$f0,$b0,$b0,$b0,$b0 ; f2e0
    db $12,$0d,$00,$00,$c2,$20,$02,$84,$ec,$f2,$ff,$ff,$3d,$df,$fc,$7a ; f2f0
    db $1c,$26,$63,$63,$63,$32,$1c,$00,$1c,$26,$63,$63,$63,$32,$1c,$00 ; f300
    db $0c,$1c,$0c,$0c,$0c,$0c,$3f,$00,$0c,$1c,$0c,$0c,$0c,$0c,$3f,$00 ; f310
    db $3e,$63,$07,$1e,$3c,$70,$7f,$00,$3e,$63,$07,$1e,$3c,$70,$7f,$00 ; f320
    db $3f,$06,$0c,$1e,$03,$63,$3e,$00,$3f,$06,$0c,$1e,$03,$63,$3e,$00 ; f330
    db $0e,$1e,$36,$66,$7f,$06,$06,$00,$0e,$1e,$36,$66,$7f,$06,$06,$00 ; f340
    db $7e,$60,$7e,$03,$03,$63,$3e,$00,$7e,$60,$7e,$03,$03,$63,$3e,$00 ; f350
    db $1e,$30,$60,$7e,$63,$63,$3e,$00,$1e,$30,$60,$7e,$63,$63,$3e,$00 ; f360
    db $7f,$63,$06,$0c,$18,$18,$18,$00,$7f,$63,$06,$0c,$18,$18,$18,$00 ; f370
    db $3c,$62,$72,$3c,$4f,$43,$3e,$00,$3c,$62,$72,$3c,$4f,$43,$3e,$00 ; f380
    db $3e,$63,$63,$3f,$03,$06,$3c,$00,$3e,$63,$63,$3f,$03,$06,$3c,$00 ; f390
    db $81,$81,$81,$81,$81,$81,$01,$01,$81,$81,$81,$81,$81,$81,$01,$01 ; f3a0
    db $3f,$3f,$3f,$0f,$0f,$07,$03,$00,$c4,$e2,$ca,$f2,$f4,$fc,$fc,$ff ; f3b0
    db $00,$00,$80,$80,$e0,$e0,$fd,$7f,$00,$00,$00,$00,$80,$00,$3c,$b9 ; f3c0
    db $00,$00,$00,$00,$00,$04,$00,$01,$00,$00,$01,$02,$06,$0a,$0d,$02 ; f3d0
    db $0d,$0c,$10,$19,$1b,$1b,$3f,$3f,$12,$13,$0f,$27,$27,$27,$07,$07 ; f3e0
    db $07,$07,$07,$00,$00,$00,$00,$00,$1f,$1f,$0f,$0f,$07,$07,$03,$03 ; f3f0
    db $00,$00,$00,$ff,$ff,$00,$00,$00,$00,$00,$00,$ff,$ff,$00,$00,$00 ; f400
    db $1c,$36,$63,$63,$7f,$63,$63,$00,$1c,$36,$63,$63,$7f,$63,$63,$00 ; f410
    db $7e,$63,$63,$7e,$63,$63,$7e,$00,$7e,$63,$63,$7e,$63,$63,$7e,$00 ; f420
    db $1e,$33,$60,$60,$60,$33,$1e,$00,$1e,$33,$60,$60,$60,$33,$1e,$00 ; f430
    db $7c,$66,$63,$63,$63,$66,$7c,$00,$7c,$66,$63,$63,$63,$66,$7c,$00 ; f440
    db $3f,$30,$30,$3e,$30,$30,$3f,$00,$3f,$30,$30,$3e,$30,$30,$3f,$00 ; f450
    db $7f,$60,$60,$7e,$60,$60,$60,$00,$7f,$60,$60,$7e,$60,$60,$60,$00 ; f460
    db $1f,$30,$60,$67,$63,$33,$1f,$00,$1f,$30,$60,$67,$63,$33,$1f,$00 ; f470
    db $63,$63,$63,$7f,$63,$63,$63,$00,$63,$63,$63,$7f,$63,$63,$63,$00 ; f480
    db $1e,$0c,$0c,$0c,$0c,$0c,$1e,$00,$1e,$0c,$0c,$0c,$0c,$0c,$1e,$00 ; f490
    db $03,$03,$03,$03,$03,$63,$3e,$00,$03,$03,$03,$03,$03,$63,$3e,$00 ; f4a0
    db $63,$66,$6c,$78,$7c,$6e,$67,$00,$63,$66,$6c,$78,$7c,$6e,$67,$00 ; f4b0
    db $30,$30,$30,$30,$30,$30,$3f,$00,$30,$30,$30,$30,$30,$30,$3f,$00 ; f4c0
    db $63,$77,$7f,$7f,$6b,$63,$63,$00,$63,$77,$7f,$7f,$6b,$63,$63,$00 ; f4d0
    db $63,$73,$7b,$7f,$6f,$67,$63,$00,$63,$73,$7b,$7f,$6f,$67,$63,$00 ; f4e0
    db $3e,$63,$63,$63,$63,$63,$3e,$00,$3e,$63,$63,$63,$63,$63,$3e,$00 ; f4f0
    db $7e,$63,$63,$63,$7e,$60,$60,$00,$7e,$63,$63,$63,$7e,$60,$60,$00 ; f500
    db $3e,$63,$63,$63,$6f,$66,$3d,$00,$3e,$63,$63,$63,$6f,$66,$3d,$00 ; f510
    db $7e,$63,$63,$67,$7c,$6e,$67,$00,$7e,$63,$63,$67,$7c,$6e,$67,$00 ; f520
    db $3c,$66,$60,$3e,$03,$63,$3e,$00,$3c,$66,$60,$3e,$03,$63,$3e,$00 ; f530
    db $3f,$0c,$0c,$0c,$0c,$0c,$0c,$00,$3f,$0c,$0c,$0c,$0c,$0c,$0c,$00 ; f540
    db $63,$63,$63,$63,$63,$63,$3e,$00,$63,$63,$63,$63,$63,$63,$3e,$00 ; f550
    db $63,$63,$63,$77,$3e,$1c,$08,$00,$63,$63,$63,$77,$3e,$1c,$08,$00 ; f560
    db $63,$63,$6b,$7f,$7f,$36,$22,$00,$63,$63,$6b,$7f,$7f,$36,$22,$00 ; f570
    db $63,$77,$3e,$1c,$3e,$77,$63,$00,$63,$77,$3e,$1c,$3e,$77,$63,$00 ; f580
    db $33,$33,$12,$1e,$0c,$0c,$0c,$00,$33,$33,$12,$1e,$0c,$0c,$0c,$00 ; f590
    db $7f,$07,$0e,$1c,$38,$70,$7f,$00,$7f,$07,$0e,$1c,$38,$70,$7f,$00 ; f5a0
    db $24,$24,$24,$00,$00,$00,$00,$00,$24,$24,$24,$00,$00,$00,$00,$00 ; f5b0
    db $00,$00,$00,$18,$18,$00,$00,$00,$00,$00,$00,$18,$18,$00,$00,$00 ; f5c0
    db $7f,$00,$3e,$63,$63,$63,$3e,$00,$7f,$00,$3e,$63,$63,$63,$3e,$00 ; f5d0
    db $3c,$42,$99,$a1,$a1,$99,$42,$3c,$3c,$42,$99,$a1,$a1,$99,$42,$3c ; f5e0
    db $00,$00,$00,$00,$00,$18,$18,$00,$00,$00,$00,$00,$00,$18,$18,$00 ; f5f0
    db $01,$01,$01,$01,$01,$01,$01,$01,$00,$00,$00,$00,$00,$00,$00,$00 ; f600
    db $c0,$63,$3e,$30,$03,$3f,$3f,$30,$00,$80,$c1,$cf,$fc,$c0,$c0,$cf ; f610
    db $01,$01,$01,$01,$00,$00,$00,$03,$00,$00,$00,$00,$00,$00,$00,$00 ; f620
    db $06,$3e,$30,$8c,$ce,$66,$60,$c1,$f9,$c1,$cf,$73,$31,$19,$1f,$3e ; f630
    db $00,$c0,$60,$30,$18,$08,$18,$3f,$00,$00,$80,$c0,$e0,$f0,$e0,$c8 ; f640
    db $00,$00,$00,$00,$00,$00,$00,$80,$00,$00,$00,$00,$00,$00,$00,$00 ; f650
    db $7c,$78,$f8,$d0,$b0,$61,$20,$c0,$93,$b7,$67,$4f,$0f,$9e,$df,$3f ; f660
    db $c0,$60,$23,$26,$6c,$e8,$69,$33,$00,$80,$c0,$c1,$83,$27,$86,$cc ; f670
    db $7e,$40,$60,$71,$7f,$3f,$1f,$02,$01,$3f,$1f,$4e,$60,$3e,$1c,$01 ; f680
    db $0d,$38,$d0,$cd,$d0,$42,$32,$00,$f2,$c7,$2f,$b2,$2f,$bd,$cd,$ff ; f690
    db $02,$03,$03,$03,$01,$00,$00,$00,$01,$00,$02,$03,$01,$00,$00,$00 ; f6a0
    db $01,$73,$fb,$fe,$dc,$0f,$07,$07,$fe,$8d,$24,$f1,$db,$08,$07,$07 ; f6b0
    db $9c,$f0,$e0,$c6,$1c,$3c,$38,$30,$63,$0f,$5f,$39,$e3,$c3,$c7,$cf ; f6c0
    db $17,$17,$72,$78,$3c,$1f,$1e,$fc,$e8,$e8,$8d,$97,$c3,$e8,$e9,$03 ; f6d0
    db $e1,$c7,$8f,$3f,$fd,$fb,$e6,$84,$1e,$b8,$73,$c7,$1c,$78,$e1,$83 ; f6e0
    db $f9,$f3,$e7,$cf,$9e,$3c,$78,$f0,$66,$cc,$99,$33,$66,$cc,$98,$30 ; f6f0
    db $07,$07,$07,$00,$00,$00,$00,$00,$00,$07,$07,$00,$00,$00,$00,$00 ; f700
    db $e0,$c0,$00,$00,$00,$00,$00,$00,$e0,$c0,$00,$00,$00,$00,$00,$00 ; f710
    db $00,$00,$80,$e0,$30,$18,$0c,$04,$00,$00,$00,$00,$c0,$e0,$f0,$f8 ; f720
    db $05,$07,$06,$0c,$19,$3f,$7f,$f7,$f8,$f8,$f9,$f3,$e6,$c8,$9f,$37 ; f730
    db $e0,$c0,$80,$00,$00,$00,$00,$00,$60,$c0,$80,$00,$00,$00,$00,$00 ; f740
    db $00,$00,$00,$00,$00,$07,$04,$04,$00,$00,$00,$00,$00,$00,$03,$03 ; f750
    db $0c,$08,$18,$10,$30,$61,$41,$cc,$03,$07,$07,$0f,$0f,$1e,$3e,$33 ; f760
    db $9c,$3d,$79,$f9,$e9,$c9,$89,$09,$63,$c2,$96,$36,$66,$c6,$86,$06 ; f770
    db $00,$00,$00,$00,$00,$80,$c0,$67,$00,$00,$00,$00,$00,$00,$00,$80 ; f780
    db $00,$00,$00,$00,$00,$00,$00,$f0,$00,$00,$00,$00,$00,$00,$00,$00 ; f790
    db $34,$16,$17,$77,$f3,$f1,$c0,$ff,$c3,$e1,$e4,$86,$33,$f1,$40,$00 ; f7a0
    db $38,$0c,$06,$83,$82,$c3,$ff,$c3,$c0,$f0,$f8,$7c,$7d,$3c,$81,$3d ; f7b0
    db $90,$80,$80,$c1,$ff,$ff,$7e,$0d,$6f,$7f,$7f,$3e,$80,$fc,$79,$02 ; f7c0
    db $02,$06,$4e,$de,$8c,$4c,$e7,$83,$fc,$f8,$b2,$26,$74,$b0,$18,$7c ; f7d0
    db $18,$30,$20,$30,$3f,$3f,$1f,$00,$07,$0f,$1f,$0f,$20,$3f,$1f,$00 ; f7e0
    db $13,$31,$71,$fb,$ff,$df,$8e,$00,$ec,$ce,$8e,$24,$71,$df,$8e,$00 ; f7f0
    db $00,$00,$00,$00,$00,$f0,$9c,$c6,$00,$00,$00,$00,$00,$00,$60,$38 ; f800
    db $00,$00,$00,$07,$04,$04,$fe,$8c,$00,$00,$00,$00,$03,$03,$01,$73 ; f810
    db $c3,$e2,$60,$c1,$03,$10,$e1,$e3,$bc,$9d,$1f,$3e,$fc,$ef,$1e,$9c ; f820
    db $c4,$61,$e0,$03,$9f,$8f,$ce,$c6,$3b,$9e,$1f,$fc,$62,$76,$37,$b9 ; f830
    db $c7,$43,$c6,$8f,$98,$90,$84,$1c,$b9,$3d,$38,$70,$67,$6f,$7b,$e3 ; f840
    db $e0,$79,$71,$f1,$65,$05,$4d,$cd,$9f,$46,$6e,$0e,$9a,$fa,$b2,$32 ; f850
    db $19,$99,$cb,$c3,$e6,$7f,$7f,$3f,$e6,$66,$34,$bc,$99,$40,$7f,$3f ; f860
    db $dc,$9c,$3c,$76,$f7,$e7,$c3,$81,$23,$6b,$cb,$91,$34,$66,$c3,$81 ; f870
    db $09,$09,$09,$09,$0d,$0f,$0f,$07,$06,$06,$06,$06,$02,$08,$0f,$07 ; f880
    db $00,$00,$00,$80,$e0,$30,$10,$30,$00,$00,$00,$00,$00,$c0,$e0,$c0 ; f890
    db $f0,$98,$08,$8c,$04,$1c,$3c,$7c,$10,$60,$f0,$70,$f8,$e0,$cc,$80 ; f8a0
    db $f4,$f4,$f4,$a4,$24,$24,$64,$c4,$28,$68,$c8,$98,$18,$18,$18,$38 ; f8b0
    db $c6,$42,$03,$01,$03,$ff,$ff,$fe,$38,$bc,$fc,$fe,$fc,$01,$ff,$fe ; f8c0
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; f8d0
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; f8e0
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; f8f0
    db $08,$f0,$ef,$83,$02,$80,$c0,$da,$f7,$0f,$10,$7c,$fd,$ff,$ff,$ff ; f900
    db $00,$00,$00,$00,$00,$00,$06,$07,$00,$00,$00,$00,$1f,$3f,$79,$38 ; f910
    db $00,$03,$87,$80,$e7,$ec,$78,$71,$00,$00,$78,$7f,$18,$13,$87,$8e ; f920
    db $f8,$f0,$d8,$1e,$17,$03,$06,$02,$00,$0c,$27,$e1,$e8,$fc,$f9,$fd ; f930
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$c0,$e0,$f0,$e0,$c0 ; f940
    db $00,$00,$00,$00,$00,$00,$03,$03,$00,$00,$00,$00,$00,$00,$04,$3c ; f950
    db $04,$1f,$1f,$3c,$00,$be,$ff,$70,$1b,$00,$00,$03,$3f,$41,$00,$8f ; f960
    db $ff,$3f,$f0,$13,$03,$4f,$ba,$fc,$00,$c0,$0f,$ee,$fe,$bc,$4d,$33 ; f970
    db $00,$00,$00,$f8,$fb,$4f,$01,$04,$c0,$f8,$fc,$06,$04,$b0,$fe,$fa ; f980
    db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$01,$03,$07,$1f ; f990
    db $7c,$07,$03,$27,$ff,$7f,$f5,$e0,$83,$f8,$fd,$d9,$07,$8f,$3f,$ff ; f9a0
    db $e0,$f8,$fe,$bf,$7f,$8f,$ee,$60,$7f,$f7,$c1,$c7,$99,$fc,$f1,$ff ; f9b0
    db $06,$00,$08,$fc,$f8,$98,$38,$1f,$ff,$ff,$ff,$f3,$07,$67,$c7,$e0 ; f9c0
    db $00,$00,$00,$00,$00,$00,$00,$f0,$f0,$fe,$ff,$f0,$e0,$f8,$fc,$0c ; f9d0
    db $00,$a0,$e3,$8f,$f8,$f0,$e8,$ff,$ff,$5f,$1c,$70,$1f,$ff,$ff,$ff ; f9e0
    db $01,$01,$c9,$ff,$7d,$38,$1c,$fc,$ff,$ff,$3f,$ff,$fe,$ff,$e3,$03 ; f9f0
    db $e0,$a0,$e0,$f0,$ff,$7f,$3f,$7f,$ff,$ff,$9f,$0f,$00,$80,$c0,$80 ; fa00
    db $1a,$df,$83,$07,$81,$bb,$fe,$3e,$e5,$20,$7c,$f8,$7e,$44,$01,$c1 ; fa10
    db $08,$f0,$e6,$83,$02,$00,$00,$00,$f7,$0f,$19,$7c,$fd,$ff,$ff,$ff ; fa20
    db $78,$00,$20,$1f,$06,$e3,$63,$1e,$86,$ff,$df,$e0,$f8,$1c,$9c,$e0 ; fa30
    db $3f,$0f,$9f,$c5,$f8,$f0,$f0,$e0,$f0,$f0,$e0,$fa,$85,$08,$00,$00 ; fa40
    db $e2,$f0,$bf,$1f,$0a,$10,$36,$00,$1d,$0f,$40,$e0,$f5,$e7,$00,$00 ; fa50
    db $d1,$80,$00,$00,$00,$00,$00,$00,$2e,$7f,$ff,$f7,$e0,$c0,$00,$00 ; fa60
    db $fc,$14,$00,$00,$00,$00,$00,$00,$01,$e0,$a0,$00,$00,$00,$00,$00 ; fa70
    db $0a,$0f,$12,$00,$00,$00,$00,$00,$f5,$f0,$6c,$3c,$10,$00,$00,$00 ; fa80
    db $8c,$f8,$f0,$00,$00,$00,$00,$00,$70,$00,$00,$00,$00,$00,$00,$00 ; fa90
    db $00,$00,$00,$00,$21,$77,$3f,$1f,$03,$0f,$1f,$3f,$1e,$08,$40,$e0 ; faa0
    db $bf,$9f,$0d,$1f,$31,$71,$e0,$80,$4c,$63,$f2,$e0,$ce,$8e,$1f,$7f ; fab0
    db $f8,$fc,$ff,$f9,$df,$8e,$0c,$3f,$07,$03,$20,$36,$38,$79,$fb,$c4 ; fac0
    db $01,$01,$07,$01,$e3,$ff,$4d,$01,$00,$06,$18,$7e,$1c,$00,$32,$7e ; fad0
    db $83,$e7,$fb,$c0,$9f,$ff,$ff,$ff,$7c,$18,$04,$3f,$7f,$f0,$00,$00 ; fae0
    db $38,$7c,$c0,$e0,$f3,$ef,$9e,$fc,$c7,$83,$3f,$1f,$ff,$17,$61,$03 ; faf0
    db $3f,$6e,$fc,$1e,$0f,$ff,$f9,$71,$c2,$97,$07,$e3,$f3,$ab,$96,$9f ; fb00
    db $0e,$ff,$c3,$09,$cd,$f9,$f3,$ff,$f1,$00,$3c,$f6,$32,$86,$8c,$c0 ; fb10
    db $01,$03,$03,$01,$03,$00,$00,$00,$3e,$1c,$1c,$06,$00,$00,$00,$00 ; fb20
    db $ff,$f1,$e0,$f8,$fe,$13,$3f,$fe,$07,$0f,$1f,$07,$01,$ec,$c0,$01 ; fb30
    db $ff,$ff,$7e,$1f,$0f,$9f,$bf,$ff,$f0,$f8,$ff,$ff,$ff,$6f,$43,$00 ; fb40
    db $8f,$7f,$06,$c0,$ff,$ff,$ff,$ff,$70,$80,$f9,$ff,$ff,$ff,$ff,$3f ; fb50
    db $00,$03,$1e,$09,$07,$00,$00,$00,$00,$00,$01,$06,$00,$00,$00,$00 ; fb60
    db $67,$c3,$c2,$80,$0c,$00,$00,$00,$98,$3c,$3d,$7f,$f3,$cf,$03,$00 ; fb70
    db $00,$c2,$aa,$be,$eb,$7d,$ed,$63,$00,$00,$41,$e1,$14,$8b,$52,$fe ; fb80
    db $8a,$ca,$ce,$fa,$d3,$49,$79,$6d,$02,$07,$13,$07,$6c,$b6,$8e,$b6 ; fb90
    db $0a,$0a,$ee,$42,$6b,$f9,$d9,$9d,$00,$15,$11,$bd,$96,$56,$b6,$66 ; fba0
    db $00,$03,$87,$8b,$c6,$cd,$4e,$9a,$00,$00,$01,$04,$9d,$bb,$b5,$7d ; fbb0
    db $76,$1e,$5d,$f7,$f3,$6a,$24,$8e,$ab,$e3,$b7,$5f,$ee,$bf,$df,$ff ; fbc0
    db $2b,$9b,$8e,$32,$a5,$ab,$4d,$dc,$fe,$ff,$f9,$cd,$7b,$df,$ff,$ff ; fbd0
    db $bf,$de,$a6,$4d,$bb,$f1,$ff,$f7,$4c,$39,$d9,$bb,$f7,$ff,$ff,$ff ; fbe0
    db $fc,$ea,$49,$19,$cb,$a7,$ff,$fb,$b3,$fd,$b7,$ef,$ff,$ff,$ff,$ff ; fbf0
    db $62,$4e,$d7,$de,$ff,$ed,$49,$00,$df,$f3,$be,$7d,$e4,$3f,$be,$ff ; fc00
    db $de,$b7,$bd,$b7,$ff,$db,$6a,$02,$a9,$da,$63,$cc,$a9,$a6,$d5,$ff ; fc10
    db $9f,$b6,$bb,$9a,$df,$b5,$05,$20,$f5,$c9,$d6,$67,$72,$7a,$ff,$ff ; fc20
    db $be,$d7,$dd,$6f,$fa,$7f,$82,$00,$65,$69,$6e,$da,$2f,$98,$fd,$ff ; fc30
    db $ff,$ff,$ff,$bf,$1f,$87,$c1,$f0,$00,$00,$de,$ff,$ff,$ff,$ff,$ff ; fc40
    db $ff,$ff,$ff,$ff,$cf,$eb,$3b,$33,$00,$00,$5b,$ff,$ff,$ff,$ff,$ff ; fc50
    db $ff,$ff,$ff,$fc,$f8,$f8,$9e,$07,$00,$82,$ef,$ff,$ff,$ff,$ff,$ff ; fc60
    db $ff,$ff,$ff,$fe,$70,$71,$e1,$e5,$00,$02,$e7,$ff,$ff,$ff,$ff,$ff ; fc70
    db $f3,$a0,$f0,$f3,$df,$8e,$ec,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fc80
    db $03,$81,$0f,$ff,$f9,$31,$1f,$dd,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fc90
    db $83,$c7,$fe,$cc,$5f,$ff,$fb,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fca0
    db $31,$33,$67,$fd,$d0,$03,$f7,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fcb0
    db $1a,$df,$83,$07,$c1,$fb,$ff,$ff,$e5,$20,$7c,$f8,$7e,$4c,$cd,$ed ; fcc0
    db $08,$f0,$ef,$83,$02,$08,$8d,$af,$f7,$0f,$10,$7c,$fd,$ff,$ff,$ff ; fcd0
    db $e7,$e7,$cf,$df,$bf,$7f,$ff,$ff,$ff,$ff,$fd,$fb,$fb,$f7,$a4,$00 ; fce0
    db $cf,$e3,$79,$7d,$3f,$bf,$9f,$df,$ff,$ff,$ff,$ff,$fb,$77,$e7,$62 ; fcf0
    db $c0,$f0,$f0,$fe,$ff,$fc,$e8,$cf,$ff,$ff,$ff,$ff,$ff,$ef,$b7,$b7 ; fd00
    db $f7,$f3,$35,$1c,$0c,$25,$fe,$fe,$ff,$ff,$ff,$f7,$f7,$fb,$d9,$95 ; fd10
    db $c3,$c1,$e0,$70,$b0,$f9,$7f,$3f,$ff,$ff,$ff,$ff,$ff,$fe,$f6,$e2 ; fd20
    db $83,$c7,$c3,$f9,$7c,$3c,$1f,$1f,$ff,$ff,$ff,$ff,$fb,$f3,$f7,$e5 ; fd30
    db $f2,$f8,$f8,$f8,$f9,$f1,$f3,$f3,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fd40
    db $84,$81,$c1,$c3,$87,$9f,$9f,$cf,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fd50
    db $88,$88,$88,$80,$80,$80,$c0,$c0,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fd60
    db $68,$60,$60,$7c,$6e,$6f,$ef,$e7,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fd70
    db $14,$10,$00,$00,$01,$01,$83,$83,$eb,$ef,$ff,$ff,$ff,$ff,$ff,$ff ; fd80
    db $cb,$ab,$1b,$03,$1b,$99,$99,$8b,$37,$57,$e7,$ff,$f7,$ff,$ff,$ff ; fd90
    db $f7,$7d,$fe,$79,$7e,$7a,$f6,$fa,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fda0
    db $3c,$59,$db,$fa,$de,$ca,$a8,$c0,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fdb0
    db $82,$a9,$aa,$ea,$c9,$c8,$88,$88,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fdc0
    db $66,$64,$64,$62,$62,$68,$68,$68,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fdd0
    db $c8,$61,$68,$48,$00,$20,$00,$00,$b7,$de,$d7,$f7,$ff,$ff,$ff,$ff ; fde0
    db $41,$55,$90,$09,$90,$85,$a3,$53,$bf,$ab,$6f,$f7,$6f,$7b,$5f,$af ; fdf0
    db $7e,$ff,$7b,$73,$ff,$f5,$7b,$7d,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fe00
    db $aa,$32,$96,$83,$ab,$bf,$7a,$9a,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fe10
    db $ac,$8a,$9a,$92,$d2,$92,$92,$90,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fe20
    db $04,$2d,$29,$21,$60,$6a,$63,$62,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fe30
    db $44,$21,$89,$21,$08,$12,$82,$80,$bb,$de,$76,$fe,$f7,$ed,$7d,$ff ; fe40
    db $a9,$30,$41,$e1,$a5,$81,$b5,$60,$57,$cf,$bf,$1f,$5b,$7f,$4b,$9f ; fe50
    db $fe,$f6,$7f,$ff,$ff,$ff,$fb,$77,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fe60
    db $b5,$6d,$45,$d0,$52,$7a,$f3,$62,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fe70
    db $03,$43,$62,$e8,$4a,$48,$0c,$28,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fe80
    db $11,$11,$19,$55,$44,$44,$45,$84,$ff,$ff,$ff,$fb,$ff,$ff,$be,$ff ; fe90
    db $84,$00,$60,$21,$05,$a4,$e8,$94,$fb,$ff,$bf,$de,$fa,$db,$97,$eb ; fea0
    db $13,$83,$11,$15,$43,$a9,$61,$2d,$ef,$7f,$ef,$eb,$bf,$57,$9f,$d3 ; feb0
    db $f8,$fe,$fa,$ff,$fc,$f7,$f5,$fa,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fec0
    db $56,$da,$7a,$d0,$e2,$94,$e6,$d4,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fed0
    db $50,$10,$b2,$68,$a8,$a0,$a0,$61,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fee0
    db $12,$33,$23,$29,$a1,$04,$00,$02,$ff,$fe,$ff,$f7,$ff,$ff,$ff,$fd ; fef0
    db $49,$01,$29,$01,$81,$80,$10,$00,$ff,$ff,$f7,$ff,$ff,$ff,$ef,$ff ; ff00
    db $83,$83,$23,$83,$03,$03,$83,$23,$ff,$ff,$df,$7f,$ff,$ff,$7f,$df ; ff10
    db $f5,$f5,$f5,$f5,$fb,$fb,$fd,$f8,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ff20
    db $f1,$f5,$d5,$95,$55,$b4,$64,$4c,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ff30
    db $cb,$cb,$c9,$c9,$4d,$4d,$1c,$14,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ff40
    db $ca,$c8,$8a,$89,$1a,$2a,$2a,$2a,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ff50
    db $ef,$ee,$6a,$4c,$05,$40,$48,$49,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ff60
    db $2b,$2b,$2f,$ab,$0b,$03,$0b,$4b,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ff70
    db $00,$00,$00,$00,$80,$00,$80,$d0,$00,$00,$00,$00,$00,$e0,$70,$28 ; ff80
    db $18,$df,$81,$07,$81,$bb,$ff,$ff,$e7,$20,$7e,$f8,$7e,$c4,$c5,$d5 ; ff90
    db $08,$70,$ef,$83,$42,$60,$e0,$f1,$f7,$0f,$10,$7c,$fd,$ff,$ff,$ff ; ffa0
    db $18,$df,$83,$07,$81,$bb,$ff,$ff,$e7,$20,$7c,$f8,$fe,$c4,$c1,$cb ; ffb0
    db $00,$03,$03,$07,$07,$0f,$3f,$3f,$1f,$1c,$1c,$18,$18,$71,$43,$c3 ; ffc0
    db $00,$00,$00,$04,$00,$01,$04,$10,$03,$03,$07,$0b,$0f,$1e,$1b,$0f ; ffd0
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; ffe0
    db $ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff ; fff0
    assert $ == $10000
