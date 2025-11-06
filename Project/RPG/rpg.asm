.MODEL SMALL
.STACK 100h

.DATA
; ====== Textos del Menú ======
msgTitle DB '==INDICACIONES PARA MUNDO AVENTURA==',0
msgMoveInstr DB 'El personaje Renyi se mueve con las teclas W, A, S, D.',0
msgEnter DB '[ENTER] Comenzar',0
msgExit  DB '[ESC] Salir',0
exitFlag DB 0     ; 0 = normal, 1 = salir, 2 = game over

; ====== Archivos del mapa y personaje ======
MAP_FILENAME   DB 'map04.txt', 0
p1FileName db 'p1_d.txt',0
p2FileName db 'p2_d.txt',0
p3FileName db 'p3_d.txt',0

; Buffers para los 3 sprites
Player1 DB 16*16 DUP(?)
Player2 DB 16*16 DUP(?)
Player3 DB 16*16 DUP(?)

;control de animación
pFrame DW OFFSET Player1
;Estado de animación (0=p1,1=p2,2=p1,3=p3)
pAnimState DB 0

; --- Constantes del mapa y viewport ---
MAP_W          EQU 416 ;tamano del mapa 416x304
MAP_H          EQU 304 
VW_W           EQU 112 ;tamano del viewport 112x80
VW_H           EQU 80

; ====== Posición actual del viewport en el mapa ======
curXpx DW ((MAP_W/16 - VW_W/16)/2) * 16 
curYpx DW ((MAP_H - VW_H)/2)

; ====== Configuración de pantalla ======
SCR_W          EQU 640 ; Ancho de pantalla EGA
SCR_H          EQU 350 ; Alto de pantalla EGA
SCR_X0         EQU (SCR_W - VW_W)/2   ; X donde se dibuja el viewport (264)
SCR_Y0         EQU (SCR_H - VW_H)/2   ; Y donde se dibuja el viewport (135)

; Buffers
VIEWBUF        DB VW_W*VW_H DUP (?)    ; 8,960 bytes (OK < 64KB)
BUFIN          DB 4096 DUP (?)         ; buffer de lectura (streaming)

; Variables del manejo de archivo
handle         DW ?
bytesInBuf     DW ?
bufPos         DW ?
fileDone       DB 0

; Auxiliares
hexLUT         DB '0123456789ABCDEF'
salto          DB 13,10,'$'

; ====== Dimensiones del mapa lógico ======
MAP_ROWS  EQU 19     ; alto (en tiles)
MAP_COLS  EQU 26     ; ancho (en tiles)

; ====== Posición lógica del jugador (en tiles) ======
; Posición lógica (en tiles) del jugador
playerRow DB 9       ; ajusta a tu fila inicial real (0..18)
playerCol DB 12      ; ajusta a tu col inicial real (0..25)

; Lo que hay "debajo" del jugador en la matriz ('.', '%', '&', '$', '*')
underPlayer DB '.'

; girasoles(%) diamentes verdes(&), diamantes morados($)
 MAP_LOGIC DB \
'##########################',\
'##########################',\
'###.&...##&#%....#.....###',\
'###.....##.....#....#.%###',\
'###....&##............####',\
'###.....##.............###',\
'###&....##....&..#.#...###',\
'###...................%###',\
'###.....##.........%...###',\
'###.....##&.....#......###',\
'###....###...........#.###',\
'###..##$##.$....%....#.###',\
'###.....##...#.....#...###',\
'####..#.##.#..........####',\
'###.....##..#......#...###',\
'###.#.#.###.#..#.....#.###',\
'###.$#$.##.$#....$..#%.###',\
'##########################',\
'##########################'

; =========================================================
; MAP_TERRAIN - Tipos de terreno (para mecánicas especiales)
; A = arena (neutral, desactiva efectos mágicos)
; P = pasto (activa misión de cuenta regresiva)
; T = tierra mágica (invierte controles)
; L = límite (bordes del mapa)
; =========================================================
MAP_TERRAIN DB \
'LLLLLLLLLLLLLLLLLLLLLLLLLL',\
'LLLLLLLLLLLLLLLLLLLLLLLLLL',\
'LLLAAAAALLAPPPPPPPPPPPPLLL',\
'LLLAAAAALLAAAAPPPPPPPPPLLL',\
'LLLAAAAALLAAAAPPPPPPPPPLLL',\
'LLLAAAAALLAAAAAPPPPPPPPLLL',\
'LLLAAAAALLAAAAAPPPPPPPPLLL',\
'LLLAAAAAAAAAAAAPPPPPPPPLLL',\
'LLLAAAAALLAAAAPPPPPPPPPLLL',\
'LLLTTAAALLAAAPPPPPPPPPPLLL',\
'LLLTTTTTLLAAAPPPPPPPPPPLLL',\
'LLLTTTTTLLATTTPPPPPPPPPLLL',\
'LLLTTTTTLLTTTTTPPPPPPPPLLL',\
'LLLTTTTTLLTTTTTTPPPPPPPLLL',\
'LLLTTTTTLLTTTTTTTPPPPPPLLL',\
'LLLTTTTTLLTTTTTTTTPPPPPLLL',\
'LLLTTTTTLLTTTTTTTTPPPPPLLL',\
'LLLLLLLLLLLLLLLLLLLLLLLLLL',\
'LLLLLLLLLLLLLLLLLLLLLLLLLL'

; ====== Contadores de ítems recolectados ======
countGirasol      DB 0
countDiamVerde    DB 0
countDiamMorado   DB 0

; Textos (0-terminados para nuestro lazo)
msgGirasol  DB 'Girasol ',0
msgVerde    DB ' - DiamanteVerde ',0
msgMorado   DB ' - DiamanteMorado ',0
msgSlash3   DB '/3',0

; ====== Control de victoria ======
hasWon DB 0     ; 0 = no ha ganado, 1 = victoria mostrada

; ====== Progreso del personaje ======
msgProg    DB 'Progreso: ',0
decBuf     DB 4 dup (?) ; Buffer para convertir números a decimal
lastProgress DB 0FFh    ; Último porcentaje mostrado (para evitar parpadeo)

; =========================================================
; CONFIGURACIÓN DE MISIÓN (cuando pisa pasto 'P')
; =========================================================
TERRAIN_DIRT    EQU 'P'      ; Terreno que activa la misión: pasto
MISSION_GOAL    EQU 6          ; Girasoles necesarios para completar misión
START_TIME      EQU 80         ; Segundos iniciales de cuenta regresiva

; ====== Variables de misión ======
countdownActive DB 0  ; 0 = inactivo, 1 = cuenta regresiva activa
countdownSecs   DB START_TIME  ; Segundos restantes
lastSecond      DW 0
gameOver        DB 0  ; 1 = tiempo agotado (derrota)
missionDone     DB 0  ; 1 = misión completada (6 girasoles)

