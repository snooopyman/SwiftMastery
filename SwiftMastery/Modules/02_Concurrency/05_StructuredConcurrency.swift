// =============================================================================
// MÓDULO 02 · Concurrencia — Concurrencia Estructurada
// =============================================================================
// THEORY.md → sección "async let / TaskGroup"
// Prerequisito: 02_Tasks.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿QUÉ ES CONCURRENCIA ESTRUCTURADA?
//
// "Estructurada" significa que las tasks tienen un lifetime ligado
// al scope en que fueron creadas. Ninguna task puede vivir más que su padre.
//
// Ventajas sobre Task.init (unstructured):
//   · Cancelación automática: si el padre se cancela, los hijos también
//   · Propagación de errores: si un hijo falla, el padre falla
//   · Sin fugas de tasks: el scope garantiza que todo termina antes de salir
//   · Más fácil de razonar: el flujo de ejecución es predecible
//
// Dos herramientas:
//   async let  → número FIJO de tareas conocido en compilación
//   TaskGroup  → número DINÁMICO de tareas (desde un array, BD, etc.)


// MARK: - CONCEPTO 1: async let — paralelismo declarativo

struct WeatherInfo {
    let temperature: Double
    let humidity: Double
    let forecast: [String]
}

func fetchTemperature() async throws -> Double {
    try await Task.sleep(for: .milliseconds(200))
    return 22.5
}

func fetchHumidity() async throws -> Double {
    try await Task.sleep(for: .milliseconds(150))
    return 65.0
}

func fetchForecast() async throws -> [String] {
    try await Task.sleep(for: .milliseconds(300))
    return ["Soleado", "Nublado", "Lluvia"]
}

// ❌ Secuencial — tarda 650ms (200 + 150 + 300):
func loadWeatherSequential() async throws -> WeatherInfo {
    let temp     = try await fetchTemperature()
    let humidity = try await fetchHumidity()
    let forecast = try await fetchForecast()
    return WeatherInfo(temperature: temp, humidity: humidity, forecast: forecast)
}

// ✅ Paralelo con async let — tarda ~300ms (el más lento):
func loadWeatherParallel() async throws -> WeatherInfo {
    // async let lanza las tres tareas INMEDIATAMENTE en paralelo
    async let temp     = fetchTemperature()   // empieza ya
    async let humidity = fetchHumidity()      // empieza ya
    async let forecast = fetchForecast()      // empieza ya

    // El await ocurre aquí — espera a que TODAS terminen:
    return try await WeatherInfo(
        temperature: temp,
        humidity:    humidity,
        forecast:    forecast
    )
}

// IMPORTANTE: el await es obligatorio antes de salir del scope.
// Si no haces await, el compilador lo hace automáticamente al final del scope
// y cancela las tasks pendientes.


// MARK: - CONCEPTO 2: async let y cancelación

func demoAsyncLetCancellation() async {
    async let slow = {
        try? await Task.sleep(for: .seconds(10))
        return "lento"
    }()

    async let fast = {
        try? await Task.sleep(for: .milliseconds(100))
        return "rápido"
    }()

    // Si el scope termina sin hacer await, las tasks pendientes se CANCELAN.
    // El compilador te obliga a hacer await antes de salir del scope.
    let result = await fast
    print(result)
    // Al hacer await solo de `fast`, `slow` sigue corriendo hasta que
    // el scope hace su await implícito y la cancela.
}


// MARK: - CONCEPTO 3: withTaskGroup — paralelismo dinámico

// Cuando el número de tareas viene de un array o BD, async let no funciona
// (necesitas conocer el número en compilación). TaskGroup es la solución.

func downloadImages(urls: [URL]) async -> [Data] {
    await withTaskGroup(of: Data?.self) { group in
        // Lanzar una task por cada URL (número dinámico):
        for url in urls {
            group.addTask {
                try? await URLSession.shared.data(from: url).0
            }
        }

        // Recoger resultados conforme van llegando:
        var results: [Data] = []
        for await data in group {
            if let data { results.append(data) }
        }
        return results
    }
}

