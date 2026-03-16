// =============================================================================
// MÓDULO 00 · Foundations — Cómo funciona iOS por dentro
// =============================================================================
// Lee esto antes de cualquier otro módulo.
// Todo lo demás (ARC, concurrencia, actores) tiene sentido a partir de aquí.
// =============================================================================

import Foundation


// MARK: - 1. PROCESO
//
// Cuando abres una app en iOS, el OS crea un PROCESO.
// Un proceso es un programa en ejecución con sus propios recursos:
//
//   ┌─────────────────────────────────────────────────────┐
//   │                   PROCESO (tu app)                  │
//   │                                                     │
//   │  ┌─────────┐  ┌─────────┐  ┌─────────────────────┐  │
//   │  │ Thread 1│  │ Thread 2│  │      Thread N       │  │
//   │  │ (main)  │  │(network)│  │   (background)      │  │
//   │  └─────────┘  └─────────┘  └─────────────────────┘  │
//   │                                                     │
//   │  ┌──────────────────────────────────────────────┐   │
//   │  │              HEAP (memoria compartida)       │   │
//   │  │  objetos, closures, arrays grandes...        │   │
//   │  └──────────────────────────────────────────────┘   │
//   └─────────────────────────────────────────────────────┘
//
// CLAVE: el heap es COMPARTIDO entre todos los threads del proceso.
// Esto es exactamente lo que crea los problemas de concurrencia.
// Si dos threads modifican el mismo objeto en el heap al mismo tiempo → CRASH.


// MARK: - 2. THREAD (Hilo)
//
// Un thread es la unidad mínima de ejecución que el OS puede planificar.
// El OS decide qué thread ejecuta en qué core en cada momento (scheduling).
//
// Un iPhone 16 tiene 6 cores de CPU.
// Esto significa que puede ejecutar 6 threads SIMULTÁNEAMENTE (verdadero paralelismo).
// Si hay más threads que cores → el OS los ROTA (context switching).
//
// Context switching tiene un coste:
//   · Guardar el estado del thread saliente (registros, program counter, stack pointer)
//   · Cargar el estado del thread entrante
//   · En iOS, un context switch cuesta ~1-10 microsegundos
//
// Con 1000 threads y 6 cores → 994 threads esperando, context switches constantes.
// Esto es el "thread explosion" que causaba GCD mal usado.
//
// CADA THREAD TIENE SU PROPIO STACK:
//
//   Thread 1 (main)          Thread 2
//   ┌──────────────┐         ┌──────────────┐
//   │  Stack       │         │  Stack       │
//   │  ──────────  │         │  ──────────  │
//   │  frame: f3() │         │  frame: g2() │
//   │  frame: f2() │         │  frame: g1() │
//   │  frame: f1() │         │  frame: g0() │
//   └──────────────┘         └──────────────┘
//         ↓ privado                ↓ privado
//
// Los stacks son PRIVADOS por thread. Por eso los structs en el stack
// son thread-safe: ningún otro thread puede acceder al stack de otro.
// El heap sí es compartido → necesita sincronización.


// MARK: - 3. EL MAIN THREAD y el RUN LOOP
//
// Cuando tu app arranca, iOS crea automáticamente el MAIN THREAD.
// Es el único thread autorizado para tocar la UI (UIKit, SwiftUI).
//
// ¿POR QUÉ solo el main thread puede tocar la UI?
// UIKit fue diseñado así deliberadamente — sus objetos (UIView, UILabel...)
// no son thread-safe. Acceder a ellos desde varios threads a la vez
// causaría corrupción de memoria. Apple tomó la decisión de diseño:
// "toda la UI va en un thread → problema resuelto por construcción".
//
// El main thread tiene algo especial: el RUN LOOP.
//
//   while (app no ha terminado) {
//       · procesa eventos de touch
//       · procesa timers
//       · ejecuta bloques pendientes (@MainActor, DispatchQueue.main)
//       · llama a los callbacks de layout/render de SwiftUI
//       · espera (durmiendo, sin consumir CPU)
//   }
//
// El Run Loop es lo que mantiene tu app "viva" esperando interacción.
// NUNCA bloquees el main thread — si tardas >16ms en un frame (60fps),
// el usuario ve un lag. Si tardas >8ms en 120fps (ProMotion), también.
//
// @MainActor en Swift es la abstracción moderna del Run Loop:
// garantiza que el código se ejecuta en el main thread, y el compilador
// lo verifica en tiempo de compilación.


