; =====================================================================
; Display.asm - MEMBER 1: SCREEN AND MESSAGE DISPLAY
; Computer Architecture (26EEC5303) - Snake game, 32-bit x86 MASM
;
; This file draws the board and frontend messages. It reads backend
; variables only and never changes snake or game state.
; =====================================================================

INCLUDE Irvine32.inc
INCLUDE SnakeDefs.inc
WriteConsoleW PROTO, hConsoleOutput:DWORD, lpBuffer:PTR WORD, nNumberOfCharsToWrite:DWORD, lpNumberOfCharsWritten:PTR DWORD, lpReserved:DWORD ; declares UTF-16 console output
ANIMATE_SPECIALS = 1 ; 1 animates bonus/poison emoji, 0 keeps the first emoji frame

.data
originX DWORD 0                        ; layout block screen column
originY DWORD 0                        ; layout block screen row
consoleInfo CONSOLE_SCREEN_BUFFER_INFO <> ; console window and buffer information
consoleWindow SMALL_RECT <>           ; requested console window rectangle
consoleBufferSize COORD <>            ; requested console buffer size
headSprites BYTE "''", " :", "..", ": " ; head sprites indexed by DIR_UP, DIR_RIGHT, DIR_DOWN and DIR_LEFT
emojiApple WORD 0D83Ch, 0DF4Eh ; red apple surrogate pair
emojiOrange WORD 0D83Ch, 0DF4Ah ; tangerine surrogate pair
emojiLemon WORD 0D83Ch, 0DF4Bh ; lemon surrogate pair for golden food
emojiCherry WORD 0D83Ch, 0DF52h ; cherries surrogate pair for bonus frame zero
emojiBlue WORD 0D83Eh, 0DED0h ; blueberries surrogate pair for bonus frame one
emojiShroom WORD 0D83Ch, 0DF44h ; mushroom surrogate pair for poison frame zero
emojiSkull WORD 0D83Dh, 0DC80h ; skull surrogate pair for poison frame one
emojiWritten DWORD 0 ; receives the UTF-16 unit count written by WriteConsoleW
snakeTheme BYTE THEME_GREEN                 ; selected snake color theme, retained across games
bodyThemeColors DWORD green, lightGreen, blue, cyan, lightRed, yellow, lightGreen, lightCyan, blue, lightMagenta ; positional body colors for all themes
themeOptionLabel BYTE "T - Snake color: ",0    ; main-menu theme label
themeGreenName BYTE "Green",0                 ; Green theme name
themeRainbowName BYTE "Rainbow",0             ; Rainbow theme name
themeBlueName BYTE "Blue",0                   ; Blue theme name
themeOptionClear BYTE "        ",0             ; clears leftover characters after the theme name
hudTextScore BYTE "Score: ",0
hudTextHigh BYTE " High: ",0
hudTextLevel BYTE " Level: ",0
menuTitle BYTE "SNAKE",0
menuHigh BYTE "High Score: ",0
menuEnter BYTE "Press ENTER to play",0
menuEsc BYTE "Press ESC to quit",0
menuControls BYTE "Arrows or WASD = move, P = pause, ESC = back to menu, M = music",0
gameOverText BYTE "GAME OVER",0
gameScoreText BYTE "Score: ",0
gameHighText BYTE "High Score: ",0
gameFoodsText BYTE "Foods eaten: ",0
gameLengthText BYTE "Final length: ",0
gameLevelText BYTE "Level reached: ",0
gamePlayText BYTE "ENTER or R = play again",0
gameMenuText BYTE "ESC = menu",0
newHighText BYTE "NEW HIGH SCORE!",0
pausedText BYTE "PAUSED",0
blankText BYTE "                    ",0
pauseBorderText BYTE "+-------------------+",0
pauseInsideText BYTE "|                   |",0
pauseTitleText BYTE "PAUSED",0
pauseSelectedPrefix BYTE "> ",0
pauseNormalPrefix BYTE "  ",0
pauseResumeText BYTE "Resume",0
pauseRestartText BYTE "Restart",0
pauseQuitText BYTE "Quit to menu",0
difficultyLabel BYTE "Difficulty: ",0       ; menu difficulty label
difficultyEasy BYTE "Easy",0                  ; Easy choice text
difficultyNormal BYTE "Normal",0              ; Normal choice text
difficultyHard BYTE "Hard",0                  ; Hard choice text
difficultySeparator BYTE " / ",0              ; separator between choices
difficultyHint BYTE "   (press 1, 2 or 3)",0 ; menu key hint
obstacleOptionLabel BYTE "Obstacles: ",0        ; obstacle setting label
obstacleOptionOn BYTE "On",0                    ; obstacles enabled text
obstacleOptionOff BYTE "Off",0                  ; obstacles disabled text
obstacleOptionHint BYTE "   (press O)",0       ; obstacle toggle hint
drawnSpecialType BYTE SPECIAL_NONE  ; type currently drawn on the board
drawnSpecialX BYTE 0               ; column of the drawn special item
drawnSpecialY BYTE 0               ; row of the drawn special item
drawnSpecialFrame BYTE 0           ; animation frame currently drawn for the special item

.code

;---------------------------------------------------------------------
GotoLayout PROC
;
; Moves the console cursor to layout-relative coordinates.
; Receives: DL = layout column, DH = layout row
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all caller registers
	movzx eax, dl                      ; EAX holds the layout column
	add eax, originX                   ; add the layout block column origin
	mov dl, al                         ; DL is the absolute screen column
	movzx ebx, dh                      ; EBX holds the layout row
	add ebx, originY                   ; add the layout block row origin
	mov dh, bl                         ; DH is the absolute screen row
	call Gotoxy                        ; move to the absolute cursor position
	popad                              ; restore all caller registers
	ret                                ; GotoLayout preserves all registers
GotoLayout ENDP

;---------------------------------------------------------------------
SetupConsole PROC
;
; Enlarges the console when needed and centers the layout block.
; Receives: nothing
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all caller registers
	INVOKE GetStdHandle, STD_OUTPUT_HANDLE ; get the console output handle
	mov ebx, eax                       ; EBX holds the console output handle
	INVOKE GetConsoleScreenBufferInfo, ebx, ADDR consoleInfo ; read the initial size
	movzx ecx, consoleInfo.srWindow.Right ; ECX starts with the right window edge
	movzx eax, consoleInfo.srWindow.Left ; EAX holds the left window edge
	sub ecx, eax                       ; ECX is Right minus Left
	inc ecx                            ; ECX is the window width
	movzx edx, consoleInfo.srWindow.Bottom ; EDX starts with the bottom window edge
	movzx eax, consoleInfo.srWindow.Top ; EAX holds the top window edge
	sub edx, eax                       ; EDX is Bottom minus Top
	inc edx                            ; EDX is the window height
	cmp ecx, 100                       ; is the window at least 100 columns?
	jb SetupEnlargeConsole             ; no: try to enlarge the console
	cmp edx, 30                        ; is the window at least 30 rows?
	jb SetupEnlargeConsole             ; no: try to enlarge the console
	jmp SetupReadCurrentSize           ; window is already large enough

SetupEnlargeConsole:
	mov consoleBufferSize.X, 100       ; request a 100-column buffer
	mov consoleBufferSize.Y, 30        ; request a 30-row buffer
	INVOKE SetConsoleScreenBufferSize, ebx, consoleBufferSize ; try to enlarge the buffer
	mov consoleWindow.Left, 0          ; keep the enlarged window at column zero
	mov consoleWindow.Top, 0           ; keep the enlarged window at row zero
	mov consoleWindow.Right, 99        ; set the last 100th column
	mov consoleWindow.Bottom, 29       ; set the last 30th row
	INVOKE SetConsoleWindowInfo, ebx, 1, ADDR consoleWindow ; try to enlarge the window