; ====== Mensajes de misión ======
msgAlert        DB 'ALERTA! Recolecta girasoles antes del tiempo!',0
msgMission      DB 'Mision: Recolecta TODOS los girasoles!',0
msgTimerLabel   DB 'Tiempo restante:',0
msgDiamLabel    DB 'Girasoles:',0
msgSuccess      DB 'MISION CUMPLIDA! Has recolectado los girasoles!',0
msgGameOver     DB 'TIEMPO AGOTADO! No recolectaste girasoles! presiona P',0
msgWin DB 'Felicidades Ganaste! presiona (P) para salir',0
missionCompleted DB 0 ; 1 = misión fue completada, pasto bloqueado
; === MENSAJE DE TIERRA MÁGICA ===
msgMagicTerrain DB 'TIERRA MAGICA! Controles invertidos!',0

; Variable para controlar el estado de los controles
controlsInverted DB 0    ; 0 = normales, 1 = invertidos
magicShown       DB 0

.CODE
MAIN PROC
    ; --- Segmento de datos ---
    mov ax,@DATA
    mov ds,ax

    ;--------entrar al juego (menu)--------
    call ShowMainMenu

    ; --- Modo grafico EGA 640x350/16col (modo 10h) ---
    mov ax,0010h
    int 10h

    ; Abrir archivo
    lea dx, MAP_FILENAME
    mov ax,3D00h       
    int 21h
    mov handle, ax

    ; Construir viewport en VIEWBUF desde START_XPX,START_YPX
    call BuildViewport_FromFile

    ; Cerrar archivo
    mov bx, handle
    mov ah,3Eh
    int 21h

    ; Dibujar viewport centrado en pantalla
    ; Cambia a DrawViewport_EGAPlanar si quieres acelerar después
    call DrawViewport_BIOS

    call DrawItemCounters

    call DrawProgressUI         

    lea dx, p1FileName
    lea di, Player1
    call LoadSpriteFromFile

    lea dx, p2FileName
    lea di, Player2
    call LoadSpriteFromFile

    lea dx, p3FileName
    lea di, Player3
    call LoadSpriteFromFile

    ; ==============================================
    ; Inicializar jugador y dibujar primer viewport
    ; ==============================================
    call InitPlayerFromMap       ; busca '@' en MAP_LOGIC
    call SyncViewportFromPlayer  ; centra viewport en el jugador

    ; Render inicial con personaje
    lea dx, MAP_FILENAME
    mov ax,3D00h
    int 21h
    mov handle, ax
    call BuildViewport_FromFile
    mov bx, handle
    mov ah, 3Eh
    int 21h

    mov bx, [pFrame]
    mov si, bx
    call BlitSpriteCenterToViewBuf
    call DrawViewport_BIOS

    call DrawItemCounters        
    call DrawProgressUI           
; =========================================================
; BUCLE PRINCIPAL DEL JUEGO (GameLoop)
; Se ejecuta continuamente hasta que el jugador sale
; Actualiza el HUD incluso si no hay teclas presionadas
; =========================================================
GameLoop:
    ; Verifica tecla disponible
    mov ah, 01h
    int 16h
    jz NoKeyPressed

    ; Leer tecla
    mov ah, 00h
    int 16h
    
    ; Verificar ESC primero
    cmp al, 27
    je DoSetExit
    
    ; Aplicar inversión de controles según el terreno
    cmp controlsInverted, 1
    je InvertedControls
    
    ; === CONTROLES NORMALES ===
    cmp al, 'w'
    je DoMoveUp
    cmp al, 's'
    je DoMoveDown
    cmp al, 'a'
    je DoMoveLeft
    cmp al, 'd'
    je DoMoveRight
    jmp NoKeyPressed

InvertedControls:
    ; === CONTROLES INVERTIDOS (tierra magica) ===
    cmp al, 'w'
    je DoMoveDown        ; W -> abajo
    cmp al, 's'
    je DoMoveUp          ; S -> arriba
    cmp al, 'a'
    je DoMoveRight       ; A -> derecha
    cmp al, 'd'
    je DoMoveLeft        ; D -> izquierda
    jmp NoKeyPressed

DoSetExit:
    jmp SetExit
DoMoveUp:
    jmp MoveUp
DoMoveDown:
    jmp MoveDown
DoMoveLeft:
    jmp MoveLeft
DoMoveRight:
    jmp MoveRight

NoKeyPressed:
    ; === ACTUALIZA TIEMPO AUN SIN MOVIMIENTO ===
    call UpdateCountdown

    cmp countdownActive, 1
    jne SkipHUD
    cmp missionDone, 1
    je SkipHUD
    call DrawMissionHUD
SkipHUD:

    ; === Verificar condiciones de misión ===
    call CheckMissionComplete ; ¿Recolectó 6 girasoles?
    cmp gameOver, 1
    jne NotGameOver
    jmp GameOverExit   ; Tiempo agotado → Game Over
NotGameOver:

    cmp hasWon, 1
    jne NotVictory
    jmp ShowVictory
NotVictory:

    ; === Verificar si debe salir ===
    cmp BYTE PTR exitFlag, 1
    jne NotExit
    jmp ExitTextLocal
NotExit:

    cmp BYTE PTR exitFlag, 2
    jne NotGameOverFlag
    jmp GameOverLocal
NotGameOverFlag:

    jmp GameLoop

SetExit:
    mov BYTE PTR exitFlag, 1
    jmp GameLoop

SetGameOver:
    mov BYTE PTR exitFlag, 2
    jmp GameLoop

GameOverLocal:
    call GameOverExit
    jmp ExitTextLocal

ExitTextLocal:
    jmp exit_text

; =========================================================
; MOVIMIENTOS DEL JUGADOR
; =========================================================
MoveUp:
    mov al, 'w'
    call MovePlayerInLogicMap
    call SyncViewportFromPlayer
    call UpdatePlayerAnim
    jmp Redraw

MoveDown:
    mov al, 's'
    call MovePlayerInLogicMap
    call SyncViewportFromPlayer
    call UpdatePlayerAnim
    jmp Redraw

MoveLeft:
    mov al, 'a'
    call MovePlayerInLogicMap
    call SyncViewportFromPlayer
    call UpdatePlayerAnim
    jmp Redraw

MoveRight:
    mov al, 'd'
    call MovePlayerInLogicMap
    call SyncViewportFromPlayer
    call UpdatePlayerAnim
    jmp Redraw

; =========================================================
; REDRAW - Actualiza el frame completo del juego
; =========================================================
Redraw:
    ; Releer el archivo con nueva posición del mapa
    lea dx, MAP_FILENAME
    mov ax, 3D00h
    int 21h
    jnc NoError
    jmp GameLoop
