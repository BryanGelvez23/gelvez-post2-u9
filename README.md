# Arquitectura de Computadores
## Unidad 9: Entrada y Salida Avanzada (Post-Contenido 2)

Este repositorio contiene la implementación práctica de Rutinas de Servicio de Interrupción (ISR) personalizadas en la arquitectura x86 utilizando **NASM** sobre el emulador **DOSBox**. A diferencia del paradigma de consulta continua (*Polling*), en este laboratorio se implementa el control conducido por interrupciones de hardware mediante la manipulación del Controlador Programable de Interrupciones (PIC 8259A).

---

## Objetivos de la Actividad
* Implementar una Rutina de Servicio de Interrupción (ISR) personalizada que intercepte y reemplace temporalmente el manejador del **IRQ1** (Teclado).
* Programar el **PIC 8259A** maestro a través de sus puertos de E/S para enmascarar y desenmascarar interrupciones por hardware de forma segura.
* Desarrollar técnicas de encadenamiento de interrupciones (*Interrupt Chaining*) para preservar el flujo operativo del sistema operativo anfitrión.

---

## Especificaciones del PIC 8259A y el Vector IRQ1
* **Mapeo de Vectores:** En modo real de DOS, el PIC maestro traduce las líneas IRQ 0-7 a los vectores de interrupción de la CPU `08h` a `0Fh`. La línea física del teclado (**IRQ1**) corresponde de manera estricta a la **`INT 09h`**.
* **Registro de Máscara de Interrupción (IMR - Puerto `21h`):** Registro de lectura/escritura donde cada bit activa (`1`) o desactiva (`0`) la máscara de una IRQ. El Bit 1 comanda la línea IRQ1.
* **Fin de Interrupción (EOI - Puerto `20h`):** Señal obligatoria de fin de ciclo (`20h`) enviada al registro de comandos del PIC al término de una ISR para desbloquear la prioridad de hardware.

---

## Mecanismos de Bajo Nivel

### 1. Funcionamiento de cada ISR (Interrupt Service Routine)
Las Rutinas de Servicio de Interrupción diseñadas operan de forma asíncrona al flujo principal de la CPU. Cuando el hardware periférico (teclado) genera un evento, el procesador suspende la ejecución actual, guarda los registros en la pila (`FLAGS`, `CS`, `IP`) y salta a la dirección del controlador personalizado:

* **En `ISR_KB.ASM`:** La rutina toma el control absoluto. Realiza un aislamiento forzado al leer el puerto `60h` (limpiando el buffer físico del chip 8042), procesa el incremento de una variable en memoria, imprime un mensaje mediante la interrupción de video de DOS y envía de manera mandatoria la señal **EOI (End Of Interrupt - `20h`)** al puerto de comandos `20h` del PIC maestro. Esto le notifica al controlador de interrupciones que la línea queda liberada para atender futuros eventos de hardware. Finalmente, finaliza con `IRET` para restaurar el estado del procesador.
* **En `MASK_KB.ASM`:** No se altera la ISR, sino que se modifica el registro de máscara (**IMR**). Al escribir en el puerto `21h` el bit correspondiente a la línea **IRQ1** en estado `1`, las señales eléctricas procedentes del teclado quedan bloqueadas a nivel de compuerta lógica dentro del integrado del PIC, impidiendo que la CPU sea interrumpida.

---

### 2. Instalación y Restauración del Vector de Interrupción
Modificar directamente la Tabla de Vectores de Interrupción (IVT) en la dirección física baja `0000:0024h` puede provocar condiciones de carrera si ocurre una interrupción en medio de la escritura de los 4 bytes del puntero (*Far Pointer*). Por ello, se utilizaron de manera estricta los servicios estandarizados y seguros de la **INT 21h de DOS**:

* **Fase de Lectura/Guardado (`AH = 35h`):** Se invoca pasando en el registro `AL` el número de interrupción deseado (`09h`). DOS accede de forma segura a la IVT y retorna en el par de registros `ES:BX` la dirección segmentada original (`Segmento:Offset`) del manejador nativo del BIOS. Esta dirección se almacena en una variable de tipo doble palabra (`dd`) en la sección de datos.
* **Fase de Modificación/Instalación (`AH = 25h`):** Se configura pasando en `AL` el vector objetivo (`09h`) y en el par `DS:DX` el puntero hacia nuestra función personalizada (`mi_isr`). Al ejecutarse, DOS actualiza la IVT atómicamente. Se habilita inmediatamente la bandera de interrupciones con la instrucción `STI`.
* **Fase de Restauración (`AH = 25h`):** Al cumplirse la condición de salida en el lazo principal, se deshabilitan temporalmente las interrupciones con `CLI`. Se cargan los registros `DS:DX` con los valores salvados previamente mediante la instrucción `LDS DX, [old_isr]` y se invoca de nuevo el servicio de DOS para dejar el sistema en su estado operativo idéntico al original antes de invocar la función de salida `INT 21h / AH=4Ch`.

