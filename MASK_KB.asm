[BITS 16]
[ORG 0x100]

start:
    ; Saltar las variables para que la CPU no intente ejecutarlas
    jmp principal

    ; Variables localizadas al inicio de forma segura
    msg_mask    db "IRQ1 enmascarado (teclado deshabilitado por 3s)...$"
    msg_unmask  db 0Dh, 0Ah, "IRQ1 restaurado. Teclado activo.$"

principal:
    ; 1. Leer el IMR actual del PIC maestro (Puerto 21h)
    in al, 21h
    push ax             ; Guardar la máscara original en la pila

    ; 2. Enmascarar la línea IRQ1 (Teclado)
    or al, 02h 
    out 21h, AL         ; Enviar nueva máscara al PIC

    ; Mostrar mensaje de bloqueo
    mov ah, 09h
    mov dx, msg_mask
    int 21h

    ; 3. Esperar ~3 segundos usando el Timer del BIOS (INT 1Ah)
    mov ah, 00h
    int 1Ah             ; Retorna los ticks actuales en CX:DX
    mov bx, dx
    add bx, 55          ; Calcular tick objetivo (actual + 55)

.wait:
    mov ah, 00h
    int 1Ah
    cmp dx, bx          ; ¿Ya llegamos al tick objetivo?
    jl .wait            ; Si es menor, seguir esperando en bucle

    ; 4. Restaurar el IMR original desde la pila
    pop ax
    out 21h, al         ; Devolver el estado original al PIC
    
    ; Mostrar mensaje de restauración
    mov ah, 09h
    mov dx, msg_unmask
    int 21h

    ; 5. Terminar programa de forma limpia regresando a DOS
    mov ah, 4Ch
    int 21h