SetupReadCurrentSize:
	INVOKE GetConsoleScreenBufferInfo, ebx, ADDR consoleInfo ; read the current size again
	movzx esi, consoleInfo.srWindow.Right ; ECX starts with the current right edge
	movzx eax, consoleInfo.srWindow.Left ; EAX holds the current left edge
	sub esi, eax                       ; ECX is the current window width
	inc esi                            ; ECX is windowWidth
	movzx edi, consoleInfo.srWindow.Bottom ; EDX starts with the bottom edge
	movzx eax, consoleInfo.srWindow.Top ; EAX holds the top edge
	sub edi, eax                       ; EDX is the window height
	inc edi                            ; EDX is windowHeight
	mov eax, esi                       ; EAX holds windowWidth
	mov consoleBufferSize.X, ax        ; set the buffer width to the window width
	mov eax, edi                       ; EAX holds windowHeight
	mov consoleBufferSize.Y, ax        ; set the buffer height to the window height
	INVOKE SetConsoleScreenBufferSize, ebx, consoleBufferSize ; remove possible scroll bars
	mov eax, esi                       ; EAX holds windowWidth
	sub eax, LAYOUT_W                  ; EAX is the free layout width
	cmp eax, 0                         ; is there enough width for a centered origin?
	jge SetupXCenter                   ; yes: divide the free width
	movzx eax, consoleInfo.srWindow.Left ; no: use the window left edge
	jmp SetupXDone                     ; keep a valid origin
SetupXCenter:
	sar eax, 1                         ; divide free width by two
	movzx ebx, consoleInfo.srWindow.Left ; EBX holds the window left edge
	add eax, ebx                       ; add the window left edge
SetupXDone:
	mov originX, eax                   ; store the centered or clamped X origin
	mov eax, edi                       ; EAX holds windowHeight
	sub eax, LAYOUT_H                  ; EAX is the free layout height
	cmp eax, 0                         ; is there enough height for a centered origin?
	jge SetupYCenter                   ; yes: divide the free height
	movzx eax, consoleInfo.srWindow.Top ; no: use the window top edge
	jmp SetupYDone                     ; keep a valid origin
SetupYCenter:
	sar eax, 1                         ; divide free height by two
	movzx ebx, consoleInfo.srWindow.Top ; EBX holds the window top edge
	add eax, ebx                       ; add the window top edge
SetupYDone:
	mov originY, eax                   ; store the centered or clamped Y origin
	popad                              ; restore all caller registers
	ret                                ; SetupConsole preserves all registers
SetupConsole ENDP

;---------------------------------------------------------------------
BoardToLayout PROC
;
; Converts a board cell position to a layout cursor position.
; Receives: EBX = board column, EAX = board row
; Returns:  DL = OFFSET_X + EBX * CELL_W, DH = EAX + OFFSET_Y
;---------------------------------------------------------------------
	push eax                           ; preserve the board row value
	push ebx                           ; preserve the board column value
	push ecx                           ; preserve ECX around the coordinate calculation
	mov ecx, ebx                       ; ECX holds the board column
	imul ecx, CELL_W                   ; ECX is the board-column display width
	add ecx, OFFSET_X                  ; ECX is the layout column
	mov dl, cl                         ; DL receives the layout column
	mov dh, al                         ; DH receives the board row
	add dh, OFFSET_Y                   ; DH receives the layout row
	pop ecx                            ; restore ECX
	pop ebx                            ; restore EBX
	pop eax                            ; restore EAX
	ret                                ; BoardToLayout preserves every non-return register
BoardToLayout ENDP

;---------------------------------------------------------------------
GetAnimFrame PROC PRIVATE
;
; Returns the 1-bit animation frame for a millisecond period.
; Receives: ECX = animation period in milliseconds
; Returns:  EAX = (GetMseconds / ECX) AND 1
;---------------------------------------------------------------------
	pushad                             ; preserve every register except EAX's return value
	call GetMseconds                   ; EAX holds milliseconds since the system started
	mov ecx, [esp + 24]                ; ECX holds the animation period saved by PUSHAD
	cmp ecx, 0                         ; is the animation period zero?
	je GetAnimFrameZero                ; yes: return frame zero without dividing
	xor edx, edx                       ; clear the upper division value
	div ecx                            ; EAX is elapsed time divided by the period
	and eax, 1                         ; keep only the slow or fast pulse frame
	mov [esp + 28], eax                ; store the frame result in saved EAX
	jmp GetAnimFrameDone               ; restore registers with the computed frame
GetAnimFrameZero:
	mov DWORD PTR [esp + 28], 0         ; store frame zero in the saved EAX slot
GetAnimFrameDone:
	popad                              ; restore all other registers and return EAX
	ret                                ; GetAnimFrame returns only EAX
GetAnimFrame ENDP

;---------------------------------------------------------------------
DrawEmoji PROC PRIVATE
;
; Prints one UTF-16 emoji surrogate pair at a board cell.
; Receives: EBX = board column, EAX = board row, ESI = emoji pair address
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all caller registers and arguments
	mov eax, [esp + 28]                ; EAX holds the original board row
	mov ebx, [esp + 16]                ; EBX holds the original board column
	call BoardToLayout                 ; convert the board cell to layout coordinates
	call GotoLayout                    ; move to the emoji cell
	mov eax, white + (black * 16)      ; restore white text on a black background
	call SetTextColor                  ; apply the standard emoji text attribute
	INVOKE GetStdHandle, STD_OUTPUT_HANDLE ; get the console output handle
	mov ebx, eax                       ; EBX keeps the output handle for WriteConsoleW
	mov esi, [esp + 4]                 ; ESI holds the original emoji pair address
	INVOKE WriteConsoleW, ebx, esi, 2, ADDR emojiWritten, 0 ; write both UTF-16 code units
	popad                              ; restore every caller register
	ret                                ; return without changing registers
DrawEmoji ENDP

;---------------------------------------------------------------------
DrawBorder PROC USES eax ebx ecx edx
;
; Draws the gray rectangular wall around the playable board.
; Receives: nothing
; Returns:  nothing
;---------------------------------------------------------------------
	mov eax, black + (lightBlue * 16)  ; black spaces on a light blue background
	call SetTextColor                  ; set wall color
	mov ecx, BORDER_W                  ; number of top and bottom wall columns
	mov ebx, BORDER_X                  ; EBX starts at the left wall column
DrawTopLoop:
	mov dl, bl                         ; DL is the horizontal screen column
	mov dh, OFFSET_Y - 1               ; DH is the top wall row
	call GotoLayout                        ; move to this wall cell
	mov al, ' '                        ; AL is a wall cell space
	call WriteChar                     ; print one colored wall cell
	inc ebx                            ; move to the next column
	loop DrawTopLoop                   ; repeat for every top column

	mov ecx, BORDER_W                  ; number of bottom wall columns
	mov ebx, BORDER_X                  ; EBX starts at the left bottom wall column
DrawBottomLoop:
	mov dl, bl                         ; DL is the bottom screen column
	mov dh, OFFSET_Y + BOARD_HEIGHT    ; DH is the bottom wall row
	call GotoLayout                        ; move to the bottom cell
	mov al, ' '                        ; AL is a wall cell space
	call WriteChar                     ; print one colored wall cell
	inc ebx                            ; move to the next bottom column
	loop DrawBottomLoop                ; repeat for every bottom column

	mov ecx, BOARD_HEIGHT              ; number of left and right wall rows
	mov ebx, 0                         ; EBX will hold the board row offset
DrawSidesLoop:
	mov dl, BORDER_X                   ; left wall starts at the first border column
	mov dh, OFFSET_Y                   ; DH starts at the first board row
	add dh, bl                         ; DH is this wall row
	call GotoLayout                    ; move to the first left wall column
	mov al, ' '                        ; AL is a wall cell space
	call WriteChar                     ; print the first left wall column
	inc dl                             ; move to the second left wall column
	call GotoLayout                    ; move to the second left wall column
	mov al, ' '                        ; AL is a wall cell space
	call WriteChar                     ; print the second left wall column

	mov dl, OFFSET_X + BOARD_WIDTH * CELL_W ; right wall starts at this layout column
	call GotoLayout                    ; move to the first right wall column
	mov al, ' '                        ; AL is a wall cell space
	call WriteChar                     ; print the first right wall column
	inc dl                             ; move to the second right wall column
	call GotoLayout                    ; move to the second right wall column
	mov al, ' '                        ; AL is a wall cell space
	call WriteChar                     ; print the second right wall column
	inc ebx                            ; move to the next wall row
	loop DrawSidesLoop                 ; repeat for every board row

	mov eax, white + (black * 16)      ; restore the normal text color
	call SetTextColor                  ; apply white on black
	ret                                ; USES restores all saved registers
DrawBorder ENDP

