; CHECKERS for the Atari 2600 (NTSC, 4K).  Assemble: dasm checkers.asm -f3 -ocheckers.bin
; Two players share the left joystick. Press fire on a piece, then on its destination.
; Game RESET starts over. Cursor colour shows whose turn it is (white or red).
;
; HOW IT WORKS
;  * The 8x8 board is stored as one nibble per row per side: bit k is the k-th
;    dark square of that row. Three arrays: White, Red, Kings.
;  * The board is drawn with the playfield, rewritten twice per scanline
;    (left half, then right half). A nibble indexes ROM tables giving the bytes.
;  * The playfield has one colour per line, so lines alternate: white pieces,
;    red pieces, board squares. Kings look like two stacked discs.
;  * Move checking is spread over several frames (2 squares per frame) so it
;    never overruns the TV frame.
        processor 6502

VSYNC   = $00
VBLANK  = $01
WSYNC   = $02
COLUPF  = $08
COLUBK  = $09
CTRLPF  = $0A
PF0     = $0D
PF1     = $0E
PF2     = $0F
INPT4   = $3C
SWCHA   = $280
SWCHB   = $282
INTIM   = $284
TIM64T  = $296

WHITEC  = $0E
REDC    = $44
BOARDC  = $D4
SELC    = $1E

        SEG.U ram
        ORG $80
White   ds 8            ; row 0 = bottom of screen
Red     ds 8
Kings   ds 8
DWhite  ds 8            ; display indexes, rebuilt every frame
DRed    ds 8
DWMen   ds 8            ; same but without kings (makes the split in a king)
DRMen   ds 8
DCur    ds 8
DSel    ds 8
Turn    ds 1            ; 0 = White, 1 = Red
CurR    ds 1
CurC    ds 1
SelR    ds 1            ; $FF = nothing selected
SelC    ds 1
ToR     ds 1
ToC     ds 1
Dist    ds 1            ; 1 = step, 2 = jump
Chain   ds 1            ; nonzero during a multi-jump
Scan    ds 1            ; next dark square to examine, 32 = finished
CanStep ds 1
CanJump ds 1
Over    ds 1            ; nonzero when the game has ended
PrevJoy ds 1
PrevBtn ds 1
Frame   ds 1
CurCol  ds 1
Dir     ds 1
FR      ds 1            ; square being tested by CanMove
FC      ds 1
Tmp     ds 1
Tmp2    ds 1

        SEG code
        ORG $F000

Reset:
        sei
        cld
        ldx #0
        txa
Clear:  dex             ; zero all RAM and TIA; leaves S = $FF
        txs
        pha
        bne Clear
        jsr NewGame

MainLoop:
        lda #2
        sta VBLANK
        sta VSYNC
        sta WSYNC
        sta WSYNC
        sta WSYNC
        lda #0
        sta VSYNC
        nop             ; keep the timer write off the cycle where the old
                        ; countdown wraps, or it can keep counting fast
        lda #43         ; about 37 lines of vertical blank
        sta TIM64T

        inc Frame
        lda SWCHB
        lsr             ; bit 0 = Game Reset switch
        bcs NoReset
        jsr NewGame
NoReset:
        jsr BuildDisplay
        lda Turn
        ldx Over
        beq Colour
        eor #1          ; game over: the other side won
Colour: tax
        lda TurnCol,x
        ldy Over
        beq SetCur
        ldy Frame       ; flash the winner's colour
        bpl SetCur
        lda #0
SetCur: sta CurCol
        lda #0
        sta COLUBK
        sta CTRLPF      ; repeat mode, so both halves can differ

WaitVB: lda INTIM
        bne WaitVB
        sta WSYNC
        sta VBLANK      ; A = 0: beam on
        ldy #7          ; draw row 7 (top) first
        jmp RowLoop

; THE KERNEL (drawing code). Each pass draws one board row, 24 scanlines:
;   3 lines of cursor/selection bar, 6 x 3 lines (white, red, board), 3 lines of bar.
; Every line is written out in full because the timing is fixed: the left half of
; the playfield must be loaded before the beam gets there, and the right half
; rewritten after the left is drawn but before the beam reaches the right.
; A line uses about 63 of the 76 CPU cycles available.
        ALIGN 256
