// =============================================================================
// MÓDULO 02 · Concurrencia — Tasks
// =============================================================================
// THEORY.md → sección "Task"
// Prerequisito: 01_AsyncAwait.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿QUÉ ES UNA TASK?
//
// Una Task es la unidad mínima de trabajo concurrente en Swift.
// Es el equivalente moderno de un Thread, pero:
//   · No bloquea un thread del OS — se suspende (suspension, no blocking)
//   · Tiene un ciclo de vida gestionado (cancellación, prioridad, jerarquía)
//   · El compilador puede razonar sobre ella (Sendable, actor isolation)
//
// Hay dos formas de crear una Task no estructurada:
//   · Task.init      → hereda actor context y prioridad del creador
//   · Task.detached  → sin herencia, completamente independiente


// MARK: - CONCEPTO 1: Task.init — herencia de contexto

// La herencia de actor context es la diferencia más importante
// entre Task.init y Task.detached, y la más preguntada en entrevistas.

@MainActor
class ButtonHandler {

    func onTap() {
        // Estamos en @MainActor (contexto del botón)

        Task {
            // Task.init HEREDA @MainActor del contexto creador.
            // Esta tarea corre en el main actor.
            // Puede acceder a propiedades @MainActor sin await.
            await doWork()
            updateUI()  // ✅ seguro — seguimos en @MainActor
        }

        Task.detached {
            // Task.detached NO hereda nada.
            // Corre en el cooperative thread pool genérico.
            await doWork()
            // updateUI()  ← ❌ error Swift 6: acceso a @MainActor desde nonisolated
        }
    }

    func updateUI() { /* actualiza la UI */ }
}

func doWork() async {
    try? await Task.sleep(for: .milliseconds(100))
}


// MARK: - CONCEPTO 2: Prioridades de Task

// Las prioridades afectan al orden en que el runtime ejecuta las tasks
// cuando hay más trabajo del que los threads pueden manejar.
// NO son garantías absolutas — son hints para el scheduler.

func demoPriorities() {
    // Prioridades de mayor a menor:
    Task(priority: .userInitiated) {
        // El usuario está esperando este resultado directamente
        // Ej: respuesta a un tap, carga de pantalla principal
    }

    Task(priority: .utility) {
        // Trabajo que el usuario sabe que ocurre pero no espera inmediatamente
        // Ej: descarga de contenido en background, indexación
    }

    Task(priority: .background) {
        // El usuario no sabe que esto ocurre
        // Ej: sync, limpieza de caché, prefetch
    }

    // Si no especificas prioridad, hereda la del contexto creador (Task.init)
    // o usa .medium por defecto (Task.detached)
}


// MARK: - CONCEPTO 3: Priority Escalation
//
// Si una task de alta prioridad hace await en una task de baja prioridad,
// el runtime ELEVA la prioridad de la task baja automáticamente.
// Esto previene priority inversion — el problema clásico de sistemas concurrentes
// donde una task importante espera a una sin importancia.

func demoPriorityEscalation() async {
    let lowPriorityTask = Task(priority: .background) {
        try? await Task.sleep(for: .seconds(1))
        return 42
    }

    // Esta task de alta prioridad espera a la de baja prioridad.
    // El runtime eleva .background → .userInitiated automáticamente.
    let result = await lowPriorityTask.value
    print(result)
}


// MARK: - CONCEPTO 4: Task.value — esperar el resultado

func demoTaskValue() async {
    // Task devuelve un handle que puedes usar para:
    //   · Esperar el resultado: await task.value
    //   · Cancelar: task.cancel()
    //   · Comprobar si está cancelada: task.isCancelled

    let task = Task {
        try? await Task.sleep(for: .milliseconds(100))
        return "resultado"
    }

    // Hacer otro trabajo mientras tanto...
    print("trabajando...")

    // Esperar el resultado cuando lo necesitemos:
    let result = await task.value
    print(result as Any)
}


// MARK: - CONCEPTO 5: TaskLocal — datos contextuales por Task
//
// TaskLocal es el equivalente a thread-local storage pero para Tasks.
// Permite pasar información implícita a través de la jerarquía de tasks
// sin necesidad de pasarla como parámetros explícitos.
//
// Caso de uso típico: request ID en un servidor, trace ID para logging.

enum RequestContext {
    @TaskLocal static var requestID: String = "sin-id"
}

func handleRequest() async {
    // El valor de requestID es "sin-id" aquí

    await RequestContext.$requestID.withValue("req-abc-123") {
        // Dentro de este scope y en todas las tasks hijas,
        // requestID es "req-abc-123"
        await processRequest()
    }

    // Aquí vuelve a ser "sin-id"
}

func processRequest() async {
    // No necesita recibir requestID como parámetro
    print("Procesando: \(RequestContext.requestID)")  // "req-abc-123"

    // Las tasks hijas también lo heredan:
    Task {
        print("Task hija: \(RequestContext.requestID)")  // "req-abc-123"
    }
}


