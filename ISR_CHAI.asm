[BITS 16]
[ORG 0x100]

start:
    ; 1. Guardar vector original de la INT 09h
    mov ax, 3509h             ; AH=35h (Get Vector), AL=09h
    int 21h                   ; Retorna ES:BX = Dirección original
    mov [old_isr], bx
    mov [old_isr+2], es

    ; 2. Instalar el ISR propio
    push ds
    mov ax, cs
    mov ds, ax
    mov dx, mi_isr            ; DS:DX -> Dirección de nuestra rutina
    mov ax, 2509h             ; AH=25h (Set Vector), AL=09h
    int 21h
    pop ds
    sti                       ; Habilitar interrupciones de forma segura

    ; 3. Bucle de espera activa hasta llegar a 5 pulsaciones
.esperar:
    mov ax, [contador]
    cmp ax, MAX_KEYS
    jl .esperar               ; Si es menor a 5, seguir esperando

    ; 4. Restaurar el handler original inmediatamente (Fase Crítica)
    cli                       ; Deshabilitar interrupciones temporalmente
    lds dx, [old_isr]         ; Cargar DS:DX con el puntero original
    mov ax, 2509h             ; Restaurar INT 09h original del BIOS
    int 21h
    sti                       ; Volver a habilitar interrupciones

    ; 5. Mensaje de finalización y salida limpia a DOS
    mov ah, 09h
    mov dx, msg_fin
    int 21h

    mov ah, 4Ch
    int 21h

; ─── RUTINA DE SERVICIO DE INTERRUPCIÓN (ISR) ───────────────────────
mi_isr:
    push ax
    push dx
    push ds
    
    mov ax, cs
    mov ds, ax                ; Sincronizar el segmento de datos

    ; Leer el puerto de datos del teclado para limpiar el buffer
    in al, 60h

    ; Mostrar mensaje en pantalla
    mov ah, 09h
    mov dx, msg_tecla
    int 21h

    ; Incrementar el contador de pulsaciones
    inc word [contador]

    ; Enviar EOI (End of Interrupt) al PIC maestro (Puerto 20h)
    mov al, 20h
    out 20h, al

    pop ds
    pop dx
    pop ax
    iret                      ; Retornar de la interrupción

contador    dw 0
MAX_KEYS    equ 5
old_isr     dd 0
msg_tecla   db 0Dh, 0Ah, "Tecla detectada por ISR propio$"
msg_fin     db 0Dh, 0Ah, "ISR restaurado. Fin del programa.$"