NoError:
    mov handle, ax


    call BuildViewport_FromFile

    mov bx, handle
    mov ah, 3Eh
    int 21h

    ; --- DIBUJAR PERSONAJE EN EL VIEWBUF ---
    mov bx, [pFrame]
    mov si, bx
    call BlitSpriteCenterToViewBuf

    ; --- DIBUJAR MAPA COMPLETO EN PANTALLA ---
    call DrawViewport_BIOS

    ; === SISTEMA DE TERRENO Y MISION ===
    call CheckTerrainUnderPlayer      ; Detecta terreno especial
    call UpdateCountdown              ; Actualiza cuenta regresiva
    call CheckMissionComplete         ; Verifica si completó la misión
    ; === COMPROBAR ESTADO DEL JUEGO ===
    cmp gameOver, 1
    je GameOverExit

    cmp hasWon, 1
    je ShowVictory

    ; === HUD PRINCIPAL ===
    call DrawItemCounters
    call DrawProgressUI

    jmp SkipVictory

ShowVictory:
    call DrawVictoryMessage

; ======= FIN DE CICLO =======
SkipVictory:
    call CheckVictory
    jmp GameLoop
; =========================================================
; GAME OVER: esperar tecla 'P' y salir limpiando pantalla
; =========================================================
GameOverExit:
    ; Limpiar buffer del teclado 
    call ClearKeyboardBuffer

WaitForP_GameOver:
    mov ah, 00h
    int 16h             
    cmp al, 'p'
    je ExitGameOver
    cmp al, 'P'
    je ExitGameOver
    jmp WaitForP_GameOver

ExitGameOver:
    jmp exit_text


; =========================================================
; VICTORIA: esperar tecla 'P' y salir limpiando pantalla
; =========================================================
WaitForP_WinGlobal:
    call ClearKeyboardBuffer

WaitForP_WinLoop:
    mov ah, 00h
    int 16h             
    cmp al, 'p'
    je ExitVictory
    cmp al, 'P'
    je ExitVictory
    jmp WaitForP_WinLoop

ExitVictory:
    jmp exit_text

; =========================================================
; SALIDA INMEDIATA — limpia pantalla
; =========================================================
exit_text:
    ;Limpiar toda la pantalla (en modo gráfico EGA 640x350)
    mov ax, 0600h        
    mov bh, 00h          
    mov cx, 0000h        
    mov dx, 184Fh       
    int 10h            
    mov ah, 0Bh
    mov bh, 00h
    mov bl, 00h
    int 10h

    mov ax, 0003h
    int 10h

    mov ah, 01h
    mov ch, 20h
    mov cl, 0
    int 10h

    ;Salida  al DOS
    mov ax, 4C00h
    int 21h
MAIN ENDP

; =========================================================
; DrawItemCounters
; Muestra: Girasol X/3 - DiamanteVerde Y/3 - DiamanteMorado Z/3
; Usa BIOS teletype (int 10h, AH=0Eh) en modo gráfico EGA.
; =========================================================
DrawItemCounters PROC NEAR
    push ax bx cx dx si

    ; --- Posicionar cursor
    mov ah, 02h
    mov bh, 0
    mov dh, 6          
    mov dl, 15        
    int 10h

    ; Teletipo en gráfico con color blanco
    mov ah, 0Eh
    mov bh, 0
    mov bl, 0Fh       

   ; Imprimir "Girasol "
    lea si, msgGirasol
.PrintG:
    lodsb
    cmp al, 0
    je  .AfterG
    int 10h
    jmp .PrintG
.AfterG:
    mov al, countGirasol
    add al, '0'
    int 10h
    ; "/3"
    lea si, msgSlash3
.PrintG2:
    lodsb
    cmp al, 0
    je  .PrintVerde
    int 10h
    jmp .PrintG2

    ; --- " - DiamanteVerde " ---
.PrintVerde:
    lea si, msgVerde
.PVLoop:
    lodsb
    cmp al, 0
    je  .AfterVerde
    int 10h
    jmp .PVLoop
.AfterVerde:
    mov al, countDiamVerde
    add al, '0'
    int 10h
    lea si, msgSlash3
.PV2:
    lodsb
    cmp al, 0
    je  .PrintMorado
    int 10h
    jmp .PV2

    ; --- " - DiamanteMorado " ---
.PrintMorado:
    lea si, msgMorado
.PMLoop:
    lodsb
    cmp al, 0
    je  .AfterMorado
    int 10h
    jmp .PMLoop
.AfterMorado:
    mov al, countDiamMorado
    add al, '0'
    int 10h
    lea si, msgSlash3
.PM2:
    lodsb
    cmp al, 0
    je  .Done
    int 10h
    jmp .PM2

.Done:
    pop si dx cx bx ax
    ret
DrawItemCounters ENDP

; =========================================================
; SyncViewportFromPlayer
; Centra la cámara (viewport) en la posición del jugador
; Mantiene el jugador visible en el centro del viewport
; =========================================================
SyncViewportFromPlayer PROC NEAR
    push ax bx

    ; start X (tiles)
    mov al, [playerCol]
    cmp al, 3
    jb  X0
    sub al, 3
    cmp al, MAP_COLS-7
    jbe XOK
    mov al, MAP_COLS-7
    jmp XOK
X0: mov al, 0
XOK:
    mov bl, 16
    mul bl
    mov [curXpx], ax

    ; start Y (tiles)
    mov al, [playerRow]
    cmp al, 2
    jb  Y0
    sub al, 2
    cmp al, MAP_ROWS-5
    jbe YOK
    mov al, MAP_ROWS-5
    jmp YOK
Y0: mov al, 0
YOK:
    mov bl, 16
    mul bl
    mov [curYpx], ax

    pop bx ax
    ret
SyncViewportFromPlayer ENDP

; =========================================================
; MovePlayerInLogicMap
; Mueve al jugador en la matriz lógica MAP_LOGIC
; Verifica colisiones, recolecta ítems y actualiza posición
; Entrada: AL = tecla ('w', 'a', 's', 'd')
; =========================================================
MovePlayerInLogicMap PROC NEAR
    push ax bx cx dx si di

    mov bl, [playerRow]
    mov bh, [playerCol]
    mov dl, bl
    mov dh, bh

    ; ===== Direcciones =====
    cmp al,'w'
    jne MvS
    dec dl
    jmp TryDest
MvS:
    cmp al,'s'
    jne MvA
    inc dl
    jmp TryDest
MvA:
    cmp al,'a'
    jne MvD
    dec dh
    jmp TryDest
MvD:
    cmp al,'d'
    jne NoMove
    inc dh

; =========================================================
; INTENTO DE MOVIMIENTO
; =========================================================
TryDest:
    call DestinationIndex      
    cmp al, '#'                
    je  NoMove

    jmp CheckTerrainDest

; =========================================================
; VERIFICAR TERRENO Y OBJETOS
; =========================================================
CheckTerrainDest:
    call CurrentIndex          

    mov al, underPlayer         
    cmp al, '%'                 ; girasol
    je  CollectGirasol
    cmp al, '&'                 ; diamante verde
    je  CollectDiamVerde
    cmp al, '$'                 ; diamante morado
    je  CollectDiamMorado

    mov byte ptr [si], '.'      
    jmp EnterNew

; =========================================================
; RECOLECCIÓN DE ÍTEMS
; =========================================================
CollectGirasol:
    mov byte ptr [si], '*'      
    inc countGirasol
    jmp EnterNew