RowLoop:
        sta WSYNC
        lda CurCol
        sta COLUPF
        ldx DCur,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #SELC
        sta COLUPF
        ldx DSel,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #0
        sta COLUPF
        ldx DSel,y
        lda #0
        sta PF0
        lda T1,x
        and #$00
        sta PF1
        lda T2,x
        and #$00
        sta PF2
        lda T3,x
        and #$00
        sta PF0
        lda T4,x
        and #$00
        sta PF1
        lda T5,x
        and #$00
        sta PF2
        sta WSYNC
        lda #WHITEC
        sta COLUPF
        ldx DWhite,y
        lda #0
        sta PF0
        lda T1,x
        and #$66
        sta PF1
        lda T2,x
        and #$66
        sta PF2
        lda T3,x
        and #$66
        sta PF0
        lda T4,x
        and #$66
        sta PF1
        lda T5,x
        and #$66
        sta PF2
        sta WSYNC
        lda #REDC
        sta COLUPF
        ldx DRed,y
        lda #0
        sta PF0
        lda T1,x
        and #$66
        sta PF1
        lda T2,x
        and #$66
        sta PF2
        lda T3,x
        and #$66
        sta PF0
        lda T4,x
        and #$66
        sta PF1
        lda T5,x
        and #$66
        sta PF2
        sta WSYNC
        lda #BOARDC
        sta COLUPF
        ldx Board,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #WHITEC
        sta COLUPF
        ldx DWhite,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #REDC
        sta COLUPF
        ldx DRed,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #BOARDC
        sta COLUPF
        ldx Board,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #WHITEC
        sta COLUPF
        ldx DWMen,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #REDC
        sta COLUPF
        ldx DRMen,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #BOARDC
        sta COLUPF
        ldx Board,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #WHITEC
        sta COLUPF
        ldx DWMen,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #REDC
        sta COLUPF
        ldx DRMen,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #BOARDC
        sta COLUPF
        ldx Board,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #WHITEC
        sta COLUPF
        ldx DWhite,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #REDC
        sta COLUPF
        ldx DRed,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #BOARDC
        sta COLUPF
        ldx Board,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #WHITEC
        sta COLUPF
        ldx DWhite,y
        lda #0
        sta PF0
        lda T1,x
        and #$66
        sta PF1
        lda T2,x
        and #$66
        sta PF2
        lda T3,x
        and #$66
        sta PF0
        lda T4,x
        and #$66
        sta PF1
        lda T5,x
        and #$66
        sta PF2
        sta WSYNC
        lda #REDC
        sta COLUPF
        ldx DRed,y
        lda #0
        sta PF0
        lda T1,x
        and #$66
        sta PF1
        lda T2,x
        and #$66
        sta PF2
        lda T3,x
        and #$66
        sta PF0
        lda T4,x
        and #$66
        sta PF1
        lda T5,x
        and #$66
        sta PF2
        sta WSYNC
        lda #BOARDC
        sta COLUPF
        ldx Board,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda CurCol
        sta COLUPF
        ldx DCur,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #SELC
        sta COLUPF
        ldx DSel,y
        lda #0
        sta PF0
        lda T1,x
        and #$FF
        sta PF1
        lda T2,x
        and #$FF
        sta PF2
        lda T3,x
        and #$FF
        sta PF0
        lda T4,x
        and #$FF
        sta PF1
        lda T5,x
        and #$FF
        sta PF2
        sta WSYNC
        lda #0
        sta COLUPF
        ldx DSel,y
        lda #0
        sta PF0
        lda T1,x
        and #$00
        sta PF1
        lda T2,x
        and #$00
        sta PF2
        lda T3,x
        and #$00
        sta PF0
        lda T4,x
        and #$00
        sta PF1
        lda T5,x
        and #$00
        sta PF2
        dey
        bmi Done
        jmp RowLoop
Done:

        sta WSYNC
        lda #0
        sta PF0
        sta PF1
        sta PF2
        lda #2
        sta VBLANK
        lda #35         ; about 30 lines of overscan
        sta TIM64T
        jsr Logic
WaitOS: lda INTIM
        bne WaitOS
        sta WSYNC
        jmp MainLoop

;---------------------------------------------------------------
NewGame:
        ldx #7
NG1:    lda #0
        sta Kings,x
        sta White,x
        sta Red,x
        cpx #3
        bcs NG2
        lda #$0F
        sta White,x     ; rows 0-2
NG2:    cpx #5
        bcc NG3
        lda #$0F
        sta Red,x       ; rows 5-7
NG3:    dex
        bpl NG1
        lda #0
        sta Turn
        sta Chain
        sta Over
        sta CurC
        lda #2
        sta CurR
        ; fall through
StartScan:
        lda #0
        sta Scan
        sta CanStep
        sta CanJump
        lda #$FF
        sta SelR
        rts

;---------------------------------------------------------------
BuildDisplay:
        ldx #7
BD1:    lda White,x
        ora Parity,x
        sta DWhite,x
        lda Red,x
        ora Parity,x
        sta DRed,x
        lda Kings,x
        eor #$FF
        sta Tmp
        and DWhite,x
        ora Parity,x
        sta DWMen,x
        lda Tmp
        and DRed,x
        ora Parity,x
        sta DRMen,x
        lda #0          ; cursor/selection: index 0 or 32+column
        sta DCur,x
        sta DSel,x
        dex
        bpl BD1
        ldx CurR
        lda CurC
        clc
        adc #32
        sta DCur,x
        ldx SelR
        bmi BD2
        lda SelC
        clc
        adc #32
        sta DSel,x