;---------------------------------------------------------------------
DrawHUD PROC USES eax edx ecx esi
;
; Prints the score, high score and level on the top HUD row.
; Receives: nothing
; Returns:  nothing
;---------------------------------------------------------------------
	mov dl, BORDER_X                   ; start the HUD at the board's left edge
	mov dh, HUD_ROW                    ; draw on the HUD row
	call GotoLayout                        ; move to the HUD position

	mov eax, yellow + (black * 16)     ; yellow text on a black background
	call SetTextColor                  ; set HUD color
	mov edx, OFFSET hudTextScore       ; EDX points to the Score label
	call WriteString                   ; print Score
	mov eax, score                     ; EAX holds the current score
	call WriteDec                      ; print the score number

	mov edx, OFFSET hudTextHigh        ; EDX points to the High label
	call WriteString                   ; print High
	mov eax, highScore                 ; EAX holds the saved high score
	call WriteDec                      ; print the high score

	mov edx, OFFSET hudTextLevel       ; EDX points to the Level label
	call WriteString                   ; print Level
	mov eax, gameLevel                 ; EAX holds the current level
	call WriteDec                      ; print the level number

	mov ecx, 35                        ; enough trailing spaces to erase a longer HUD
EraseHudLoop:
	mov al, ' '                        ; AL is an erased character
	call WriteChar                     ; erase one old character
	loop EraseHudLoop                  ; repeat for the trailing erase width

	mov eax, white + (black * 16)      ; restore white on black
	call SetTextColor                  ; apply normal console color
	ret                                ; USES restores all saved registers
DrawHUD ENDP

;---------------------------------------------------------------------
DrawBodyCell PROC PRIVATE
;
; Draws one striped body cell based on its board coordinates.
; Receives: EBX = board column, EAX = board row
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all registers used by drawing calls
	call BoardToLayout                 ; convert EBX/EAX to DL/DH layout coordinates
	pushad                             ; preserve coordinates across the Irvine call
	call GotoLayout                    ; move to this body cell
	popad                              ; restore board coordinates and screen position
	mov ecx, eax                       ; ECX holds the row for the palette index
	add ecx, ebx                       ; ECX is column plus row
	cmp snakeTheme, THEME_RAINBOW      ; is the Rainbow theme selected?
	je DrawBodyCellRainbow             ; yes: use six positional colors
	mov esi, ecx                       ; ESI holds the coordinate sum
	and esi, 1                         ; ESI is the stripe parity
	cmp snakeTheme, THEME_BLUE         ; is the Blue theme selected?
	je DrawBodyCellBlue                ; yes: use blue and cyan stripes
	mov eax, bodyThemeColors[esi * 4]  ; EAX holds the Green stripe color
	jmp DrawBodyCellColorSet           ; apply the selected stripe color
DrawBodyCellBlue:
	add esi, 2                         ; select the Blue palette entries
	mov eax, bodyThemeColors[esi * 4]  ; EAX holds the Blue stripe color
	jmp DrawBodyCellColorSet           ; apply the selected stripe color
DrawBodyCellRainbow:
	mov eax, ecx                       ; EAX holds the coordinate sum
	xor edx, edx                       ; clear the dividend high half
	mov esi, 6                         ; six colors make up the Rainbow palette
	div esi                            ; EDX is (x + y) modulo six
	add edx, 4                         ; select the Rainbow palette entries
	mov eax, bodyThemeColors[edx * 4]  ; EAX holds the Rainbow cell color
DrawBodyCellColorSet:
	shl eax, 4                         ; move the selected color into background bits
	add eax, black                     ; keep the body text black
	call SetTextColor                  ; apply the body stripe color
	mov al, ' '                        ; AL is the first solid body column
	call WriteChar                     ; draw the first colored body column
	mov al, ' '                        ; AL is the second solid body column
	call WriteChar                     ; draw the second colored body column
	mov eax, white + (black * 16)      ; restore white on black
	call SetTextColor                  ; apply normal console color
	popad                              ; restore every caller register
	ret                                ; return without changing registers
DrawBodyCell ENDP

;---------------------------------------------------------------------
DrawHeadCell PROC PRIVATE
;
; Draws the snake head at its board coordinates.
; Receives: EBX = board column, EAX = board row
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all registers used by drawing calls
	call BoardToLayout                 ; convert EBX/EAX to DL/DH layout coordinates
	pushad                             ; preserve coordinates across the Irvine call
	call GotoLayout                    ; move to the head cell
	popad                              ; restore board coordinates and screen position
	mov eax, black + (yellow * 16)     ; black head character on yellow background
	cmp snakeTheme, THEME_RAINBOW      ; is the Rainbow theme selected?
	jne DrawHeadCellColorSet           ; no: retain the yellow head background
	mov eax, black + (white * 16)      ; Rainbow uses a white head background
DrawHeadCellColorSet:
	call SetTextColor                  ; apply head color
	mov esi, currentDir                ; ESI holds the current direction
	cmp esi, DIR_LEFT                  ; is the direction within the sprite table?
	jbe DrawHeadDirectionValid         ; yes: use the current direction
	mov esi, DIR_RIGHT                 ; invalid direction falls back to right
DrawHeadDirectionValid:
	imul esi, 2                        ; ESI is the first character offset
	mov al, headSprites[esi]           ; AL holds the first character for this direction
	call WriteChar                     ; draw the first direction character
	inc esi                            ; ESI points to the second sprite character
	mov al, headSprites[esi]           ; AL holds the second character for this direction
	call WriteChar                     ; draw the second direction character
	mov eax, white + (black * 16)      ; restore white on black
	call SetTextColor                  ; apply normal console color
	popad                              ; restore every caller register
	ret                                ; return without changing registers
DrawHeadCell ENDP

;---------------------------------------------------------------------
DrawSnake PROC USES eax ebx ecx edx esi
;
; Draws body segments and then draws the snake head last.
; Receives: nothing
; Returns:  nothing
;---------------------------------------------------------------------
	mov ecx, snakeLength               ; ECX is the number of segments
	cmp ecx, 0                         ; is the snake empty?
	je DrawSnakeDone                    ; yes: draw nothing

	mov esi, ecx                       ; ESI starts one past the head index count
	dec esi                            ; ESI is the last segment index
	cmp ecx, 1                         ; does only the head exist?
	je DrawSnakeHead                    ; yes: skip body drawing

	DrawBodyLoop:
	cmp esi, 0                         ; have we reached index zero?
	je DrawSnakeHead                    ; index zero is the head, draw it next
	movzx ebx, snakeX[esi]             ; EBX holds this segment column
	movzx eax, snakeY[esi]             ; EAX holds this segment row
	call DrawBodyCell                  ; draw a striped body cell at these coordinates
	dec esi                            ; move to the previous segment index
	jmp DrawBodyLoop                   ; continue down to segment one

DrawSnakeHead:
	movzx ebx, snakeX[0]               ; EBX holds the head column
	movzx eax, snakeY[0]               ; EAX holds the head row
	call DrawHeadCell                  ; draw the head after the body

	mov eax, white + (black * 16)      ; restore normal console color
	call SetTextColor                  ; apply white on black
DrawSnakeDone:
	ret                                ; USES restores all saved registers
DrawSnake ENDP

;---------------------------------------------------------------------
FlashSnake PROC USES eax ebx ecx edx esi edi
;
; Flashes every snake segment red three times before game over.
; Receives: nothing
; Returns:  nothing (all used registers are preserved)
;---------------------------------------------------------------------
	mov edi, 3                         ; EDI counts the three flash cycles
FlashSnakeCycle:
	xor esi, esi                       ; ESI starts at the head segment index
FlashSnakeRedLoop:
	cmp esi, snakeLength               ; have all snake segments been drawn?
	jae FlashSnakeRedDone              ; yes: hold the red phase
	movzx ebx, snakeX[esi]             ; EBX holds this segment column
	movzx eax, snakeY[esi]             ; EAX holds this segment row
	call BoardToLayout                 ; convert the board position to layout coordinates
	pushad                             ; preserve segment index and cursor coordinates
	call GotoLayout                    ; move to this segment
	popad                              ; restore segment index and coordinates
	cmp esi, 0                         ; is this the head segment?
	jne FlashSnakeBody                 ; no: draw two red spaces
	mov eax, white + (red * 16)        ; head characters are white on red
	pushad                             ; preserve segment index and coordinates
	call SetTextColor                  ; apply the head flash color
	popad                              ; restore segment index and coordinates
	mov al, 'X'                        ; AL is the first head flash character
	pushad                             ; preserve segment index and coordinates
	call WriteChar                     ; draw the first X
	popad                              ; restore segment index and coordinates
	mov al, 'X'                        ; AL is the second head flash character
	pushad                             ; preserve segment index and coordinates
	call WriteChar                     ; draw the second X
	popad                              ; restore segment index and coordinates
	jmp FlashSnakeNextSegment          ; continue with the next segment