CollectDiamVerde:
    mov byte ptr [si], '*'
    inc countDiamVerde
    jmp EnterNew

CollectDiamMorado:
    mov byte ptr [si], '*'
    inc countDiamMorado
    jmp EnterNew

; =========================================================
; ENTRAR EN NUEVA POSICIÓN
; =========================================================
EnterNew:
    call UpdateUnderPlayer     

NoMove:
    pop di si dx cx bx ax
    ret
MovePlayerInLogicMap ENDP


; =========================================================
; DestinationIndex
; Calcula el índice en MAP_LOGIC de la celda destino (DL, DH)
; Salida: AL = carácter en esa posición, DI = dirección
; =========================================================
DestinationIndex PROC
    mov al, dl
    xor ah, ah
    mov bl, MAP_COLS
    mul bl                 
    add al, dh
    adc ah, 0
    mov di, OFFSET MAP_LOGIC
    add di, ax
    mov al, [di]    
    ret
DestinationIndex ENDP

; =========================================================
; CurrentIndex
; Calcula el índice en MAP_LOGIC de la celda actual del jugador
; Salida: SI = dirección de la celda
; =========================================================
CurrentIndex PROC
    ; dejar celda anterior
    ; índice actual:
    mov bl, [playerRow]
    mov bh, [playerCol]
    mov al, bl
    xor ah, ah
    mov cl, MAP_COLS     
    mul cl
    add al, bh
    adc ah, 0
    mov si, OFFSET MAP_LOGIC
    add si, ax
    ret
CurrentIndex ENDP

; =========================================================
; UpdateUnderPlayer
; Actualiza underPlayer con lo que hay en destino y mueve '@'
; Entrada: DI = dirección destino, DL/DH = nueva posición
; =========================================================
UpdateUnderPlayer PROC
    mov al, [di]
    mov underPlayer, al
    mov byte ptr [di], '@'
    mov [playerRow], dl
    mov [playerCol], dh
    ret
UpdateUnderPlayer ENDP

; =========================================================
; InitPlayerFromMap
; Busca '@' en MAP_LOGIC para inicializar playerRow/Col
; Si no encuentra '@', lo coloca en (playerRow, playerCol)
; =========================================================
InitPlayerFromMap PROC NEAR
    push ax bx cx dx si di

    mov si, OFFSET MAP_LOGIC
    mov cx, MAP_ROWS
    xor bx, bx            
FindRow:
    push cx
    mov cx, MAP_COLS
    xor dx, dx            
FindCol:
    mov al, [si]
    cmp al, '@'
    je FoundPlayer
    inc si
    inc dx
    loop FindCol
    inc bx
    pop cx
    loop FindRow
    mov al, [playerRow]
    xor ah, ah
    mov bl, MAP_COLS
    mul bl                 
    mov bl, [playerCol]
    add al, bl
    adc ah, 0
    mov di, OFFSET MAP_LOGIC
    add di, ax
    mov byte ptr [di], '@'
    mov underPlayer, '.'
    jmp InitDone

FoundPlayer:
   
    mov [playerRow], bl
    mov [playerCol], dl
    mov underPlayer, '.'   

    pop cx                
InitDone:
    pop di si dx cx bx ax
    ret
InitPlayerFromMap ENDP

; =========================================================
; BlitSpriteCenterToViewBuf
; Copia sprite 16x16 al tile central del viewport (col=4, fila=3)
; El sprite se dibuja en el centro visual del viewport
; Entrada: SI = dirección del sprite (Player1/2/3)
; =========================================================
BlitSpriteCenterToViewBuf PROC NEAR
    push ax bx cx dx si di
    mov ax, 32                 
    mov bx, VW_W              
    mul bx                    
    add ax, 48                 
    mov di, OFFSET VIEWBUF
    add di, ax                 

    mov cx, 16                
RowBlt:
    mov bx, 16              
ColBlt:
    lodsb                     
    or  al, al
    jz  SkipStore
    mov [di], al
SkipStore:
    inc di
    dec bx
    jnz ColBlt

    add di, (VW_W - 16)
    loop RowBlt

    pop di si dx cx bx ax
    ret
BlitSpriteCenterToViewBuf ENDP

; =========================================================
; UpdatePlayerAnim
; Actualiza el frame de animación del sprite
; Ciclo: p1 → p2 → p1 → p3 → (repite)
; =========================================================
UpdatePlayerAnim PROC NEAR
    mov al, pAnimState
    cmp al,0
    je NextIsP2
    cmp al,1
    je NextIsP1from2
    cmp al,2
    je NextIsP3
    cmp al,3
    je NextIsP1from3

NextIsP2:
    mov [pFrame], OFFSET Player2
    mov pAnimState,1
    jmp EndAnim

NextIsP1from2:
    mov [pFrame], OFFSET Player1
    mov pAnimState,2
    jmp EndAnim

NextIsP3:
    mov [pFrame], OFFSET Player3
    mov pAnimState,3
    jmp EndAnim

NextIsP1from3:
    mov [pFrame], OFFSET Player1
    mov pAnimState,0

EndAnim:
    ret
UpdatePlayerAnim ENDP

; =========================================================
; LoadSpriteFromFile
; Carga un sprite 16x16 desde TXT (mismo formato que el mapa):
;  - 16 caracteres por fila (0..F), luego '@'
;  - Al final del archivo '%'
; Parámetros:
;   DX -> nombre del archivo ASCIIZ (p.ej. 'p1.txt',0)
;   DI -> OFFSET del buffer destino (16*16 bytes) en DS
; Usa GetNextByte_FromFile y la global 'handle'.
; =========================================================
LoadSpriteFromFile PROC NEAR
    push ax bx cx dx si di

    ; Abrir archivo
    mov ax,3D00h                
    int 21h
    jc  LS_End
    mov handle, ax

    ; Reset del buffer de lectura
    mov bytesInBuf, 0
    mov bufPos,     0
    mov fileDone,   0

    mov si, di

    mov cx, 16                 
RowLoopS:
    mov bx, 16                  
ColLoopS:
    call GetNextByte_FromFile
    cmp  al, '%'               
    je   LS_Close
    cmp  al, '@'              
    je   PadRow

    call HexCharToNibble       
    mov  [si], al              
    inc  si
    dec  bx
    jnz  ColLoopS

ConsumeToAtS:
    call GetNextByte_FromFile
    cmp  al, '@'
    jne  ConsumeToAtS
    loop RowLoopS
    jmp  LS_Close

; Si la fila terminó antes de 16, rellenar con 0 hasta completar
PadRow:
    xor  al, al
PadLoopS:
    mov  [si], al
    inc  si
    dec  bx
    jnz  PadLoopS
    loop RowLoopS

LS_Close:
    mov bx, handle
    mov ah, 3Eh                
    int 21h
LS_End:
    pop di si dx cx bx ax
    ret
LoadSpriteFromFile ENDP

