// =============================================================================
// MÓDULO 02 · Concurrencia — Cancelación de Tasks
// =============================================================================
// THEORY.md → sección "Cancelación cooperativa"
// Prerequisito: 02_Tasks.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿POR QUÉ cancelación cooperativa?
//
// En sistemas con threads del OS, podrías hacer Thread.kill() para
// matar un thread desde fuera. Esto es peligroso:
//   · El thread puede estar a mitad de una operación crítica
//   · Los recursos (ficheros, locks, conexiones) quedarían sin cerrar
//   · Corrupción de memoria garantizada
//
// Swift usa cancelación COOPERATIVA:
//   · task.cancel() activa un FLAG en la task (no la mata)
//   · La task es RESPONSABLE de revisar ese flag y terminar limpiamente
//   · Puede liberar recursos, cerrar conexiones, antes de salir
//
// Las APIs del sistema (URLSession, Task.sleep, etc.) ya respetan
// la cancelación automáticamente — lanzan CancellationError cuando se cancelan.


// MARK: - CONCEPTO 1: task.cancel() y Task.isCancelled

func demoCancellationFlag() async {
    let task = Task {
        // Simula un procesamiento largo con chunks
        for i in 0..<100 {
            // Comprobar cancelación en cada iteración del bucle
            if Task.isCancelled {
                print("Cancelado en iteración \(i) — limpiando...")
                // Aquí limpiarías recursos antes de salir
                return
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
        print("Completado")
    }

    try? await Task.sleep(for: .milliseconds(50))
    task.cancel()  // activa el flag — la task lo detectará en la próxima iteración

    await task.value
}


// MARK: - CONCEPTO 2: try Task.checkCancellation()
//
// Es el equivalente de Task.isCancelled pero que LANZA CancellationError.
// Más conveniente cuando tu función ya es throws — el error se propaga solo.

func processItems(_ items: [String]) async throws -> [String] {
    var results: [String] = []

    for item in items {
        // checkCancellation lanza CancellationError si la task está cancelada
        // El error se propaga hacia arriba automáticamente
        try Task.checkCancellation()

        let processed = item.uppercased()
        results.append(processed)
        try await Task.sleep(for: .milliseconds(10))
    }

    return results
}

// Task.isCancelled    → devuelve Bool, no lanza. Tú decides qué hacer.
// Task.checkCancellation() → lanza CancellationError. Más conveniente con throws.
// Cuándo usar cada uno:
//   · checkCancellation si quieres propagación automática del error
//   · isCancelled si necesitas limpiar recursos antes de salir (sin lanzar)


// MARK: - CONCEPTO 3: withTaskCancellationHandler
//
// A veces necesitas ejecutar código de limpieza INMEDIATAMENTE cuando
// se cancela la task, no en el próximo punto de checkCancellation.
// Caso típico: cancelar una petición de red en vuelo.

func fetchWithCancellation(url: URL) async throws -> Data {
    // withTaskCancellationHandler permite registrar un handler que se ejecuta
    // INMEDIATAMENTE cuando la task es cancelada (incluso mientras está suspendida)
    return try await withTaskCancellationHandler {
        // Operación principal
        let (data, _) = try await URLSession.shared.data(from: url)
        return data

    } onCancel: {
        // Este bloque se ejecuta SINCRÓNICAMENTE cuando task.cancel() es llamado
        // Incluso si la operación principal está suspendida esperando la red
        // IMPORTANTE: onCancel es nonisolated — no puedes hacer await aquí
        URLSession.shared.invalidateAndCancel()
        print("Petición cancelada — conexión cerrada")
    }
}


// MARK: - CONCEPTO 4: Cancelación se propaga a tasks hijas
//
// En concurrencia estructurada (async let, TaskGroup), si el padre
// se cancela, TODOS los hijos se cancelan automáticamente.
// Esto es una ventaja clave sobre Task.init (unstructured).

func fetchMultiple(urls: [URL]) async throws -> [Data] {
    try await withThrowingTaskGroup(of: Data.self) { group in
        for url in urls {
            group.addTask {
                // Si el grupo (padre) se cancela, esta task también se cancela
                try await URLSession.shared.data(from: url).0
            }
        }

        var results: [Data] = []
        for try await data in group {
            results.append(data)
        }
        return results
    }
    // Si cualquier task lanza error → el grupo cancela todas las demás → limpio
}


// MARK: - CONCEPTO 5: Task.sleep respeta cancelación

func demoSleepCancellation() async {
    let task = Task {
        do {
            print("Durmiendo 10 segundos...")
            try await Task.sleep(for: .seconds(10))
            print("Desperté")  // no se ejecuta si se cancela
        } catch is CancellationError {
            print("Sleep interrumpido por cancelación")
        } catch {
            print("Otro error: \(error)")
        }
    }

    try? await Task.sleep(for: .milliseconds(100))
    task.cancel()  // Task.sleep lanza CancellationError inmediatamente

    await task.value
    // Output: "Durmiendo 10 segundos..." → "Sleep interrumpido por cancelación"
}


// MARK: - CONCEPTO 6: Cancelación ya activa al crear la Task
//
// Si creas una Task dentro de un contexto ya cancelado,
// la nueva Task nace con el flag de cancelación activado.

func demoInheritedCancellation() async {
    let parent = Task {
        parent.cancel()  // cancela la task padre

        let child = Task {
            // Esta task nace cancelada (hereda el estado del padre)
            print("¿Cancelada al nacer?", Task.isCancelled)  // true
        }
        await child.value
    }
    // No funciona directamente así — es ilustrativo del concepto
    _ = parent
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum Cancellation
// =============================================================================

enum Cancellation {

    // MARK: EJ 1 — ⭐⭐ ¿Se cancela?
    // ¿Imprime "completado" o "cancelado"? ¿Por qué?

    static func ej1() async {
        let task = Task {
            try await Task.sleep(for: .seconds(10))
            print("completado")
        }

        task.cancel()
        try? await task.value
    }


    // MARK: EJ 2 — ⭐⭐ isCancelled vs checkCancellation
    // ¿Cuál es la diferencia de comportamiento entre estas dos implementaciones?

    static func processA(items: [Int]) async -> [Int] {
        var result: [Int] = []
        for item in items {
            if Task.isCancelled { return result }
            result.append(item * 2)
        }
        return result
    }

    static func processB(items: [Int]) async throws -> [Int] {
        var result: [Int] = []
        for item in items {
            try Task.checkCancellation()
            result.append(item * 2)
        }
        return result
    }


    // MARK: EJ 3 — ⭐⭐⭐ ¿Cuándo se ejecuta onCancel?
    // ¿En qué momento exacto se ejecuta el bloque onCancel?
    // ¿Puede hacer await dentro de onCancel?

    static func ej3() async {
        let task = Task {
            try await withTaskCancellationHandler {
                print("A — iniciando operación larga")
                try await Task.sleep(for: .seconds(10))
                print("B — operación completada")
            } onCancel: {
                print("C — onCancel ejecutado")
            }
        }

        try? await Task.sleep(for: .milliseconds(100))
        print("D — cancelando")
        task.cancel()
        try? await task.value
        print("E — fin")
        // ¿Cuál es el orden de A, B, C, D, E?
    }


    // MARK: EJ 4 — ⭐⭐⭐ Limpieza de recursos
    // Este código tiene un problema: si se cancela la task,
    // el fichero puede quedar abierto. ¿Cómo lo arreglarías?

    static func ej4_buggy() async throws {
        let fileHandle = FileHandle(forReadingAtPath: "/tmp/data.txt")

        // Procesamiento largo...
        for _ in 0..<1000 {
            try Task.checkCancellation()  // ← si lanza, fileHandle no se cierra
            try await Task.sleep(for: .milliseconds(1))
        }

        fileHandle?.closeFile()
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: propagación en TaskGroup
    // ¿Qué pasa con las tasks restantes si fetchOne() lanza un error?
    // ¿Qué pasa si llamas group.cancelAll() explícitamente?

    static func fetchOne(id: Int) async throws -> String {
        try await Task.sleep(for: .milliseconds(100))
        if id == 3 { throw URLError(.notConnectedToInternet) }
        return "item-\(id)"
    }

    static func ej5() async throws {
        let results = try await withThrowingTaskGroup(of: String.self) { group in
            for id in 1...5 {
                group.addTask { try await fetchOne(id: id) }
            }

            var all: [String] = []
            for try await result in group {
                all.append(result)
            }
            return all
        }
        print(results)
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Imprime nada (o "cancelado" si capturas CancellationError).
//        task.cancel() activa el flag ANTES de que Task.sleep empiece
//        (o interrumpe el sleep si ya empezó). Task.sleep lanza CancellationError.
//        "completado" nunca se ejecuta. try? descarta el error silenciosamente.
//
// EJ 2: processA devuelve el resultado PARCIAL acumulado hasta el momento.
//        Es útil cuando quieres devolver trabajo ya hecho aunque se cancele.
//        processB lanza CancellationError — el caller debe manejarlo.
//        Es útil cuando cancelación = fallo total, sin resultado parcial.
//
// EJ 3: Orden: A → D → C → E (B nunca se ejecuta)
//        · A: la operación empieza
//        · D: cancelamos (imprimimos antes de llamar task.cancel())
//        · C: onCancel se ejecuta INMEDIATAMENTE al llamar task.cancel(),
//             incluso mientras Task.sleep está suspendida
//        · E: después de await task.value
//        onCancel NO puede hacer await — es síncrono, nonisolated.
//
// EJ 4: Usar defer para garantizar el cierre aunque se lance cualquier error:
//        guard let fileHandle = FileHandle(...) else { return }
//        defer { fileHandle.closeFile() }
//        defer siempre se ejecuta al salir del scope, sea por return, throw, o cancelación.
//
// EJ 5: Si fetchOne(id: 3) lanza error:
//        · El `for try await` propaga el error hacia arriba
//        · withThrowingTaskGroup cancela AUTOMÁTICAMENTE todas las tasks pendientes
//        · Las tasks que ya terminaron (1, 2) tienen sus resultados pero se descartan
//        · El error se relanza al caller de ej5()
//
//        Si llamas group.cancelAll():
//        · Todas las tasks pendientes reciben CancellationError
//        · Las que ya terminaron mantienen su resultado
//        · El grupo termina limpiamente sin lanzar error (salvo que una task ya lanzó)