// NOTA: los resultados llegan en orden de COMPLETITUD, no de inserción.
// Si necesitas el orden original, usa un array indexado o un Dictionary.


// MARK: - CONCEPTO 4: withThrowingTaskGroup — con manejo de errores

func fetchUserProfiles(ids: [String]) async throws -> [String] {
    try await withThrowingTaskGroup(of: String.self) { group in
        for id in ids {
            group.addTask {
                try await Task.sleep(for: .milliseconds(100))
                if id == "banned" { throw URLError(.userAuthenticationRequired) }
                return "Profile-\(id)"
            }
        }

        var profiles: [String] = []
        for try await profile in group {
            // Si cualquier task lanza → este for lanza → grupo cancela el resto
            profiles.append(profile)
        }
        return profiles
    }
    // Si cualquier task falla, withThrowingTaskGroup cancela TODAS las demás
    // y relanza el error al caller. Comportamiento fail-fast por defecto.
}


// MARK: - CONCEPTO 5: Mantener el orden con TaskGroup

// Por defecto TaskGroup devuelve resultados en orden de completitud (no de inserción).
// Si necesitas orden original:

func fetchOrderedResults(ids: [Int]) async -> [String] {
    await withTaskGroup(of: (Int, String).self) { group in
        for id in ids {
            group.addTask {
                try? await Task.sleep(for: .milliseconds(UInt64.random(in: 50...200)))
                return (id, "result-\(id)")  // incluye el índice con el resultado
            }
        }

        var results = [(Int, String)]()
        for await result in group {
            results.append(result)
        }

        // Ordenar por índice original:
        return results.sorted { $0.0 < $1.0 }.map { $0.1 }
    }
}


// MARK: - CONCEPTO 6: async let vs TaskGroup — cuándo usar cada uno

//  ┌──────────────────────────────────────────────────────────────────┐
//  │                async let vs TaskGroup                            │
//  │                                                                  │
//  │  async let                     TaskGroup                         │
//  │  · Número fijo en compilación  · Número dinámico (array)         │
//  │  · Tipos pueden ser distintos  · Mismo tipo de retorno           │
//  │  · Sintaxis declarativa        · Sintaxis imperativa             │
//  │  · Máx ~3-5 tareas             · Cualquier número                │
//  │                                                                  │
//  │  async let temp = fetchTemp()  for url in urls {                 │
//  │  async let hum  = fetchHum()       group.addTask { fetch(url) }  │
//  │  let (t, h) = await (temp, hum)  }                               │
//  └──────────────────────────────────────────────────────────────────┘


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum StructuredConc
// =============================================================================

enum StructuredConc {

    // MARK: EJ 1 — ⭐⭐ ¿Paralelo o secuencial?
    // ¿Cuánto tarda cada implementación? ¿Por qué?

    static func slow(_ n: Int) async -> Int {
        try? await Task.sleep(for: .milliseconds(200))
        return n
    }

    static func ej1_A() async -> Int {
        let a = await slow(1)
        let b = await slow(2)
        return a + b
    }

    static func ej1_B() async -> Int {
        async let a = slow(1)
        async let b = slow(2)
        return await a + b
    }


    // MARK: EJ 2 — ⭐⭐⭐ Error en async let
    // ¿Qué pasa si fetchTemperature() lanza un error?
    // ¿Se cancelan las otras dos tasks (humidity y forecast)?