// MARK: - 4. MEMORIA: STACK vs HEAP

//  ┌─────────────────────────────────────────────────────────────────┐
//  │                    MEMORIA DEL PROCESO                          │
//  │                                                                 │
//  │  ┌───────────┐  ← alto                                          │
//  │  │   Stack   │  Privado por thread. Tamaño fijo (~8MB main,     │
//  │  │  (rápido) │  ~512KB secundarios). LIFO automático.           │
//  │  │           │  Structs, parámetros, variables locales.         │
//  │  └───────────┘                                                  │
//  │       ↕ crece/decrece                                           │
//  │  ┌───────────┐                                                  │
//  │  │   Heap    │  Compartido. Tamaño dinámico (hasta la RAM).     │
//  │  │  (lento)  │  Clases, closures, arrays grandes, strings.      │
//  │  │           │  Necesita ARC para gestionar su ciclo de vida.   │
//  │  └───────────┘  ← bajo                                          │
//  │                                                                 │
//  │  [código de la app]  [variables globales/estáticas]             │
//  └─────────────────────────────────────────────────────────────────┘
//
// STACK — por qué es rápido:
//   · Solo mueve un puntero (stack pointer) para reservar/liberar
//   · Acceso secuencial → muy amigable con la caché de CPU
//   · Sin overhead de gestión de memoria
//
// HEAP — por qué es lento:
//   · Necesita buscar un hueco libre (malloc)
//   · Necesita sincronización entre threads (el heap es compartido)
//   · ARC añade operaciones de retain/release (atomic → costosas)
//   · Acceso no secuencial → peor rendimiento de caché


// MARK: - 5. GCD — La solución de Apple antes de Swift

// Grand Central Dispatch (2009) fue la respuesta de Apple al problema
// de gestionar múltiples threads sin que los desarrolladores crearan
// threads manualmente.
//
// GCD abstrae los threads en COLAS (DispatchQueue):
//
//   DispatchQueue.main          → cola serial, ejecuta en main thread
//   DispatchQueue.global()      → cola concurrente, threads del pool de GCD
//   DispatchQueue(label: "...")  → cola serial custom
//
// GCD mantiene un pool de threads del OS. Cuando haces:
//
//   DispatchQueue.global().async { trabajo }
//
// GCD toma un thread del pool (o crea uno nuevo si todos están ocupados)
// y ejecuta el bloque en ese thread.
//
// PROBLEMA: GCD puede crear muchos threads.
// Si haces 100 llamadas async simultáneas y cada una se bloquea esperando
// red → GCD crea 100 threads → thread explosion → presión de memoria,
// context switching masivo → peor rendimiento que si fuera secuencial.
//
// Además, el compilador no sabe nada de GCD:
//   · No puede verificar que actualices la UI en el main thread
//   · No puede detectar data races en el heap compartido
//   · Los bugs de threading son invisibles hasta runtime (y difíciles de reproducir)


// MARK: - 6. SWIFT CONCURRENCY — El modelo moderno

// Swift 5.5 (2021) introdujo un modelo completamente diferente.
//
// EL COOPERATIVE THREAD POOL:
//   · Exactamente N threads, donde N ≈ número de cores de CPU
//   · En un iPhone 16 con 6 cores → ~6 threads. Nunca más.
//   · Elimina el thread explosion por diseño
//
// En lugar de BLOQUEAR un thread esperando, las tareas se SUSPENDEN:
//
//   GCD (blocking):
//   Thread ──── trabajo ──── BLOQUEADO esperando red ──── sigue ────▶
//               (thread ocupado, no hace nada útil mientras espera)
//
//   Swift async/await (suspension):
//   Thread ──── trabajo ──── SUSPENDE, guarda estado ──── libre ────▶
//                                                    ↓
//                                          Thread libre para otra Task
//                                                    ↓
//                            ← reanuda cuando llega la respuesta
//
// El estado de la función suspendida se guarda en el HEAP (no en el stack).
// Por eso async/await tiene un pequeño overhead de heap allocation —
// pero es mucho mejor que crear threads del OS.
//
// ACTORES:
//   · Resuelven el problema del heap compartido
//   · Garantizan que solo una tarea accede al estado del actor a la vez
//   · El compilador lo verifica en tiempo de compilación (Swift 6)
//   · Son como "serial queues de GCD pero con garantías del compilador"