// MARK: - CONCEPTO 6: Structured vs Unstructured concurrency
//
// Task.init y Task.detached son UNSTRUCTURED (no estructuradas):
//   · La task puede vivir más tiempo que el scope que la creó
//   · No hay cancelación automática si el padre termina
//   · No hay propagación automática de errores
//
// async let y TaskGroup son STRUCTURED (estructuradas):
//   · La task NO puede vivir más que su scope padre
//   · Si el padre se cancela, los hijos se cancelan automáticamente
//   · Los errores se propagan hacia arriba
//
// Cuándo usar cada una:
//   Unstructured → desde código síncrono (handlers de botón, init)
//   Structured   → cuando lanzas tareas desde código async y quieres
//                  que su lifetime esté ligado al tuyo

func demoUnstructured() {
    // Desde código síncrono — no hay otra opción que Task.init:
    Task {
        await doWork()
        // Esta task puede seguir corriendo aunque la función haya retornado
    }
    // La función retorna aquí, pero la Task sigue viva
}

func demoStructured() async {
    // Desde código async — preferred:
    async let result = doWork()  // structured: lifetime ligado a esta función
    await result
    // Al salir de la función, si result no ha terminado, se cancela
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum Tasks
// =============================================================================

enum Tasks {

    // MARK: EJ 1 — ⭐⭐ Task.init vs Task.detached
    // ¿Cuál es la diferencia de comportamiento entre taskA y taskB?
    // ¿En qué actor/thread corre cada uno?

    @MainActor
    static func ej1() {
        Task {
            // taskA: ¿dónde corre?
            print("taskA: \(Thread.isMainThread)")
        }

        Task.detached {
            // taskB: ¿dónde corre?
            print("taskB: \(Thread.isMainThread)")
        }
    }


    // MARK: EJ 2 — ⭐⭐ Prioridad heredada
    // ej2() se llama desde un contexto .userInitiated.
    // ¿Qué prioridad tiene la Task creada dentro? ¿Y Task.detached?

    static func ej2() async {
        // Este contexto tiene prioridad .userInitiated

        let taskA = Task {
            Task.currentPriority  // ¿cuál es?
        }

        let taskB = Task.detached {
            Task.currentPriority  // ¿cuál es?
        }

        let prioA = await taskA.value
        let prioB = await taskB.value
        print(prioA, prioB)
    }


    // MARK: EJ 3 — ⭐⭐⭐ Task.value y paralelismo
    // ¿Este código ejecuta work1 y work2 en paralelo o secuencial?
    // ¿Cuánto tarda aproximadamente?

    static func work(_ name: String) async -> String {
        try? await Task.sleep(for: .milliseconds(300))
        return name
    }

    static func ej3() async {
        let t1 = Task { await work("uno") }
        let t2 = Task { await work("dos") }

        let r1 = await t1.value
        let r2 = await t2.value
        print(r1, r2)
    }


    // MARK: EJ 4 — ⭐⭐⭐ ¿Cuándo usar Task.detached?
    // Tienes una app con @MainActor por defecto (como este proyecto).
    // Necesitas procesar un fichero grande en background sin bloquear la UI.
    // ¿Usarías Task.init o Task.detached? ¿Por qué?
    // Escribe el código correcto.

    static func ej4() {
        // Tu implementación aquí
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: ¿qué imprime este código?
    // Razona el output teniendo en cuenta herencia de actor y @MainActor default.

    static func ej5() {
        print("1")

        Task {
            print("2")
            await Task.yield()
            print("3")
        }

        Task.detached {
            print("4")
        }

        print("5")
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: taskA → true (main thread). Hereda @MainActor del contexto creador.
//        taskB → false. Task.detached no hereda nada, corre en el cooperative pool.
//
// EJ 2: taskA → .userInitiated (hereda del contexto padre con Task.init)
//        taskB → .medium (Task.detached no hereda prioridad, usa .medium por defecto)
//
// EJ 3: PARALELO. t1 y t2 se lanzan antes de cualquier await.
//        Ambas tasks corren concurrentemente desde el momento de creación.
//        Tarda ~300ms (no 600ms) — las dos duermen a la vez.
//        El await t1.value solo espera el resultado, no detiene t2.
//
// EJ 4: Task.detached es mejor aquí.
//        Con Task.init en un proyecto @MainActor-by-default, la task hereda
//        @MainActor y el procesamiento pesado bloquearía la UI (aunque uses await,
//        el trabajo en sí correría en el main actor).
//        Task.detached escapa del actor, corre en el cooperative pool en background.
//
//        let data = try await Task.detached(priority: .utility) {
//            try processFile()  // corre fuera de @MainActor
//        }.value
//        await updateUI(with: data)  // vuelve a @MainActor para UI
//
// EJ 5: El orden GARANTIZADO es: 1, 5 primero (código síncrono).
//        Luego 2 y 4 en orden no determinístico (ambas tasks empiezan).
//        Luego 3 (después del yield de la primera task).
//        Posible output: 1, 5, 2, 4, 3  o  1, 5, 4, 2, 3
//        Task.yield() cede el control al scheduler — 3 siempre es lo último.