FlashSnakeBody:
	mov eax, black + (red * 16)        ; body spaces are black on red
	pushad                             ; preserve segment index and coordinates
	call SetTextColor                  ; apply the body flash color
	popad                              ; restore segment index and coordinates
	mov al, ' '                        ; AL is the first body flash space
	pushad                             ; preserve segment index and coordinates
	call WriteChar                     ; draw the first red space
	popad                              ; restore segment index and coordinates
	mov al, ' '                        ; AL is the second body flash space
	pushad                             ; preserve segment index and coordinates
	call WriteChar                     ; draw the second red space
	popad                              ; restore segment index and coordinates
FlashSnakeNextSegment:
	inc esi                            ; advance to the next snake segment
	jmp FlashSnakeRedLoop              ; draw the next segment red
FlashSnakeRedDone:
	mov eax, 120                       ; Delay receives 120 milliseconds
	pushad                             ; preserve the flash counter
	call Delay                         ; hold the red phase
	popad                              ; restore the flash counter
	call DrawSnake                     ; restore the selected theme and head sprite
	mov eax, 120                       ; Delay receives 120 milliseconds
	pushad                             ; preserve the flash counter
	call Delay                         ; hold the normal phase
	popad                              ; restore the flash counter
	dec edi                            ; finish one red and normal phase pair
	jnz FlashSnakeCycle                ; repeat until three flashes complete
	mov eax, white + (black * 16)      ; restore the normal console color
	pushad                             ; preserve all procedure registers
	call SetTextColor                  ; apply white on black
	popad                              ; restore all procedure registers
	call ParkCursor                    ; keep the cursor below the board
	ret                                ; USES restores all used registers
FlashSnake ENDP

;---------------------------------------------------------------------
DrawFood PROC USES eax ebx ecx edx esi edi
;
; Draws a static fruit sprite at the backend food position.
; Receives: nothing
; Returns:  nothing
;---------------------------------------------------------------------
	movzx ebx, foodX                   ; EBX holds the food column
	movzx eax, foodY                   ; EAX holds the food row
	cmp foodType, FOOD_GOLDEN          ; is this golden food?
	je DrawGoldenFood                  ; yes: use the lemon emoji
	mov ecx, ebx                       ; ECX holds the food column
	add ecx, eax                       ; ECX is column plus row
	test ecx, 1                        ; is this an even or odd cell?
	jnz DrawOrangeFood                 ; odd cells use the tangerine emoji
	mov esi, OFFSET emojiApple         ; ESI points to the apple emoji pair
	jmp DrawFoodEmoji                  ; draw the selected food emoji
DrawOrangeFood:
	mov esi, OFFSET emojiOrange        ; ESI points to the tangerine emoji pair
	jmp DrawFoodEmoji                  ; draw the selected food emoji
DrawGoldenFood:
	mov esi, OFFSET emojiLemon         ; ESI points to the lemon emoji pair
DrawFoodEmoji:
	call DrawEmoji                     ; print the selected UTF-16 food emoji
	ret                                ; USES restores all saved registers
DrawFood ENDP

;---------------------------------------------------------------------
DrawSpecial PROC
;
; Draws, blinks or erases the active bonus or poison item.
; Receives: nothing
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all registers used for drawing
	mov edi, 0                         ; assume there is no visible special item
	cmp specialType, SPECIAL_NONE     ; is a special item active?
	je DrawSpecialCheckOld            ; no: erase a previously drawn item if needed
	mov edi, 1                         ; the item should be visible by default
	cmp specialTimeLeft, 2000         ; should the item blink during its final seconds?
	jae DrawSpecialCheckOld           ; no: keep drawing it steadily
	mov eax, specialTimeLeft           ; EAX holds the remaining lifetime
	xor edx, edx                       ; clear the upper half before division
	mov ecx, 250                       ; check alternating 250 ms intervals
	div ecx                            ; EAX is the current blink interval
	test eax, 1                        ; is this an odd blink interval?
	jz DrawSpecialCheckOld            ; even intervals remain visible
	mov edi, 0                         ; skip drawing during odd intervals
DrawSpecialCheckOld:
	cmp drawnSpecialType, SPECIAL_NONE ; was a special item previously drawn?
	je DrawSpecialMaybeDraw           ; no: there is nothing to erase
	cmp edi, 0                         ; should the current special be hidden?
	je EraseDrawnSpecial              ; yes: clear the previous item
	mov al, drawnSpecialType           ; AL holds the previous item type
	cmp al, specialType                ; did the item type change?
	jne EraseDrawnSpecial             ; yes: clear the previous item
	mov al, drawnSpecialX              ; AL holds the previous item column
	cmp al, specialX                   ; did the item move horizontally?
	jne EraseDrawnSpecial             ; yes: clear the previous item
	mov al, drawnSpecialY              ; AL holds the previous item row
	cmp al, specialY                   ; did the item move vertically?
	jne EraseDrawnSpecial             ; yes: clear the previous item
	jmp DrawSpecialMaybeDraw          ; same visible item can be redrawn in place
EraseDrawnSpecial:
	mov eax, white + (black * 16)      ; erase the old item on black
	pushad                             ; preserve visibility state while setting color
	call SetTextColor                  ; apply the erase color
	popad                              ; restore drawing and visibility state
	pushad                             ; protect state around cursor and character calls
	movzx ebx, drawnSpecialX           ; EBX holds the old item column
	movzx eax, drawnSpecialY           ; EAX holds the old item row
	call BoardToLayout                 ; convert the old item to layout coordinates
	call GotoLayout                    ; move to the old item cell
	mov al, ' '                        ; clear the first old-special column
	call WriteChar                     ; erase the first old item column
	mov al, ' '                        ; clear the second old-special column
	call WriteChar                     ; erase the second old item column
	popad                              ; restore drawing and visibility state
	mov drawnSpecialType, SPECIAL_NONE ; remember that no item is drawn
DrawSpecialMaybeDraw:
	cmp edi, 0                         ; should the current item be hidden?
	je DrawSpecialDone                ; yes: finish after erasing any previous item
	IF ANIMATE_SPECIALS ; include the animated frame selection when enabled
	mov ecx, 500                       ; both special emoji frames alternate every 500 ms
	call GetAnimFrame                  ; EAX = 0 or 1 for the current animation frame
ELSE ; use the static first emoji frame when animation is disabled
	xor eax, eax                       ; EAX selects frame zero
ENDIF ; finish the animation selection conditional
	mov ecx, eax                       ; ECX keeps the frame through sprite selection
	mov ebp, eax                       ; EBP preserves the frame across DrawEmoji arguments
	cmp drawnSpecialType, SPECIAL_NONE ; is a special emoji already on screen?
	je DrawSpecialChooseEmoji          ; no: draw the first visible frame
	cmp drawnSpecialFrame, cl           ; is the current frame already drawn?
	je DrawSpecialDone                 ; yes: avoid rewriting the emoji
DrawSpecialChooseEmoji:
	cmp specialType, SPECIAL_BONUS    ; is this a bonus item?
	jne DrawPoisonEmoji               ; no: use the poison emoji pair
	cmp ecx, 0                         ; should cherries be shown?
	jne DrawBonusFrameOne              ; no: show the blueberries
	mov esi, OFFSET emojiCherry        ; ESI points to cherries for bonus frame zero
	jmp DrawSpecialEmoji               ; draw the selected bonus emoji
DrawBonusFrameOne:
	mov esi, OFFSET emojiBlue          ; ESI points to blueberries for bonus frame one
	jmp DrawSpecialEmoji               ; draw the selected bonus emoji
DrawPoisonEmoji:
	cmp ecx, 0                         ; should the mushroom frame be shown?
	jne DrawPoisonFrameOne             ; no: show the skull frame
	mov esi, OFFSET emojiShroom        ; ESI points to the mushroom emoji pair
	jmp DrawSpecialEmoji               ; draw the selected poison emoji
DrawPoisonFrameOne:
	mov esi, OFFSET emojiSkull         ; ESI points to the skull emoji pair