; =========================================================
; BuildViewport_FromFile (versión robusta con curXpx/curYpx)
; Lee SOLO el rectángulo [curXpx..curXpx+VW_W-1] x [curYpx..curYpx+VW_H-1]
; Usando lectura secuencial por filas del archivo:
;   - Si la fila (Y) está por encima del viewport -> saltar hasta '@'
;   - Si está por debajo -> terminar
;   - Si está dentro -> saltar columnas hasta curXpx, copiar VW_W chars,
;     y consumir hasta '@'.
; =========================================================
BuildViewport_FromFile PROC NEAR
    push ax bx cx dx si di

    ; Reset de buffer de archivo / índice de salida
    mov bytesInBuf, 0
    mov bufPos,     0
    mov fileDone,   0
    mov di,         0          ; índice en VIEWBUF 

    xor cx, cx                 ; cx = y_actual del mapa (0..MAP_H-1)

RowLoopBuild:
    mov ax, [curYpx]
    cmp cx, ax
    jb  SkipWholeRow

    mov dx, ax
    add dx, VW_H
    cmp cx, dx
    jae EndBuild

    ; 1) Saltar columnas hasta curXpx
    mov bx, [curXpx]           ; bx = columnas a saltar (0..MAP_W-1)
SkipCols:
    or  bx, bx
    jz  CopyViewportWidth
    call GetNextByte_FromFile
    cmp al, '%'
    je  EndBuild               ; fin del archivo
    cmp al, '@'
    je  RowDoneInc           
    dec bx
    jmp SkipCols

CopyViewportWidth:
    ; 2) Copiar exactamente VW_W caracteres al VIEWBUF
    mov si, VW_W              
CopyLoop:
    call GetNextByte_FromFile
    cmp al, '%'
    je  EndBuild              
    cmp al, '@'
    je  PadRestOfRow           
    call HexCharToNibble       
    mov [VIEWBUF+di], al
    inc di
    dec si
    jnz CopyLoop

    ; 3) Consumir el resto de la fila hasta '@'
ConsumeToAt:
    call GetNextByte_FromFile
    cmp al, '@'
    jne ConsumeToAt
    jmp RowDoneInc

PadRestOfRow:
    ; Si la línea terminó antes de completar VW_W, rellenamos con 0
    xor al, al
PadLoop:
    mov [VIEWBUF+di], al
    inc di
    dec si
    jnz PadLoop
    jmp RowDoneInc

SkipWholeRow:
    ; Consumir todo hasta '@'
SkipRowBytes:
    call GetNextByte_FromFile
    cmp al, '%'
    je  EndBuild
    cmp al, '@'
    jne SkipRowBytes
    ; Fila consumida

RowDoneInc:
    inc cx
    jmp RowLoopBuild

EndBuild:
    pop di si dx cx bx ax
    ret
BuildViewport_FromFile ENDP

; =========================================================
; Obtiene 1 byte en AL del archivo usando BUFIN como caché
; =========================================================
GetNextByte_FromFile PROC NEAR
    push bx cx dx

    ; ¿Quedan bytes en BUFIN?
    mov bx, bufPos
    mov cx, bytesInBuf
    cmp bx, cx
    jb  HaveByte

    ; Si no, lee otra página
    mov ah,3Fh
    mov bx, handle
    mov cx, SIZE BUFIN
    lea dx, BUFIN
    int 21h
    jc  EOF_Empty
    ; AX = bytes leídos
    or ax, ax
    jz EOF_Empty
    mov bytesInBuf, ax
    xor bx, bx
HaveByte:
    mov al, [BUFIN+bx]
    inc bx
    mov bufPos, bx
    jmp short Done

EOF_Empty:
    mov al, '%'  
Done:
    pop dx cx bx
    ret
GetNextByte_FromFile ENDP

; =========================================================
; Convierte '0'..'9','A'..'F','a'..'f' -> 0..15 en AL
; Otros: mapea a 0
; =========================================================
HexCharToNibble PROC NEAR
    cmp al,'0'    ; '0'..'9'
    jb  _bad
    cmp al,'9'
    jbe _num
    cmp al,'A'    ; 'A'..'F'
    jb  _bad
    cmp al,'F'
    jbe _A1
    cmp al,'a'    ; 'a'..'f'
    jb  _bad
    cmp al,'f'
    jbe _a2
    jmp _bad
_num:
    sub al,'0'
    ret
_A1:
    sub al,'A'
    add al,10
    ret
_a2:
    sub al,'a'
    add al,10
    ret
_bad:
    xor al,al
    ret
HexCharToNibble ENDP

; =========================================================
; Dibuja VIEWBUF (112x80) centrado usando BIOS int10h (AH=0Ch).
; Sencillo, suficiente para una carga inicial.
; =========================================================
DrawViewport_BIOS PROC NEAR
    push ax bx cx dx si di

    mov si, 0                  
    mov dx, SCR_Y0           

RowLoop:
    mov cx, SCR_X0            
    mov bx, 0                 

ColLoop:
    mov ah,0Ch                 
    mov al,[VIEWBUF+si]        
    xor bh,bh
    int 10h

    inc si
    inc cx
    inc bx
    cmp bx, VW_W
    jb  ColLoop

    ; siguiente fila
    inc dx

    mov ax, dx
    sub ax, SCR_Y0
    cmp ax, VW_H
    jb  RowLoop

    pop di si dx cx bx ax
    ret
DrawViewport_BIOS ENDP

; =========================================================
; CheckVictory
; Verifica si se recolectaron todos los ítems (3/3/3)
; =========================================================
CheckVictory PROC NEAR
    push ax bx

    cmp hasWon, 1
    je EndCheck

    mov al, countGirasol
    cmp al, 3
    jb EndCheck
    mov al, countDiamVerde
    cmp al, 3
    jb EndCheck
    mov al, countDiamMorado
    cmp al, 3
    jb EndCheck

    ; === Condición de victoria ===
    mov hasWon, 1
    call DrawVictoryMessage

    ; Limpiar buffer del teclado
    call ClearKeyboardBuffer

    ; Esperar que presione 'P' o 'p'
WaitForP_Win:
    mov ah, 00h
    int 16h             
    cmp al, 'p'
    je ExitWin
    cmp al, 'P'
    je ExitWin
    jmp WaitForP_Win

ExitWin:
    jmp exit_text

EndCheck:
    pop bx ax
    ret
CheckVictory ENDP

; =========================================================
; DrawVictoryMessage (centrado y color verde brillante)
; Muestra el mensaje de victoria centrado en pantalla
; =========================================================
DrawVictoryMessage PROC NEAR
    push ax bx cx dx si

    ; --- Posición del mensaje ---
    mov ah, 02h
    mov bh, 0
    mov dh, 12         
    mov dl, 19          
    int 10h

    ; --- Mostrar mensaje en verde brillante ---
    mov ah, 0Eh
    mov bh, 0
    mov bl, 0Ah        
    lea si, msgWin

PrintMsg:
    lodsb
    cmp al, 0
    je EndDraw
    int 10h
    jmp PrintMsg

EndDraw:
    pop si dx cx bx ax
    ret
DrawVictoryMessage ENDP