BD2:    rts

;---------------------------------------------------------------
; Square (row Y, column A) -> carry set if dark; X = bit number
Square:
        sta Tmp
        lsr             ; column / 2 = bit number
        tax
        tya
        eor Tmp
        lsr             ; carry set = (row+col) odd = light square
        bcs SqLight
        sec
        rts
SqLight:
        clc
        rts

; Can the piece at FR,FC move to ToR,ToC by Dist?  Carry set = yes.
; The piece at FR,FC must belong to the side whose turn it is.
Legal:
        lda ToR
        cmp #8          ; unsigned, so negatives fail too
        bcs No
        lda ToC
        cmp #8
        bcs No
        ldy ToR
        jsr Square      ; destination must be dark...
        bcc No
        lda White,y
        ora Red,y
        and Bit,x
        bne No          ; ...and empty
        lda ToC
        sec
        sbc FC
        bcs L1
        eor #$FF
        adc #1
L1:     cmp Dist
        bne No
        ldy FR
        lda FC
        jsr Square
        lda Kings,y
        and Bit,x
        sta Tmp2        ; nonzero if the mover is a king
        lda ToR
        sec
        sbc FR
        bcs L2
        eor #$FF
        adc #1
L2:     cmp Dist
        bne No
        lda Tmp2
        bne L4          ; kings go either way
        lda ToR
        cmp FR          ; carry set = up
        lda #0
        rol             ; 1 = up, 0 = down
        cmp Turn        ; White(0) must go up, Red(1) down
        beq No
L4:     lda Dist
        cmp #2
        bcc Yes
        lda FR          ; a jump needs an enemy in the middle
        clc
        adc ToR
        lsr
        tay
        lda FC
        clc
        adc ToC
        lsr
        jsr Square
        lda Turn
        bne L5
        lda Red,y
        jmp L6
L5:     lda White,y
L6:     and Bit,x
        beq No
Yes:    sec
        rts
No:     clc
        rts

; Does FR,FC hold a piece of the side to move?  Carry set = yes.
Mine:
        ldy FR
        lda FC
        jsr Square
        bcc No
        lda Turn
        bne M1
        lda White,y
        jmp M2
M1:     lda Red,y
M2:     and Bit,x
        beq No
        sec
        rts

; Can the piece at FR,FC go Dist in any diagonal?  Carry set = yes.
CanMove:
        lda #3
        sta Dir
CM1:    ldx Dir
        lda FR
        ldy DRow,x
        jsr Offset
        sta ToR
        ldx Dir
        lda FC
        ldy DCol,x
        jsr Offset
        sta ToC
        jsr Legal
        bcs CM2
        dec Dir
        bpl CM1
        clc
CM2:    rts

; A + (Y = +1 or -1) * Dist
Offset:
        sty Tmp
        clc
        adc Tmp
        ldx Dist
        cpx #2
        bne Of1
        clc
        adc Tmp
Of1:    rts

;---------------------------------------------------------------
Logic:
        lda Over
        bne Ret
        lda Scan
        cmp #32
        bcs Input
        jsr ScanOne     ; still checking what moves exist
        lda Scan
        cmp #32
        bcc Ret
        lda CanStep     ; finished: no moves at all means this side loses
        ora CanJump
        bne Ret
        inc Over
Ret:    rts

ScanOne:                ; Scan 0-31 -> row Scan/4, one of its dark columns
        lda Scan
        lsr
        lsr
        sta FR
        and #1
        sta Tmp
        lda Scan
        and #3
        asl
        ora Tmp
        sta FC
        inc Scan
        jsr Mine
        bcc Ret
        lda #1
        sta Dist
        jsr CanMove
        bcc SO1
        inc CanStep
SO1:    lda #2
        sta Dist
        jsr CanMove
        bcc Ret
        inc CanJump
        rts

Input:
        lda SWCHA
        eor #$FF        ; 1 = pushed
        and #$F0
        tax
        eor PrevJoy
        stx PrevJoy
        and PrevJoy     ; only newly pushed directions
        asl             ; right
        bcc I1
        ldx CurC
        cpx #7
        bcs I1
        inc CurC
I1:     asl             ; left
        bcc I2
        ldx CurC
        beq I2
        dec CurC
I2:     asl             ; down
        bcc I3
        ldx CurR
        beq I3
        dec CurR
I3:     asl             ; up
        bcc I4
        ldx CurR
        cpx #7
        bcs I4
        inc CurR