DrawSpecialEmoji:
	movzx ebx, specialX                ; EBX holds the current item column
	movzx eax, specialY                ; EAX holds the current item row
	call DrawEmoji                     ; print the selected UTF-16 special emoji
	mov eax, ebp                       ; EAX holds the frame drawn by DrawEmoji
	mov drawnSpecialFrame, al          ; remember the frame now shown
	mov al, specialType                ; remember the visible item type
	mov drawnSpecialType, al           ; save the type currently drawn
	mov al, specialX                   ; remember the visible item column
	mov drawnSpecialX, al              ; save the drawn column
	mov al, specialY                   ; remember the visible item row
	mov drawnSpecialY, al              ; save the drawn row
DrawSpecialDone:
	mov eax, white + (black * 16)      ; restore the normal console color
	call SetTextColor                  ; apply white on black
	call ParkCursor                    ; keep the cursor below the board
	popad                              ; restore all caller registers
	ret                                ; return without changing registers
DrawSpecial ENDP

;---------------------------------------------------------------------
DrawObstacles PROC
;
; Draws every fixed obstacle as a light-gray background cell.
; Receives: nothing
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all registers used for drawing
	mov eax, black + (lightGray * 16)  ; black text on a light-gray background
	call SetTextColor                  ; apply the obstacle color
	mov esi, 0                         ; ESI starts at obstacle zero
DrawObstaclesLoop:
	cmp esi, obstacleCount             ; have all active obstacles been drawn?
	jae DrawObstaclesDone              ; yes: restore the normal color
	pushad                             ; protect the obstacle index across Gotoxy
	movzx ebx, obstacleX[esi]          ; EBX holds this obstacle's board column
	movzx eax, obstacleY[esi]          ; EAX holds this obstacle's board row
	call BoardToLayout                 ; convert the obstacle to layout coordinates
	call GotoLayout                    ; move the cursor to this obstacle
	popad                              ; restore the obstacle index and color
	pushad                             ; preserve the loop registers across WriteChar
	mov al, ' '                        ; obstacles are drawn as spaces
	call WriteChar                     ; draw the first gray obstacle column
	mov al, ' '                        ; AL is the second gray obstacle column
	call WriteChar                     ; draw the second gray obstacle column
	popad                              ; restore the obstacle index
	inc esi                            ; move to the next obstacle
	jmp DrawObstaclesLoop              ; draw the next obstacle
DrawObstaclesDone:
	mov eax, white + (black * 16)      ; restore the normal console color
	call SetTextColor                  ; apply white on black
	popad                              ; restore all caller registers
	ret                                ; return without changing registers
DrawObstacles ENDP

;---------------------------------------------------------------------
DrawAll PROC
;
; Clears and draws the complete game screen once at game start.
; Receives: nothing
; Returns:  nothing
;---------------------------------------------------------------------
	pushad                             ; save every register used by drawing calls
	call Clrscr                        ; clear the complete console
	call DrawBorder                    ; draw the board border
	call DrawObstacles                 ; draw fixed obstacles inside the board
	mov drawnSpecialType, SPECIAL_NONE ; redraw the item after the screen clear
	call DrawSpecial                   ; draw the current special item
	call DrawHUD                       ; draw the score information
	call DrawSnake                     ; draw every snake segment
	call DrawFood                      ; draw the food
	call ParkCursor                    ; keep the cursor off the board
	popad                              ; restore every register
	ret                                ; DrawAll keeps all registers unchanged
DrawAll ENDP

;---------------------------------------------------------------------
DrawCountdown PROC
;
; Draws or erases one countdown digit above the board.
; Receives: EAX = 3, 2, 1, or 0 to erase
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all registers, including the digit
	mov eax, [esp + 28]                ; recover the caller's digit from PUSHAD
	mov dl, OFFSET_X + BOARD_WIDTH - 1 ; place the digit over the board center
	mov dh, OFFSET_Y - 2               ; place the digit in the empty row above the top wall
	call GotoLayout                        ; move to the countdown position
	mov eax, [esp + 28]                ; recover the digit after Gotoxy
	cmp eax, 0                         ; should the countdown digit be erased?
	je EraseCountdownDigit             ; yes: draw a normal space
	mov eax, lightRed + (black * 16)   ; countdown digits are light red on black
	call SetTextColor                  ; apply the digit color
	mov eax, [esp + 28]                ; reload the caller's digit after SetTextColor
	call WriteDec                      ; print the countdown digit
	jmp CountdownDigitDone             ; finish with standard color and cursor
EraseCountdownDigit:
	mov eax, white + (black * 16)      ; erased digit uses normal white on black
	call SetTextColor                  ; apply the normal color
	mov al, ' '                        ; use a space to clear the digit
	call WriteChar                     ; erase the countdown digit
CountdownDigitDone:
	mov eax, white + (black * 16)      ; restore the standard console color
	call SetTextColor                  ; apply white on black
	call ParkCursor                    ; keep the cursor below the board
	popad                              ; restore every caller register
	ret                                ; return without changing registers
DrawCountdown ENDP

;---------------------------------------------------------------------
DrawFrame PROC USES eax ebx ecx edx esi edi
;
; Incrementally redraws the tail, body segment 1 and the head.
; Receives: EAX = any GameTick result
; Returns:  nothing
;---------------------------------------------------------------------
	push eax                           ; save the tick result from the caller
	call DrawSpecial                   ; refresh or erase the special item first

	cmp tailErased, 1                  ; did the tail leave a cell?
	jne SkipTailErase                   ; no: the snake grew or length did not move
	movzx ebx, lastTailX               ; EBX holds the erased tail column
	movzx eax, lastTailY               ; EAX holds the erased tail row
	call BoardToLayout                 ; convert the tail to layout coordinates
	call GotoLayout                    ; move to the old tail cell
	mov eax, white + (black * 16)      ; use normal color for a space
	call SetTextColor                  ; set normal color
	mov al, ' '                        ; AL is the first erase character
	call WriteChar                     ; erase the first tail column
	mov al, ' '                        ; AL is the second erase character
	call WriteChar                     ; erase the second tail column
SkipTailErase:

	mov ecx, snakeLength               ; ECX holds the number of segments
	cmp ecx, 2                         ; is there a segment 1 to draw?
	jb DrawFrameHead                    ; fewer than two segments: head only

	movzx ebx, snakeX[1]               ; EBX holds segment 1 column
	movzx eax, snakeY[1]               ; EAX holds segment 1 row
	call DrawBodyCell                  ; draw the striped body cell

DrawFrameHead:
	movzx ebx, snakeX[0]               ; EBX holds head column
	movzx eax, snakeY[0]               ; EAX holds head row
	call DrawHeadCell                  ; draw the head after the body

	pop eax                            ; restore the saved tick result
	push eax                           ; keep the tick result during the HUD checks
	cmp eax, TICK_ATE                  ; did the snake eat this frame?
	jne CheckFrameSpecialResult        ; no: check for a special-item result
	call DrawFood                      ; draw the moved or new food
	call DrawHUD                       ; update score, high score and level
	jmp SkipFrameFood                  ; finish after normal-food updates
CheckFrameSpecialResult:
	cmp eax, TICK_BONUS                ; did the snake collect a bonus?
	je DrawFrameSpecialHUD             ; yes: update the score display
	cmp eax, TICK_POISON               ; did the snake collect poison?
	jne SkipFrameFood                  ; no: no food or score display changes
DrawFrameSpecialHUD:
	call DrawFood                      ; repaint normal food after the special is collected
	call DrawHUD                       ; update score, high score and level
SkipFrameFood:

	pop eax                            ; restore EAX to the caller tick result
	mov eax, white + (black * 16)      ; restore normal console color
	call SetTextColor                  ; apply white on black
	call ParkCursor                    ; keep the cursor off the board
	ret                                ; USES restores all saved registers
DrawFrame ENDP