; =========================================================
; ShowMainMenu
; Muestra pantalla de inicio y espera tecla:
;   Enter -> inicia el juego
;   ESC   -> sale al DOS
; =========================================================
ShowMainMenu PROC NEAR
    push ax bx cx dx si

    ; --- Modo gráfico EGA 640x350/16col (modo 10h) ---
    mov ax,0010h
    int 10h

    ; --- Color de texto (BIOS teletype usa BL) ---
    mov ah,0Eh
    mov bh,0
    mov bl,0Fh        

    ; === Título principal ===
    mov ah,02h
    mov bh,0
    mov dh,8          
    mov dl,18         
    int 10h

    lea si,msgTitle
PrintTitle:
    lodsb
    cmp al,0
    je  AfterTitle
    mov ah,0Eh
    int 10h
    jmp PrintTitle
AfterTitle:

    ; === Instrucción del movimiento ===
    mov ah,02h
    mov bh,0
    mov dh,11
    mov dl,16
    int 10h
    lea si,msgMoveInstr
PrintMove:
    lodsb
    cmp al,0
    je  AfterMove
    mov ah,0Eh
    int 10h
    jmp PrintMove
AfterMove:

    ; === Opción Enter ===
    mov ah,02h
    mov bh,0
    mov dh,14
    mov dl,22
    int 10h
    lea si,msgEnter
PrintEnter:
    lodsb
    cmp al,0
    je  AfterEnter
    mov ah,0Eh
    int 10h
    jmp PrintEnter
AfterEnter:

    ; === Opción ESC ===
    mov ah,02h
    mov bh,0
    mov dh,16
    mov dl,23
    int 10h
    lea si,msgExit
PrintExit:
    lodsb
    cmp al,0
    je  WaitKey
    mov ah,0Eh
    int 10h
    jmp PrintExit

WaitKey:
    mov ah,00h
    int 16h           
    cmp al,0Dh       
    je  StartGame
    cmp al,1Bh       
    je  ExitDOS
    jmp WaitKey

StartGame:
    pop si dx cx bx ax
    ret

ExitDOS:
    mov ax,0003h     
    int 10h
    mov ax,4C00h
    int 21h
ShowMainMenu ENDP

; =========================================================
; CalcCollectedSum
; Sum with "clamp" to 3 each counter. Returns AL = 0..9
; =========================================================
CalcCollectedSum PROC NEAR
    push bx
    xor ax, ax

    mov bl, countGirasol
    cmp bl, 3
    jbe G_OK
    mov bl, 3
G_OK:
    add al, bl

    mov bl, countDiamVerde
    cmp bl, 3
    jbe V_OK
    mov bl, 3
V_OK:
    add al, bl

    mov bl, countDiamMorado
    cmp bl, 3
    jbe M_OK
    mov bl, 3
M_OK:
    add al, bl

    pop bx
    ret
CalcCollectedSum ENDP


; =========================================================
; CalcProgressPercent
; =========================================================
CalcProgressPercent PROC NEAR
    push bx dx
    call CalcCollectedSum       
    xor ah, ah
    mov bx, 100
    mul bx                     
    mov bx, 9
    xor dx, dx
    div bx                      
    pop dx bx
    ret
CalcProgressPercent ENDP


; =========================================================
; PrintDec8
; Prints AL (0..255) as decimal with BIOS teletype (AH=0Eh)
; =========================================================
PrintDec8 PROC NEAR
    push ax bx cx dx si

    mov si, OFFSET decBuf
    mov byte ptr [si+0], '0'
    mov byte ptr [si+1], '0'
    mov byte ptr [si+2], '0'
    mov byte ptr [si+3], 0

    xor ah, ah
    mov cx, 3
    mov bx, 10
CONV_LOOP:
    xor dx, dx
    div bx
    add dl, '0'
    dec cx
    push bx
    mov bx, si
    add bx, cx
    mov [bx], dl
    pop bx
    test cx, cx
    jnz CONV_LOOP

    mov si, OFFSET decBuf
SKIP_ZERO:
    cmp byte ptr [si], '0'
    jne PRINT_DEC
    cmp byte ptr [si+1], 0
    je  PRINT_DEC
    inc si
    jmp SKIP_ZERO

PRINT_DEC:
    mov al, [si]
    test al, al
    jz PRINT_DONE
    mov ah, 0Eh
    xor bh, bh
    mov bl, 15
    int 10h
    inc si
    jmp PRINT_DEC

PRINT_DONE:
    pop si dx cx bx ax
    ret
PrintDec8 ENDP

; =========================================================
; DrawProgressText - VERSIÓN SIN PARPADEO TOTAL
; Redibuja directamente SIN limpiar primero
; =========================================================
DrawProgressText PROC NEAR
    push ax bx cx dx si di

    ; ===== POSICIONAR AL INICIO =====
    mov ah, 02h
    xor bh, bh
    mov dh, 23
    mov dl, 30
    int 10h

    ; ===== ESCRIBIR "Progreso: " =====
    mov ah, 0Eh
    xor bh, bh
    mov bl, 0Fh                  
    lea si, msgProg
WRITE_PROG:
    lodsb
    test al, al
    jz WRITE_NUMBERS
    int 10h
    jmp WRITE_PROG

WRITE_NUMBERS:
    ; ===== CALCULAR VALORES =====
    call CalcProgressPercent
    mov di, ax
    
    call CalcCollectedSum
    push ax

    ; ===== IMPRIMIR PORCENTAJE =====
    mov ax, di
    call PrintDec8                
    
    ; "% (" (COLOR BLANCO)
    mov ah, 0Eh
    xor bh, bh
    mov bl, 0Fh
    mov al, '%'
    int 10h
    mov al, ' '
    int 10h
    mov al, '('
    int 10h

    pop ax
    add al, '0'
    mov ah, 0Eh
    int 10h
    
    
    mov al, '/'
    int 10h
    mov al, '9'
    int 10h
    mov al, ')'
    int 10h
    mov al, ' '
    int 10h
    mov al, ' '                  
    int 10h

    pop di si dx cx bx ax
    ret
DrawProgressText ENDP

; =========================================================
; DrawProgressUI - VERSIÓN MEJORADA
; Solo redibuja cuando hay cambio real en el progreso
; =========================================================
DrawProgressUI PROC NEAR
    push ax bx

    ; Calcular progreso actual
    call CalcProgressPercent
    mov bl, al

    ; Solo redibujar si cambió
    cmp bl, lastProgress
    je SKIP_DRAW
    
    mov lastProgress, bl
    call DrawProgressText

SKIP_DRAW:
    pop bx ax
    ret
DrawProgressUI ENDP

; =========================================================
; GetTerrainForPlayer
; Retorna el tipo de terreno ('A','P','T','L') según la posición del jugador
; =========================================================
GetTerrainForPlayer PROC NEAR
    push bx dx

    mov al, [playerRow]     ; fila
    xor ah, ah
    mov bl, MAP_COLS        ; ancho del mapa
    mul bl                  ; AX = fila * MAP_COLS
    mov dl, [playerCol]     ; columna
    add al, dl
    adc ah, 0               ; suma extendida

    mov bx, OFFSET MAP_TERRAIN
    add bx, ax              ; dirección del terreno actual
    mov al, [bx]            ; obtener tipo de terreno

    pop dx bx
    ret
