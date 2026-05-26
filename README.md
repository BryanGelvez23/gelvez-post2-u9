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