;---------------------------------------------------------------------
DrawMenu PROC
;
; Clears the console and draws the title and menu choices.
; Receives: nothing
; Returns:  nothing
;---------------------------------------------------------------------
	pushad                             ; save every register used by drawing calls
	call Clrscr                        ; clear the old screen
	mov dl, 10                         ; set a centered menu column
	mov dh, 5                          ; set a top menu row
	call GotoLayout                        ; move to the title position
	mov eax, yellow + (black * 16)     ; yellow title text
	call SetTextColor                  ; set title color
	mov edx, OFFSET menuTitle          ; EDX points to SNAKE
	call WriteString                   ; print the title

	mov dl, 10                         ; set the menu content column
	mov dh, 7                          ; set the first menu content row
	call GotoLayout                        ; move to the high score line
	mov eax, white + (black * 16)      ; white text on black
	call SetTextColor                  ; set menu text color
	mov edx, OFFSET menuHigh           ; EDX points to the high score label
	call WriteString                   ; print the label
	mov eax, highScore                 ; EAX holds the high score
	call WriteDec                      ; print the high score

	mov dl, 10                         ; set the menu content column
	mov dh, 9                          ; set the ENTER row
	call GotoLayout                        ; move to the ENTER line
	mov edx, OFFSET menuEnter          ; EDX points to the ENTER text
	call WriteString                   ; print ENTER to play

	mov dl, 10                         ; set the menu content column
	mov dh, 10                         ; set the ESC row
	call GotoLayout                        ; move to the ESC line
	mov edx, OFFSET menuEsc            ; EDX points to the ESC text
	call WriteString                   ; print ESC to quit

	mov dl, 10                         ; set the hint column
	mov dh, 12                         ; set the controls hint row
	call GotoLayout                        ; move to the controls hint
	mov edx, OFFSET menuControls       ; EDX points to the controls text
	call WriteString                   ; print the controls hint
	call DrawDifficulty                ; show the current difficulty choice
	call DrawObstacleOption            ; show the current obstacle setting
	call DrawThemeOption               ; show the current snake color theme

	mov eax, white + (black * 16)      ; restore white on black
	call SetTextColor                  ; apply normal color
	call ParkCursor                    ; park the cursor below the board
	popad                              ; restore every register
	ret                                ; DrawMenu keeps all registers unchanged
DrawMenu ENDP

;---------------------------------------------------------------------
DrawDifficulty PROC
;
; Prints the available difficulties and highlights the current choice.
; Receives: nothing
; Returns:  nothing
;---------------------------------------------------------------------
	pushad                             ; preserve all registers used by drawing
	mov dl, 10                         ; start the difficulty line at column ten
	mov dh, 11                         ; print on menu row eleven
	call GotoLayout                        ; move to the difficulty line
	mov eax, white + (black * 16)      ; start in the normal menu text color
	call SetTextColor                  ; apply white on black
	mov edx, OFFSET difficultyLabel    ; EDX points to the line label
	call WriteString                   ; print Difficulty

	cmp difficulty, DIFF_EASY          ; is Easy the selected choice?
	jne DrawEasyNormal                 ; no: use normal color
	mov eax, yellow + (black * 16)     ; yellow highlights the selected choice
	call SetTextColor                  ; apply highlight color
	jmp DrawEasyText                   ; print the selected Easy text
DrawEasyNormal:
	mov eax, white + (black * 16)      ; white marks an unselected choice
	call SetTextColor                  ; apply normal text color
DrawEasyText:
	mov edx, OFFSET difficultyEasy     ; EDX points to Easy
	call WriteString                   ; print Easy
	mov eax, white + (black * 16)      ; separators use the normal text color
	call SetTextColor                  ; apply normal text color
	mov edx, OFFSET difficultySeparator ; EDX points to the separator
	call WriteString                   ; print the first separator

	cmp difficulty, DIFF_NORMAL        ; is Normal the selected choice?
	jne DrawNormalNormal               ; no: use normal color
	mov eax, yellow + (black * 16)     ; yellow highlights the selected choice
	call SetTextColor                  ; apply highlight color
	jmp DrawNormalText                 ; print the selected Normal text
DrawNormalNormal:
	mov eax, white + (black * 16)      ; white marks an unselected choice
	call SetTextColor                  ; apply normal text color
DrawNormalText:
	mov edx, OFFSET difficultyNormal   ; EDX points to Normal
	call WriteString                   ; print Normal
	mov eax, white + (black * 16)      ; separators use the normal text color
	call SetTextColor                  ; apply normal text color
	mov edx, OFFSET difficultySeparator ; EDX points to the separator
	call WriteString                   ; print the second separator

	cmp difficulty, DIFF_HARD          ; is Hard the selected choice?
	jne DrawHardNormal                 ; no: use normal color
	mov eax, yellow + (black * 16)     ; yellow highlights the selected choice
	call SetTextColor                  ; apply highlight color
	jmp DrawHardText                   ; print the selected Hard text
DrawHardNormal:
	mov eax, white + (black * 16)      ; white marks an unselected choice
	call SetTextColor                  ; apply normal text color
DrawHardText:
	mov edx, OFFSET difficultyHard     ; EDX points to Hard
	call WriteString                   ; print Hard
	mov eax, white + (black * 16)      ; the hint uses the normal text color
	call SetTextColor                  ; apply normal text color
	mov edx, OFFSET difficultyHint     ; EDX points to the selection hint
	call WriteString                   ; print the number-key hint
	mov eax, white + (black * 16)      ; restore white on black
	call SetTextColor                  ; apply normal console color
	popad                              ; restore all registers
	ret                                ; DrawDifficulty changes no registers
DrawDifficulty ENDP

;---------------------------------------------------------------------
DrawObstacleOption PROC
;
; Prints the obstacle setting and highlights the current choice.
; Receives: nothing
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all registers used for drawing
	mov dl, 10                         ; start the option line at column ten
	mov dh, 13                         ; print on menu row thirteen
	call GotoLayout                        ; move to the obstacle option line
	mov eax, white + (black * 16)      ; use normal color for the label
	call SetTextColor                  ; apply white on black
	mov edx, OFFSET obstacleOptionLabel ; EDX points to the label
	call WriteString                   ; print Obstacles

	cmp obstaclesOn, 1                 ; are obstacles enabled?
	jne DrawObstaclesOnNormal          ; no: show On in white
	mov eax, yellow + (black * 16)     ; highlight the selected On choice
	call SetTextColor                  ; apply yellow on black
	jmp DrawObstaclesOnText            ; print the selected choice
DrawObstaclesOnNormal:
	mov eax, white + (black * 16)      ; unselected choice uses white
	call SetTextColor                  ; apply white on black
DrawObstaclesOnText:
	mov edx, OFFSET obstacleOptionOn   ; EDX points to On
	call WriteString                   ; print On
	mov eax, white + (black * 16)      ; separator uses normal color
	call SetTextColor                  ; apply white on black
	mov edx, OFFSET difficultySeparator ; EDX points to the separator
	call WriteString                   ; print the separator

	cmp obstaclesOn, 0                 ; are obstacles disabled?
	jne DrawObstaclesOffNormal         ; no: show Off in white
	mov eax, yellow + (black * 16)     ; highlight the selected Off choice
	call SetTextColor                  ; apply yellow on black
	jmp DrawObstaclesOffText           ; print the selected choice
DrawObstaclesOffNormal:
	mov eax, white + (black * 16)      ; unselected choice uses white
	call SetTextColor                  ; apply white on black
DrawObstaclesOffText:
	mov edx, OFFSET obstacleOptionOff  ; EDX points to Off
	call WriteString                   ; print Off
	mov eax, white + (black * 16)      ; hint uses normal color
	call SetTextColor                  ; apply white on black
	mov edx, OFFSET obstacleOptionHint ; EDX points to the O key hint
	call WriteString                   ; print the hint
	mov eax, white + (black * 16)      ; restore white on black
	call SetTextColor                  ; apply normal console color
	popad                              ; restore all registers
	ret                                ; return without changing registers
DrawObstacleOption ENDP

;---------------------------------------------------------------------
CycleSnakeTheme PROC
;
; Advances the selected snake color theme and wraps to Green.
; Receives: nothing
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all caller registers
	inc snakeTheme                     ; advance to the next theme
	cmp snakeTheme, THEME_COUNT        ; did the selection pass the last theme?
	jb CycleSnakeThemeDone             ; no: keep the new selection
	mov snakeTheme, THEME_GREEN        ; wrap back to Green
CycleSnakeThemeDone:
	popad                              ; restore every caller register
	ret                                ; return without changing registers
CycleSnakeTheme ENDP