I4:     lda INPT4
        eor #$FF
        and #$80
        tax
        eor PrevBtn
        stx PrevBtn
        and PrevBtn
        beq Ret

        ; Fire was pressed. On one of your pieces: select it.
        lda Chain
        bne TryMove     ; during a multi-jump the piece is fixed
        lda CurR
        sta FR
        lda CurC
        sta FC
        jsr Mine
        bcc TryMove
        lda CurR
        sta SelR
        lda CurC
        sta SelC
Ret2:   rts

TryMove:
        lda SelR
        bmi Ret2
        sta FR
        lda SelC
        sta FC
        lda CurR
        sta ToR
        lda CurC
        sta ToC
        lda #2
        sta Dist
        jsr Legal
        bcs DoMove
        lda CanJump     ; captures are compulsory
        bne Ret2
        lda #1
        sta Dist
        jsr Legal
        bcc Ret2

DoMove:
        ldy FR          ; lift the piece, remembering if it is a king
        lda FC
        jsr Square
        lda Kings,y
        and Bit,x
        sta Tmp2
        jsr Remove
        ldy ToR
        lda ToC
        jsr Square
        lda Turn
        bne D1
        lda White,y
        ora Bit,x
        sta White,y
        jmp D2
D1:     lda Red,y
        ora Bit,x
        sta Red,y
D2:     lda Tmp2
        beq D3
        lda Kings,y
        ora Bit,x
        sta Kings,y
D3:     lda Dist
        cmp #2
        bne D4
        lda FR          ; remove the captured piece
        clc
        adc ToR
        lsr
        tay
        lda FC
        clc
        adc ToC
        lsr
        jsr Square
        jsr Remove
D4:     lda Tmp2
        bne D5
        ldy ToR         ; crown a man on the far row; this ends the turn
        ldx Turn
        tya
        cmp LastRow,x
        bne D5
        lda ToC
        jsr Square
        lda Kings,y
        ora Bit,x
        sta Kings,y
        jmp EndTurn
D5:     lda Dist
        cmp #2
        bne EndTurn
        lda ToR         ; can the same piece jump again?
        sta FR
        lda ToC
        sta FC
        jsr CanMove
        bcc EndTurn
        lda FR
        sta SelR
        lda FC
        sta SelC
        inc Chain
        rts
EndTurn:
        lda Turn
        eor #1
        sta Turn
        lda #0
        sta Chain
        jmp StartScan

; Clear square: row Y, bit number X
Remove:
        lda Bit,x
        eor #$FF
        sta Tmp
        and White,y
        sta White,y
        lda Tmp
        and Red,y
        sta Red,y
        lda Tmp
        and Kings,y
        sta Kings,y
        rts

Bit:     .byte 1,2,4,8
DRow:    .byte 1,1,$FF,$FF
DCol:    .byte 1,$FF,1,$FF
LastRow: .byte 7,0
TurnCol: .byte WHITEC,REDC

        ALIGN 256
T1:
        .byte $00,$F0,$00,$F0,$00,$F0,$00,$F0
        .byte $00,$F0,$00,$F0,$00,$F0,$00,$F0
        .byte $00,$0F,$00,$0F,$00,$0F,$00,$0F
        .byte $00,$0F,$00,$0F,$00,$0F,$00,$0F
        .byte $F0,$0F,$00,$00,$00,$00,$00,$00
T2:
        .byte $00,$00,$0F,$0F,$00,$00,$0F,$0F
        .byte $00,$00,$0F,$0F,$00,$00,$0F,$0F
        .byte $00,$00,$F0,$F0,$00,$00,$F0,$F0
        .byte $00,$00,$F0,$F0,$00,$00,$F0,$F0
        .byte $00,$00,$0F,$F0,$00,$00,$00,$00
T3:
        .byte $00,$00,$00,$00,$F0,$F0,$F0,$F0
        .byte $00,$00,$00,$00,$F0,$F0,$F0,$F0
        .byte $00,$00,$00,$00,$00,$00,$00,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00
        .byte $00,$00,$00,$00,$F0,$00,$00,$00
T4:
        .byte $00,$00,$00,$00,$00,$00,$00,$00
        .byte $0F,$0F,$0F,$0F,$0F,$0F,$0F,$0F
        .byte $00,$00,$00,$00,$F0,$F0,$F0,$F0
        .byte $00,$00,$00,$00,$F0,$F0,$F0,$F0
        .byte $00,$00,$00,$00,$00,$F0,$0F,$00
T5:
        .byte $00,$00,$00,$00,$00,$00,$00,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00
        .byte $0F,$0F,$0F,$0F,$0F,$0F,$0F,$0F
        .byte $00,$00,$00,$00,$00,$00,$00,$0F
Parity: .byte 0,16,0,16,0,16,0,16
Board:  .byte $0F,$1F,$0F,$1F,$0F,$1F,$0F,$1F

        ORG $FFFC
        .word Reset
        .word Reset