    static func ej2() async {
        do {
            async let temp     = fetchTemperature()
            async let humidity = fetchHumidity()
            async let forecast = fetchForecast()

            let _ = try await (temp, humidity, forecast)
        } catch {
            print("Error: \(error)")
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ TaskGroup con límite de concurrencia
    // El código siguiente lanza 1000 tasks a la vez.
    // ¿Es esto un problema? ¿Cómo limitarías la concurrencia a máximo 5 tasks simultáneas?

    static func ej3(urls: [URL]) async -> [Data] {
        await withTaskGroup(of: Data?.self) { group in
            for url in urls {  // podría ser 1000 URLs
                group.addTask {
                    try? await URLSession.shared.data(from: url).0
                }
            }
            var results: [Data] = []
            for await data in group {
                if let data { results.append(data) }
            }
            return results
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐ ¿Cuándo falla withThrowingTaskGroup?
    // Tienes 5 tasks. La task 3 falla.
    // ¿Qué pasa con las tasks 1, 2, 4, 5?
    // ¿Cuántos resultados tienes disponibles cuando se lanza el error?

    static func ej4() async {
        do {
            let results = try await withThrowingTaskGroup(of: Int.self) { group in
                for i in 1...5 {
                    group.addTask {
                        try await Task.sleep(for: .milliseconds(UInt64(i * 100)))
                        if i == 3 { throw CancellationError() }
                        return i
                    }
                }

                var collected: [Int] = []
                for try await result in group {
                    collected.append(result)
                }
                return collected
            }
            print(results)
        } catch {
            print("Falló: \(error)")
        }
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: implementa un rate limiter
    // Implementa fetchAll() que descargue todos los URLs pero con
    // máximo `concurrency` descargas simultáneas.
    // Pista: TaskGroup + contador de tasks activas.

    static func fetchAll(urls: [URL], maxConcurrency: Int) async -> [Data] {
        // Tu implementación aquí
        []
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: ej1_A → ~400ms (secuencial: 200 + 200)
//        ej1_B → ~200ms (paralelo: async let lanza ambas a la vez)
//
// EJ 2: SÍ se cancelan.
//        Con async let, si una de las tareas lanza, el scope captura el error
//        en el try await y cancela las tareas hermanas pendientes automáticamente.
//        Comportamiento fail-fast: el primer error cancela todo el grupo.
//
// EJ 3: Lanzar 1000 tasks a la vez puede ser un problema:
//        · El servidor puede rechazar tantas conexiones simultáneas
//        · Memoria: 1000 tasks pendientes consumen recursos
//        Fix con límite de concurrencia:
//
//        var iterator = urls.makeIterator()
//        // Lanzar solo maxConcurrency tasks iniciales:
//        for _ in 0..<min(maxConcurrency, urls.count) {
//            if let url = iterator.next() {
//                group.addTask { try? await URLSession.shared.data(from: url).0 }
//            }
//        }
//        // Por cada resultado, lanzar una nueva task:
//        for await result in group {
//            if let url = iterator.next() {
//                group.addTask { try? await URLSession.shared.data(from: url).0 }
//            }
//            if let result { results.append(result) }
//        }
//
// EJ 4: Tasks 1 y 2 terminan antes que task 3 (100ms y 200ms < 300ms).
//        Sus resultados se añaden a collected: [1, 2]
//        Task 3 falla en 300ms → el for try await lanza el error
//        → withThrowingTaskGroup cancela tasks 4 y 5 (no han terminado aún)
//        → el error se relanza, collected se descarta
//        Disponibles al fallar: resultados de 1 y 2 (pero se pierden con el throw)
//
// EJ 5: Implementación con sliding window:
//        await withTaskGroup(of: Data?.self) { group in
//            var index = 0
//            // Lanzar las primeras maxConcurrency tasks:
//            while index < min(maxConcurrency, urls.count) {
//                let url = urls[index]; index += 1
//                group.addTask { try? await URLSession.shared.data(from: url).0 }
//            }
//            // Por cada task que termina, lanzar la siguiente:
//            for await data in group {
//                if let data { results.append(data) }
//                if index < urls.count {
//                    let url = urls[index]; index += 1
//                    group.addTask { try? await URLSession.shared.data(from: url).0 }
//                }
//            }
//        }