;---------------------------------------------------------------------
DrawThemeOption PROC
;
; Prints the selected snake theme in its theme color.
; Receives: nothing
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all caller registers
	mov dl, 10                         ; start the theme line at column ten
	mov dh, 15                         ; print on menu row fifteen
	call GotoLayout                    ; move to the theme option line
	mov eax, white + (black * 16)      ; use white for the option label
	call SetTextColor                  ; apply normal menu text color
	mov edx, OFFSET themeOptionLabel   ; EDX points to the theme label
	call WriteString                   ; print the option label
	cmp snakeTheme, THEME_RAINBOW      ; is Rainbow selected?
	je DrawThemeRainbow                ; yes: show its color and name
	cmp snakeTheme, THEME_BLUE         ; is Blue selected?
	je DrawThemeBlue                   ; yes: show its color and name
	mov eax, green + (black * 16)      ; Green name uses green text
	call SetTextColor                  ; apply Green theme color
	mov edx, OFFSET themeGreenName     ; EDX points to Green
	call WriteString                   ; print the Green theme name
	jmp DrawThemeClear                 ; erase any leftover name characters
DrawThemeRainbow:
	mov eax, lightMagenta + (black * 16) ; Rainbow name uses light magenta text
	call SetTextColor                  ; apply Rainbow theme color
	mov edx, OFFSET themeRainbowName   ; EDX points to Rainbow
	call WriteString                   ; print the Rainbow theme name
	jmp DrawThemeClear                 ; finish the line and clear leftovers
DrawThemeBlue:
	mov eax, lightCyan + (black * 16)  ; Blue name uses light cyan text
	call SetTextColor                  ; apply Blue theme color
	mov edx, OFFSET themeBlueName      ; EDX points to Blue
	call WriteString                   ; print the Blue theme name
DrawThemeClear:
	mov eax, white + (black * 16)      ; use normal color for clearing spaces
	call SetTextColor                  ; apply white on black
	mov edx, OFFSET themeOptionClear   ; EDX points to trailing spaces
	call WriteString                   ; clear leftover characters from a longer name
	popad                              ; restore every caller register
	ret                                ; return without changing registers
DrawThemeOption ENDP

;---------------------------------------------------------------------
DrawGameOver PROC USES eax ebx ecx edx esi edi
;
; Draws the game-over panel while keeping the board walls visible.
; Receives: EAX = 1 for a new high score, otherwise 0
; Returns:  nothing
;---------------------------------------------------------------------
	push eax                           ; save the new-high-score flag

	mov eax, white + (gray * 16)       ; use white text on gray for the panel body
	call SetTextColor                  ; set the blank-panel color
	mov ebx, 7                         ; EBX starts at the first blank-panel row
	mov ecx, 13                        ; ECX counts thirteen blank-panel rows
GameOverBlankRows:
	push ecx                           ; save the remaining row count
	mov dh, bl                         ; DH is this blank-panel row
	mov esi, 29                        ; ESI starts at blank-panel column 29
	mov ecx, 26                        ; ECX counts 26 blank columns
GameOverBlankColumns:
	mov eax, esi                       ; EAX holds this blank-panel column
	mov dl, al                         ; DL is this blank-panel column
	call GotoLayout                        ; move to the blank-panel cell
	mov al, ' '                        ; AL is the erase character
	call WriteChar                     ; erase one old board character
	inc esi                            ; move to the next blank-panel column
	loop GameOverBlankColumns          ; repeat across this row
	inc ebx                            ; move to the next blank-panel row
	pop ecx                            ; restore the remaining row count
	loop GameOverBlankRows             ; repeat for thirteen rows

	mov eax, white + (black * 16)      ; use white text on black for the title row
	call SetTextColor                  ; set the title-row fill color
	mov esi, 29                        ; ESI starts at the title-row panel column
	mov ecx, 26                        ; ECX counts the title-row panel width
GameOverTitleFill:
	mov eax, esi                       ; EAX holds this title-row column
	mov dl, al                         ; DL is this title-row column
	mov dh, 8                          ; DH is the title row
	call GotoLayout                        ; move to this title-row cell
	mov al, ' '                        ; AL is the title-row fill character
	call WriteChar                     ; fill one black title-row cell
	inc esi                            ; move to the next title-row column
	loop GameOverTitleFill             ; repeat across the title-row panel

	mov dl, 30                         ; set the left message column
	mov dh, 8                          ; set the first game-over row
	call GotoLayout                        ; move inside the board area
	mov eax, white + (black * 16)      ; use white text on black for game over
	call SetTextColor                  ; set game-over title color
	mov edx, OFFSET gameOverText        ; EDX points to GAME OVER
	call WriteString                   ; print the title

	mov dl, 30                         ; set the score column
	mov dh, 10                         ; set the score row
	call GotoLayout                        ; move to the score line
	mov eax, white + (gray * 16)       ; use white text on gray for details
	call SetTextColor                  ; set detail color
	mov edx, OFFSET gameScoreText      ; EDX points to Score
	call WriteString                   ; print Score label
	mov eax, yellow + (gray * 16)      ; use yellow text on gray for the score
	call SetTextColor                  ; set score value color
	mov eax, score                     ; EAX holds the final score
	call WriteDec                      ; print the final score
	mov eax, white + (gray * 16)       ; restore white text on gray for details
	call SetTextColor                  ; restore detail color

	mov dl, 30                         ; set the high-score column
	mov dh, 11                         ; set the high-score row
	call GotoLayout                        ; move to the high-score line
	mov edx, OFFSET gameHighText       ; EDX points to High Score
	call WriteString                   ; print High Score label
	mov eax, yellow + (gray * 16)      ; use yellow text on gray for the high score
	call SetTextColor                  ; set high-score value color
	mov eax, highScore                 ; EAX holds the high score
	call WriteDec                      ; print the high score
	mov eax, white + (gray * 16)       ; restore white text on gray for details
	call SetTextColor                  ; restore detail color

	mov dl, 30                         ; set the foods-eaten column
	mov dh, 13                         ; set the foods-eaten row
	call GotoLayout                        ; move to the foods-eaten line
	mov edx, OFFSET gameFoodsText      ; EDX points to the foods label
	call WriteString                   ; print the foods-eaten label
	mov eax, yellow + (gray * 16)      ; use yellow text on gray for the food count
	call SetTextColor                  ; set foods-eaten value color
	mov eax, foodsEaten                ; EAX holds the number of foods eaten
	call WriteDec                      ; print the foods-eaten count
	mov eax, white + (gray * 16)       ; restore white text on gray for details
	call SetTextColor                  ; restore detail color

	mov dl, 30                         ; set the final-length column
	mov dh, 14                         ; set the final-length row
	call GotoLayout                        ; move to the final-length line
	mov edx, OFFSET gameLengthText     ; EDX points to the length label
	call WriteString                   ; print the final-length label
	mov eax, yellow + (gray * 16)      ; use yellow text on gray for the length
	call SetTextColor                  ; set final-length value color
	mov eax, snakeLength               ; EAX holds the final snake length
	call WriteDec                      ; print the final snake length
	mov eax, white + (gray * 16)       ; restore white text on gray for details
	call SetTextColor                  ; restore detail color

	mov dl, 30                         ; set the level-reached column
	mov dh, 15                         ; set the level-reached row
	call GotoLayout                        ; move to the level-reached line
	mov edx, OFFSET gameLevelText      ; EDX points to the level-reached label
	call WriteString                   ; print the level-reached label
	mov eax, yellow + (gray * 16)      ; use yellow text on gray for the level
	call SetTextColor                  ; set level value color
	mov eax, gameLevel                 ; EAX holds the final level
	call WriteDec                      ; print the final level
	mov eax, white + (gray * 16)       ; restore white text on gray for details
	call SetTextColor                  ; restore detail color

	mov dl, 30                         ; set the play-again column
	mov dh, 17                         ; set the play-again row
	call GotoLayout                        ; move to the play line
	mov eax, white + (gray * 16)       ; use white text on gray for the hints
	call SetTextColor                  ; set hint color
	mov edx, OFFSET gamePlayText       ; EDX points to ENTER or R text
	call WriteString                   ; print the replay instruction

	mov dl, 30                         ; set the menu column
	mov dh, 18                         ; set the menu-choice row
	call GotoLayout                        ; move to the menu line
	mov edx, OFFSET gameMenuText       ; EDX points to ESC text
	call WriteString                   ; print ESC = menu

	pop eax                            ; restore the new-high-score flag
	cmp eax, 1                         ; was this a new record?
	jne GameOverDone                    ; no: skip the record line
	mov dl, 30                         ; set the new-record column
	mov dh, 12                         ; set the new-record row
	call GotoLayout                        ; move to the record line
	mov eax, lightGreen + (gray * 16)  ; use light green text on gray for emphasis
	call SetTextColor                  ; set record color
	mov edx, OFFSET newHighText        ; EDX points to NEW HIGH SCORE
	call WriteString                   ; print the record line