---

### 3. Mecánica del Encadenamiento de Interrupciones (Chaining)
El encadenamiento implementado en `ISR_CHAI.ASM` resuelve el problema del consumo exclusivo de interrupciones. En lugar de finalizar la ISR propia limpiando los buffers y emitiendo el comando `EOI`, se realiza una transferencia de control delegada hacia el manejador original del sistema.

Para lograrlo, se emula el comportamiento exacto de una interrupción de hardware mediante software:
1.  **`PUSHF` (Push Flags):** Se introducen los bits de estado actuales de la CPU en el Stack, ya que el manejador original espera que los flags hayan sido guardados como si una instrucción `INT` real hubiera ocurrido.
2.  **`CALL FAR [cs:old_isr]`:** Realiza un salto lejano direccionando de forma indirecta hacia los 4 bytes salvados. El prefijo `cs:` es obligatorio para asegurar que el procesador busque el puntero en el segmento de código actual.
3.  **Delegación Completa:** El código original del BIOS toma el control, lee el puerto `60h`, gestiona el eco de caracteres en la pantalla, coloca la tecla en la cola circular del sistema operativo y despacha la señal de control `EOI` al PIC.
4.  **`IRET` final:** Una vez que el handler original termina, su propia instrucción `IRET` devuelve el control a nuestro programa de forma transparente. Esto permite implementar rutinas concurrentes que auditan o extienden el comportamiento del hardware sin alterar la estabilidad del entorno operativo.

---

## Compilación y Ejecución General
Para generar los ejecutables planos de DOS (`.COM`) libres de desbordamientos de memoria y colapsos de segmento de código, compile utilizando:

```bash
nasm -f bin <ARCHIVO>.ASM -o <ARCHIVO>.COM

Documentación de Checkpoints de Verificación
Checkpoint 1: Módulo ISR_KB.ASM (ISR Personalizada)
Propósito: Intercepta la INT 09h modificando la Tabla de Vectores de Interrupción (IVT) por medio de los servicios 35h y 25h de la INT 21h. Captura de manera directa el puerto de datos 60h y procesa 5 pulsaciones antes de restaurar el vector original.

Resultado Técnico: Validado con éxito. Para asegurar que la CPU no intente ejecutar las cadenas de texto ASCII como instrucciones válidas (lo que provocaría violaciones del puntero CS:IP o excepciones de lectura ilegal tipo Illegal read), la estructura del código fue refactorizada moviendo las declaraciones de datos al extremo final, posterior a la instrucción de salida INT 21h / AH=4Ch. El programa cuenta de manera exacta las 5 interrupciones imprimiendo el mensaje en pantalla y revierte el control del vector al BIOS limpiamente.

Checkpoint 2: Módulo MASK_KB.ASM (Enmascaramiento de IRQ1)
Propósito: Deshabilitar temporalmente el hardware del teclado a nivel de controlador lógico. Aplica una máscara binaria OR AL, 02h sobre el puerto 21h (IMR) e implementa un retardo preciso de ~3 segundos (55 ticks de reloj) mediante el temporizador del sistema (INT 1Ah).

Resultado Técnico: Validado con éxito. Durante el intervalo de ejecución, el PIC maestro descarta cualquier señal eléctrica proveniente de la línea física del teclado. Las pulsaciones de teclas realizadas por el usuario no generan eco ni eventos en pantalla, demostrando el aislamiento de hardware. Al expirar los 55 ticks del temporizador, la máscara original almacenada en la pila se restaura en el puerto 21h devolviendo la terminal a su comportamiento operativo estándar.

Checkpoint 3: Módulo ISR_CHAI.ASM (Encadenamiento de Interrupciones)
Propósito: Implementar la técnica de Interrupt Chaining. En lugar de consumir la interrupción de teclado de forma exclusiva, la ISR propia registra el evento en un contador interno y, acto seguido, cede el flujo de ejecución al manejador nativo del sistema operativo simulando una instrucción INT a través de las instrucciones PUSHF y CALL FAR [old_isr].

Resultado Técnico: Validado con éxito. El programa demuestra la coexistencia de ambos procesos de software en paralelo: la ISR propia captura y notifica la detección en segundo plano incrementando la variable contador, mientras que el subsistema de video y entrada de DOSBox procesa la tecla de forma ordinaria, manteniendo activo el eco en pantalla y la entrada de texto tradicional sin congelamientos de la máquina virtual.