// MARK: - 7. CONEXIÓN CON LO QUE YA SABES

// Ahora todo cobra sentido:
//
// "¿Por qué struct en el stack es más rápido que class en el heap?"
//   → El stack es privado, sin sincronización, operación de un puntero.
//     El heap es compartido, necesita ARC (operaciones atómicas = costosas).
//
// "¿Por qué @MainActor existe?"
//   → Porque el main thread es el único autorizado para UI (decisión de diseño
//     de UIKit). @MainActor hace que el compilador lo garantice.
//
// "¿Por qué Swift 6 es más estricto con concurrencia?"
//   → Porque el heap es compartido entre threads y los data races son
//     bugs reales y graves. Swift 6 los detecta en compilación.
//
// "¿Por qué actor reentrancy es un problema?"
//   → Porque el actor suspende en cada await, y mientras está suspendido
//     otro task puede modificar el heap compartido del actor.
//     (Lo veremos en detalle en Módulo 02)


// MARK: - RESUMEN VISUAL

//  ANTES (GCD):
//  ┌────────────────────────────────────────────────┐
//  │  Core 1  │  Core 2  │  Core 3  │  Core 4-6     │
//  │ Thread 1 │ Thread 2 │ Thread 3 │  Idle         │
//  │ (ocupado │ (espera  │ (espera  │               │
//  │  100%)   │  red)    │  disco)  │               │
//  │                                                │
//  │  + Thread 4, 5, 6... creados para más trabajo  │
//  │  = Thread explosion, context switches, lento   │
//  └────────────────────────────────────────────────┘
//
//  AHORA (Swift Concurrency):
//  ┌────────────────────────────────────────────────┐
//  │  Core 1  │  Core 2  │  Core 3  │  Core 4-6     │
//  │ Thread 1 │ Thread 2 │ Thread 3 │ Threads 4-6   │
//  │ Task A   │ Task C   │ Task E   │ Tasks F,G,H   │
//  │ (Task B  │ (Task D  │          │               │
//  │ suspensa)│ suspensa)│          │               │
//  │                                                │
//  │  N threads fijos. Tasks suspensas no ocupan    │
//  │  threads. El pool siempre está al 100% útil.   │
//  └────────────────────────────────────────────────┘


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum Foundations
// =============================================================================

enum Foundations {

    // MARK: EJ 1 — ⭐ Conceptual
    // ¿Cuántos stacks hay en una app iOS que tiene 4 threads activos?
    // ¿Son accesibles entre ellos?


    // MARK: EJ 2 — ⭐⭐ Conceptual
    // Un compañero te dice: "usé DispatchQueue.global().async para hacer
    // 500 descargas en paralelo y la app se ralentizó muchísimo".
    // ¿Qué pasó y cómo lo arreglarías con Swift moderno?


    // MARK: EJ 3 — ⭐⭐ Conceptual
    // ¿Por qué este código puede crashear en producción aunque funcione en pruebas?
    // (No necesitas saber GCD — razona desde lo que sabes de heap y threads)

    static func ej3_dangerous() {
        // Imagina que esto se llama desde dos threads distintos al mismo tiempo:
        var sharedArray: [Int] = []

        // Thread A hace esto:
        sharedArray.append(1)

        // Thread B hace esto al mismo tiempo:
        sharedArray.append(2)

        // ¿Cuál es el problema fundamental?
        print(sharedArray)
    }


    // MARK: EJ 4 — ⭐⭐⭐ Conecta los conceptos
    // Explica con tus palabras por qué el struct siendo un value type
    // lo hace más seguro en un contexto multi-thread que una class.
    // ¿En qué caso concreto un struct DEJA de ser seguro entre threads?


    // MARK: EJ 5 — ⭐⭐⭐ Run Loop
    // ¿Qué le pasa a la UI si ejecutas esto en el main thread?
    // ¿Por qué? ¿Cómo lo arreglarías?

    static func ej5_problematic() {
        // Imagina que esto se llama desde un botón de la UI:
        Thread.sleep(forTimeInterval: 3.0)  // espera 3 segundos
        print("Listo")
    }

}