GameOverDone:
	mov eax, white + (black * 16)      ; restore normal console color
	call SetTextColor                  ; apply white on black
	call ParkCursor                    ; park the cursor below the board
	ret                                ; USES restores all saved registers
DrawGameOver ENDP

;---------------------------------------------------------------------
DrawPauseMenu PROC
;
; Draws a pause menu and highlights the selected action.
; Receives: EAX = PAUSE_RESUME, PAUSE_RESTART, or PAUSE_QUIT
; Returns:  nothing (all registers are preserved)
;---------------------------------------------------------------------
	pushad                             ; preserve all registers, including the selection
	mov eax, lightBlue + (black * 16)  ; use light blue for the box border
	call SetTextColor                  ; apply the border color
	mov dl, 31                         ; place the box at screen column 31
	mov dh, 8                          ; place the top border on row eight
	call GotoLayout                        ; move to the top border
	mov edx, OFFSET pauseBorderText    ; EDX points to the top border
	call WriteString                   ; draw the top of the box
	mov dl, 31                         ; reset the left box column
	mov dh, 13                         ; place the bottom border on row thirteen
	call GotoLayout                        ; move to the bottom border
	mov edx, OFFSET pauseBorderText    ; EDX points to the bottom border
	call WriteString                   ; draw the bottom of the box
	mov eax, white + (black * 16)      ; set the normal interior color
	call SetTextColor                  ; apply white on black
	mov dl, 31                         ; set the left interior column
	mov dh, 9                          ; set the first interior row
	call GotoLayout                        ; move to row nine inside the box
	mov edx, OFFSET pauseInsideText    ; EDX points to the blank interior row
	call WriteString                   ; clear row nine
	mov dl, 31                         ; reset the left interior column
	mov dh, 10                         ; set the next interior row
	call GotoLayout                        ; move to row ten inside the box
	mov edx, OFFSET pauseInsideText    ; EDX points to the blank interior row
	call WriteString                   ; clear row ten
	mov dl, 31                         ; reset the left interior column
	mov dh, 11                         ; set the next interior row
	call GotoLayout                        ; move to row eleven inside the box
	mov edx, OFFSET pauseInsideText    ; EDX points to the blank interior row
	call WriteString                   ; clear row eleven
	mov dl, 31                         ; reset the left interior column
	mov dh, 12                         ; set the final interior row
	call GotoLayout                        ; move to row twelve inside the box
	mov edx, OFFSET pauseInsideText    ; EDX points to the blank interior row
	call WriteString                   ; clear row twelve
	mov dl, 38                         ; center the pause title in the box
	mov dh, 9                          ; put the title above the menu choices
	call GotoLayout                        ; move to the title position
	mov eax, yellow + (black * 16)     ; use yellow for the pause title
	call SetTextColor                  ; apply the title color
	mov edx, OFFSET pauseTitleText     ; EDX points to PAUSED
	call WriteString                   ; draw the pause title
	mov dl, 33                         ; set the menu item text column
	mov dh, 10                         ; place Resume on the first item row
	call GotoLayout                        ; move to the Resume row
	cmp DWORD PTR [esp + 28], PAUSE_RESUME ; is Resume selected?
	jne DrawPauseResumeNormal          ; no: use the normal item color
	mov eax, yellow + (black * 16)     ; highlight selected Resume in yellow
	call SetTextColor                  ; apply the selected-item color
	mov edx, OFFSET pauseSelectedPrefix ; EDX points to the selection marker
	call WriteString                   ; draw the selected marker
	jmp DrawPauseResumeLabel           ; draw the item label
DrawPauseResumeNormal:
	mov eax, white + (black * 16)      ; use white for an unselected item
	call SetTextColor                  ; apply the normal item color
	mov edx, OFFSET pauseNormalPrefix  ; EDX points to blank marker spacing
	call WriteString                   ; align the unselected label
DrawPauseResumeLabel:
	mov edx, OFFSET pauseResumeText    ; EDX points to Resume
	call WriteString                   ; draw the Resume item
	mov dl, 33                         ; keep the item text column aligned
	mov dh, 11                         ; place Restart on the second item row
	call GotoLayout                        ; move to the Restart row
	cmp DWORD PTR [esp + 28], PAUSE_RESTART ; is Restart selected?
	jne DrawPauseRestartNormal         ; no: use the normal item color
	mov eax, yellow + (black * 16)     ; highlight selected Restart in yellow
	call SetTextColor                  ; apply the selected-item color
	mov edx, OFFSET pauseSelectedPrefix ; EDX points to the selection marker
	call WriteString                   ; draw the selected marker
	jmp DrawPauseRestartLabel          ; draw the item label
DrawPauseRestartNormal:
	mov eax, white + (black * 16)      ; use white for an unselected item
	call SetTextColor                  ; apply the normal item color
	mov edx, OFFSET pauseNormalPrefix  ; EDX points to blank marker spacing
	call WriteString                   ; align the unselected label
DrawPauseRestartLabel:
	mov edx, OFFSET pauseRestartText   ; EDX points to Restart
	call WriteString                   ; draw the Restart item
	mov dl, 33                         ; keep the item text column aligned
	mov dh, 12                         ; place Quit to menu on the third row
	call GotoLayout                        ; move to the Quit row
	cmp DWORD PTR [esp + 28], PAUSE_QUIT ; is Quit to menu selected?
	jne DrawPauseQuitNormal            ; no: use the normal item color
	mov eax, yellow + (black * 16)     ; highlight selected Quit in yellow
	call SetTextColor                  ; apply the selected-item color
	mov edx, OFFSET pauseSelectedPrefix ; EDX points to the selection marker
	call WriteString                   ; draw the selected marker
	jmp DrawPauseQuitLabel             ; draw the item label
DrawPauseQuitNormal:
	mov eax, white + (black * 16)      ; use white for an unselected item
	call SetTextColor                  ; apply the normal item color
	mov edx, OFFSET pauseNormalPrefix  ; EDX points to blank marker spacing
	call WriteString                   ; align the unselected label
DrawPauseQuitLabel:
	mov edx, OFFSET pauseQuitText      ; EDX points to Quit to menu
	call WriteString                   ; draw the Quit item
	mov eax, white + (black * 16)      ; restore the standard console color
	call SetTextColor                  ; apply white on black
	call ParkCursor                    ; keep the cursor below the board
	popad                              ; restore every caller register
	ret                                ; return without changing registers
DrawPauseMenu ENDP

;---------------------------------------------------------------------
DrawPaused PROC USES eax edx
;
; Shows or hides PAUSED on the bottom message row.
; Receives: EAX = 1 to show, 0 to hide
; Returns:  nothing
;---------------------------------------------------------------------
	mov dl, 5                          ; set a visible message column
	mov dh, MSG_ROW                    ; set the bottom message row
	call GotoLayout                        ; move to the message area
	cmp eax, 1                         ; should PAUSED be shown?
	jne HidePaused                     ; no: erase the message
	mov eax, yellow + (black * 16)     ; yellow text for PAUSED
	call SetTextColor                  ; set paused color
	mov edx, OFFSET pausedText         ; EDX points to PAUSED
	call WriteString                   ; print PAUSED
	jmp PausedDone                     ; skip the hide path
HidePaused:
	mov eax, white + (black * 16)      ; normal text color
	call SetTextColor                  ; set normal color
	mov edx, OFFSET blankText          ; EDX points to spaces
	call WriteString                   ; overwrite PAUSED with spaces
PausedDone:
	mov eax, white + (black * 16)      ; restore normal console color
	call SetTextColor                  ; apply white on black
	call ParkCursor                    ; park the cursor below the board
	ret                                ; USES restores all saved registers
DrawPaused ENDP

;---------------------------------------------------------------------
ParkCursor PROC USES edx
;
; Moves the blinking cursor away from the game board.
; Receives: nothing
; Returns:  nothing
;---------------------------------------------------------------------
	mov dl, 0                          ; set cursor column zero
	mov dh, MSG_ROW                    ; set cursor row MSG_ROW
	call GotoLayout                        ; move the cursor to the bottom row
	ret                                ; USES restores EDX
ParkCursor ENDP

END