GetTerrainForPlayer ENDP

; =========================================================
; GetTerrainAtDestination
; Retorna el tipo de terreno en la posición destino (DL, DH)
; =========================================================
GetTerrainAtDestination PROC NEAR
    push bx dx

    mov al, dl         
    xor ah, ah
    mov bl, MAP_COLS
    mul bl
    mov bl, dh         
    add al, bl
    adc ah, 0

    mov bx, OFFSET MAP_TERRAIN
    add bx, ax
    mov al, [bx]

    pop dx bx
    ret
GetTerrainAtDestination ENDP

 CheckTerrainUnderPlayer PROC
    push ax

    cmp gameOver, 1
    je JumpToEnd               
    jmp ContinueCheck
JumpToEnd:
    jmp EndCheckTerrain
ContinueCheck:

    ; === Obtener terreno actual ===
    call GetTerrainForPlayer

    ; Normalizar a mayúscula (por si el mapa usa minúsculas)
    cmp al, 'a'
    jb SkipUpper
    cmp al, 'z'
    ja SkipUpper
    sub al, 32
SkipUpper:

    ; =====================================================
    ; TIERRA MÁGICA ('T') 
    ; incluso si la misión ya terminó.
    ; =====================================================
    cmp al, 'T'
    je JumpMagic
    jmp ContinuePasto
JumpMagic:
    jmp OnMagicTerrain
ContinuePasto:

    ; =====================================================
    ; PASTO ('P') → mision
    ; =====================================================
    cmp al, 'P'
    je JumpPasto
    jmp ContinueArena
JumpPasto:
    jmp OnPasto
ContinueArena:

    ; =====================================================
    ; ARENA ('A') u otro → desactiva modo mágico
    ; =====================================================
    cmp al, 'A'
    je JumpArena
    jmp EndCheckTerrain
JumpArena:
    jmp OnArena


; =====================================================
; --- TIERRA MÁGICA ---
; =====================================================
OnMagicTerrain:
    mov controlsInverted, 1      ; activa inversión siempre

    ; Evitar parpadeo: solo mostrar mensaje una vez
    cmp magicShown, 1
    je EndCheckTerrain
    mov magicShown, 1
    call DrawMagicMessage
    jmp EndCheckTerrain


; =====================================================
; --- PASTO ---
; =====================================================
OnPasto:
    ; Siempre desactiva tierra mágica
    cmp controlsInverted, 1
    jne CheckMission
    mov controlsInverted, 0
    mov magicShown, 0
    call ClearMagicMessage

CheckMission:
    ; Si no hay misión activa y no está completada, la inicia
    cmp countdownActive, 1
    je EndCheckTerrain
    cmp missionDone, 1
    je EndCheckTerrain

    mov countdownActive, 1
    mov countdownSecs, START_TIME
    mov gameOver, 0
    mov missionDone, 0

    push es
    xor ax, ax
    mov es, ax
    mov ax, es:[046Ch]
    mov lastSecond, ax
    pop es

    call DrawMissionHUD
    jmp EndCheckTerrain


; =====================================================
; --- ARENA ---
; =====================================================
OnArena:
    ; Solo limpia si estaba activa la magia
    cmp controlsInverted, 1
    jne EndCheckTerrain
    mov controlsInverted, 0
    mov magicShown, 0
    call ClearMagicMessage
    jmp EndCheckTerrain


; =====================================================
; --- SALIDA ---
; =====================================================
EndCheckTerrain:
    pop ax
    ret
CheckTerrainUnderPlayer ENDP

; =========================================================
; DrawMagicMessage
; Muestra mensaje cuando entra a tierra mágica
; =========================================================
DrawMagicMessage PROC NEAR
    push ax bx dx si

    mov ah, 02h
    xor bh, bh
    mov dh, 5
    mov dl, 16
    int 10h

    mov ah, 0Eh
    xor bh, bh
    mov bl, 0Ah      
    lea si, msgMagicTerrain
PrintMagicLoop:
    lodsb
    or al, al
    jz EndMagic
    int 10h
    jmp PrintMagicLoop

EndMagic:
    pop si dx bx ax
    ret
DrawMagicMessage ENDP

; =========================================================
; DrawMissionHUD - HUD sin parpadeo (blanco y se limpia al ganar)
; =========================================================
DrawMissionHUD PROC NEAR
    push ax bx cx dx si

    ; ===== SI YA SE COMPLETÓ LA MISIÓN=====
    cmp missionDone, 1
    jne ContinueHUD

    mov ah, 02h
    xor bh, bh
    mov cx, 3               
    mov dh, 2               
ClearLoop:
    mov dl, 0
    int 10h
    mov ah, 0Ah             
    mov al, ' '             
    mov bh, 0
    mov bl, 0Fh             
    mov cx, 80              
    int 10h
    inc dh
    loop ClearLoop
    jmp EndHUD

ContinueHUD:
    ; ===== LÍNEA 1: ALERTA ROJA =====
    cmp countdownActive, 0
    je SkipAlert
    cmp countdownSecs, START_TIME
    jne SkipAlert

    mov ah, 02h
    xor bh, bh
    mov dh, 2
    mov dl, 10
    int 10h

    mov ah, 0Eh
    mov bl, 0Ch
    lea si, msgAlert
PrintAlert:
    lodsb
    or  al, al
    jz  SkipAlert
    int 10h
    jmp PrintAlert
SkipAlert:

    ; ===== LÍNEA 2: MISIÓN BLANCA =====
    mov ah, 02h
    xor bh, bh
    mov dh, 3
    mov dl, 8
    int 10h

    mov ah, 0Eh
    mov bl, 0Fh
    lea si, msgMission
PrintMission:
    lodsb
    or  al, al
    jz  Line3
    int 10h
    jmp PrintMission

Line3:
    ; ===== LÍNEA 3: TIEMPO Y GIRASOLES =====
    mov ah, 02h
    xor bh, bh
    mov dh, 4
    mov dl, 8
    int 10h

    mov ah, 0Eh
    mov bl, 0Ah
    lea si, msgTimerLabel
PrintTimerLabel:
    lodsb
    or  al, al
    jz  PrintTimeValue
    int 10h
    jmp PrintTimerLabel

PrintTimeValue:
    mov al, countdownSecs
    xor ah, ah
    mov bl, 10
    div bl                  
    mov bh, ah

    add al, '0'
    mov ah, 0Eh
    int 10h
    mov al, bh
    add al, '0'
    int 10h

    mov al, 's'
    int 10h
    mov al, ' '
    int 10h
    mov al, '-'
    int 10h
    mov al, ' '
    int 10h

    ; ===== MOSTRAR GIRASOLES =====
    lea si, msgDiamLabel
PrintGirasolLabel:
    lodsb
    or  al, al
    jz  PrintGirasolValue
    int 10h
    jmp PrintGirasolLabel

PrintGirasolValue:
    mov al, countGirasol
    add al, '0'
    mov ah, 0Eh
    int 10h
    mov al, '/'
    int 10h
    mov al, '6'
    int 10h

EndHUD:
    pop si dx cx bx ax
    ret
DrawMissionHUD ENDP
; =========================================================
; ClearMagicMessage
; Limpia el mensaje de tierra mágica (línea 5)
; =========================================================
ClearMagicMessage PROC NEAR
    push ax bx cx dx

    mov ah, 02h
    xor bh, bh
    mov dh, 5
    mov dl, 16
    int 10h

    mov cx, 45
    mov ah, 0Eh
    mov al, ' '
    xor bh, bh
    mov bl, 0Fh

ClrMsgLoop:               
    int 10h
    dec cx
    jnz ClrMsgLoop

    pop dx cx bx ax
    ret
ClearMagicMessage ENDP


; =========================================================
; UpdateCountdown – versión estable sin parpadeo
; =========================================================
UpdateCountdown PROC NEAR
    push ax bx es

    ; === Validaciones básicas ===
    cmp countdownActive, 0
    je EndUpdate
    cmp missionDone, 1
    je EndUpdate
    cmp gameOver, 1
    je EndUpdate


    xor ax, ax
    mov es, ax
    mov ax, es:[046Ch]
    mov bx, lastSecond
    sub ax, bx
    cmp ax, 18                 
    jb EndUpdate              

    ; === Actualizar tiempo base ===
    xor ax, ax
    mov es, ax
    mov ax, es:[046Ch]
    mov lastSecond, ax

    ; === Decrementar contador y actualizar HUD ===
    dec countdownSecs
    call DrawMissionHUD        

    ; === ¿Llegó a 0 segundos? ===
    cmp countdownSecs, 0
    jne EndUpdate
    mov countdownActive, 0
    mov gameOver, 1
    call DrawGameOverScreen

EndUpdate:
    pop es bx ax
    ret
UpdateCountdown ENDP

; =========================================================
; ClearKeyboardBuffer
; Limpia el buffer del teclado BIOS
; =========================================================
ClearKeyboardBuffer PROC NEAR
    push ax
ClearLoop_KB:
    mov ah, 01h        
    int 16h
    jz EndClear_KB    
    mov ah, 00h        
    int 16h
    jmp ClearLoop_KB  
EndClear_KB:
    pop ax
    ret
ClearKeyboardBuffer ENDP
; =========================================================
; CheckMissionComplete – Limpia HUD pero sigue el juego
; =========================================================
CheckMissionComplete PROC NEAR
    push ax

    cpm countdownActive, 0
    je EndCheckMission
    cmp missionDone, 1
    je EndCheckMission
    cmp gameOver, 1
    je EndCheckMission

    mov al, countGirasol
    cmp al, MISSION_GOAL
    jb EndCheckMission      

    ; ======= Misión completada =======
    mov missionDone, 1
    mov missionCompleted, 1    ; marca misión completada 
    mov countdownActive, 0

    ; Limpia las líneas del HUD
    call DrawMissionComplete

EndCheckMission:
    pop ax
    ret
CheckMissionComplete ENDP

; =========================================================
; DrawCountdownAlert - VERSIÓN SIN PARPADEO TOTAL
; Similar a DrawProgressText: no limpia toda la línea,
; solo escribe encima del texto existente.
; =========================================================
DrawCountdownAlert PROC NEAR
    push ax bx cx dx si

    ; limpiar líneas superiores 
    mov ah, 02h
    xor bh, bh
    mov dh, 2
    mov dl, 0
    int 10h
    mov cx, 80
    mov ah, 0Eh
    mov al, ' '
    xor bh, bh
    mov bl, 0Fh
ClearLine1:
    int 10h
    loop ClearLine1

    mov ah, 02h
    xor bh, bh
    mov dh, 3
    mov dl, 0
    int 10h
    mov cx, 80
ClearLine2:
    mov ah, 0Eh
    mov al, ' '
    int 10h
    loop ClearLine2

    ; ===== Línea 1: alerta roja =====
    mov ah, 02h
    xor bh, bh
    mov dh, 2
    mov dl, 10
    int 10h

    mov ah, 0Eh
    xor bh, bh
    mov bl, 0Ch
    lea si, msgAlert
PrintAlert_HUD:
    lodsb
    or  al, al
    jz  PrintSecs
    int 10h
    jmp PrintAlert_HUD

PrintSecs:
    mov ah, 0Eh
    mov bl, 0Ch
    mov al, '2'
    int 10h
    mov al, '0'
    int 10h
    mov al, ' '
    int 10h

    lea si, msgTimerLabel
PrintTime2:
    lodsb
    or  al, al
    jz  Line2
    int 10h
    jmp PrintTime2

Line2:
    mov ah, 02h
    xor bh, bh
    mov dh, 3
    mov dl, 8
    int 10h

    mov ah, 0Eh
    mov bl, 0Eh
    lea si, msgMission
PrintMission_HUD:
    lodsb
    or  al, al
    jz  EndAlert
    int 10h
    jmp PrintMission_HUD

EndAlert:
    pop si dx cx bx ax
    ret
DrawCountdownAlert ENDP

; =========================================================
; Pantalla de derrota
; DrawGameOverScreen (versión con "Presiona P")
; =========================================================
DrawGameOverScreen PROC NEAR
    push ax bx cx dx si

    ; Limpiar área de countdown
    mov ah, 02h
    xor bh, bh
    mov dh, 9
    mov dl, 0
    int 10h

    mov cx, 80         
    mov ah, 0Eh
    mov al, ' '
    xor bh, bh
    mov bl, 0Fh
ClearGO:
    int 10h
    loop ClearGO

    ; Mensaje de Game Over 
    mov ah, 02h
    xor bh, bh
    mov dh, 9
    mov dl, 8          
    int 10h

    mov ah, 0Eh
    xor bh, bh
    mov bl, 0Ch        
    lea si, msgGameOver
PrintGO:
    lodsb
    test al, al
    jz EndGO
    int 10h
    jmp PrintGO

EndGO:
    pop si dx cx bx ax
    ret
DrawGameOverScreen ENDP

; =========================================================
; DrawMissionComplete – limpia sólo las 3 líneas de HUD
; (modo gráfico, sin borrar pantalla ni salir del juego)
; =========================================================
DrawMissionComplete PROC NEAR
    push ax bx cx dx

    mov ah, 02h
    xor bh, bh
    mov dh, 2        
ClearLine:
    mov dl, 0
    int 10h

    mov cx, 80       
ClearChars:
    mov ah, 0Eh
    mov al, ' '
    mov bh, 0
    mov bl, 0Fh
    int 10h
    loop ClearChars

    inc dh
    cmp dh, 5         
    jbe ClearLine

    pop dx cx bx ax
    ret
DrawMissionComplete ENDP

END MAIN
