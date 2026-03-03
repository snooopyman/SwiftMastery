// =============================================================================
// MÓDULO 01 · Concurrencia — async/await
// =============================================================================
// THEORY.md → sección "async / await"
// Nivel: Fundamentos → Trampas de Senior
// =============================================================================

import Foundation

// MARK: - ¿POR QUÉ existe async/await?
//
// GCD (Grand Central Dispatch) tiene tres problemas que el compilador no puede detectar:
//
// PROBLEMA 1 — Thread explosion
//   DispatchQueue.global().async { } puede crear un thread del OS por cada llamada.
//   1000 operaciones concurrentes = hasta 1000 threads = presión de memoria brutal.
//   Swift usa un "cooperative thread pool" con exactamente N threads (N ≈ número de cores).
//   Las tareas se suspenden y reanudan sin bloquear threads.
//
// PROBLEMA 2 — El compilador es ciego al threading
//   Con GCD, nadie te impide actualizar la UI desde un background thread.
//   Con @MainActor, el compilador lo convierte en error de compilación.
//
// PROBLEMA 3 — Callback hell y propagación de errores por convención
//   Con GCD, Result<T,Error> en el completion handler es una convención, no un contrato.
//   Con async throws, el compilador garantiza que manejes el error.


// MARK: - CONCEPTO 1: Suspension vs Blocking
//
// ┌─────────────────────────────────────────────────────────────────────┐
// │ BLOCKING   : el thread espera sin hacer nada (recurso OS bloqueado) │
// │ SUSPENSION : el thread queda LIBRE para otro trabajo. La función    │
// │              guarda su estado en el HEAP y se reanuda más tarde.    │
// └─────────────────────────────────────────────────────────────────────┘
//
// Esto es lo que permite al cooperative thread pool hacer mucho con pocos threads.

// Una función async puede suspenderse en cada `await`.
// Cada `await` es un posible punto de suspensión — no es obligatorio que suspenda,
// pero el compilador debe saber que PODRÍA hacerlo.
func fetchTemperature(for city: String) async throws -> Double {
    // ← SUSPENSIÓN: el thread queda libre mientras "esperamos respuesta de red"
    try await Task.sleep(for: .milliseconds(200))
    // Aquí la ejecución puede reanudar en un thread DIFERENTE al que empezó.
    // No hay garantía de thread — excepto si estás en un actor (ver Módulo 04).
    return 22.5
}


// MARK: - CONCEPTO 2: El cooperative thread pool
//
// Swift no crea un thread por Task. En su lugar:
//
//   Thread 1 ──── Task A (ejecuta) ──── Task A (suspende) ──── Task C (reanuda) ────▶
//   Thread 2 ──── Task B (ejecuta) ──── Task A (reanuda)  ──── Task B (reanuda) ────▶
//
// Los threads "rotan" entre tareas. Una Task puede ejecutarse en Thread 1,
// suspenderse, y reanudarse en Thread 2. Esto es transparente para tu código
// SALVO cuando interactúas con APIs que asumen un thread específico.


// MARK: - CONCEPTO 3: Ejecución SECUENCIAL por defecto
//
// ⚠️ Este es el error conceptual más común en entrevistas. ⚠️
//
// Los `await` NO son paralelos. Son secuenciales: esperas el primero,
// luego el segundo, luego el tercero.

struct WeatherData {
    let temperature: Double
    let humidity: Double
}

// ❌ Este código tarda ~400ms (200 + 200) aunque las operaciones son independientes
func loadWeatherSequential() async throws -> WeatherData {
    let temp     = try await fetchTemperature(for: "Madrid")  // espera ~200ms
    let humidity = try await fetchTemperature(for: "Madrid")  // espera ~200ms DESPUÉS
    return WeatherData(temperature: temp, humidity: humidity)
    // TOTAL: ~400ms — ineficiente para operaciones independientes
}

// ✅ Para paralelismo → async let o TaskGroup (ver Módulo 05)
func loadWeatherParallel() async throws -> WeatherData {
    async let temp     = fetchTemperature(for: "Madrid")  // lanza inmediatamente
    async let humidity = fetchTemperature(for: "Madrid")  // lanza inmediatamente
    // Aquí se lanzan LAS DOS a la vez. El await ocurre al usar los valores:
    return try await WeatherData(temperature: temp, humidity: humidity)
    // TOTAL: ~200ms — ambas operaciones en paralelo
}


// MARK: - CONCEPTO 4: Propagación de errores — contrato del compilador

enum WeatherError: Error {
    case cityNotFound
    case serviceUnavailable
}

// `throws` y `async` son ortogonales — se pueden combinar libremente:
// func f() async         → async, no lanza errores
// func f() throws        → síncrona, lanza errores
// func f() async throws  → async Y lanza errores

func fetchForecast(days: Int) async throws -> [String] {
    guard days > 0 && days <= 10 else {
        // Podemos lanzar errores normalmente — no necesitamos callbacks
        throw WeatherError.cityNotFound
    }
    try await Task.sleep(for: .milliseconds(100))
    return (1...days).map { "Día \($0): soleado" }
}

// Llamar función async throws — necesitas AMBOS: try y await
func showForecast() async {
    do {
        let forecast = try await fetchForecast(days: 5)
        forecast.forEach { print($0) }
    } catch WeatherError.cityNotFound {
        print("Ciudad no encontrada")
    } catch {
        print("Error: \(error)")
    }
}


// MARK: - CONCEPTO 5: Calling async from sync context
//
// No puedes llamar a una función async desde código síncrono directamente.
// Necesitas un punto de entrada async: Task { } o ya estar en un contexto async.
//
// Con SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor (configurado en este proyecto),
// todo el código del app es @MainActor por defecto. Esto tiene consecuencias
// que veremos en el Ejercicio 3.

func syncFunction() {
    // ❌ No compila — no puedes await en contexto síncrono:
    // let temp = try await fetchTemperature(for: "Barcelona")

    // ✅ Lanza una Task para entrar en contexto async:
    Task {
        let temp = try await fetchTemperature(for: "Barcelona")
        print("Temperatura: \(temp)°C")
    }
    // ⚠️ Ojo: el código DESPUÉS del Task { } continúa ejecutándose inmediatamente.
    // Task { } NO espera — solo "lanza" el trabajo asíncrono.
    print("Este print ocurre ANTES de que la Task termine")
}


// =============================================================================
// MARK: - ═══════════════════════════════════════════════════════════════
//                           E J E R C I C I O S
// ═══════════════════════════════════════════════════════════════════════
// Instrucciones: Lee el código, explícame en el chat:
//   1. ¿Qué imprime? ¿En qué orden?
//   2. ¿Por qué?
//   3. ¿Cambiarías algo?
// =============================================================================


// MARK: EJERCICIO 1 — ⭐ Orden de ejecución básico
// Pregunta: ¿Cuál es el output de llamar ejercicio1()?
// Pista: fíjate en qué hay await y qué no.

func ejercicio1() async {
    print("1 — antes del await")
    try? await Task.sleep(for: .milliseconds(100))
    print("2 — después del await")
    print("3 — misma función, sin await aquí")
}


// MARK: EJERCICIO 2 — ⭐⭐ Task desde contexto síncrono
// Pregunta: ¿En qué orden se imprimen A, B, C?
// Este es el ejercicio que más gente falla en entrevistas.
// Contexto: este código se ejecuta en un contexto @MainActor (ver configuración del proyecto)

func ejercicio2() {
    Task {
        print("A — dentro de la Task")
        try? await Task.sleep(for: .milliseconds(10))
        print("B — después del sleep")
    }
    print("C — después de crear la Task")
}


// MARK: EJERCICIO 3 — ⭐⭐⭐ Dos Tasks "paralelas"
// Pregunta: ¿Este código ejecuta f1 y f2 en paralelo? ¿Por qué sí o no?
// Pista: @MainActor, Task.init hereda el actor context.

func slowOperation(name: String) async {
    print("\(name) — empieza")
    try? await Task.sleep(for: .milliseconds(500))
    print("\(name) — termina")
}

func ejercicio3() {
    Task { await slowOperation(name: "f1") }
    Task { await slowOperation(name: "f2") }
}


// MARK: EJERCICIO 4 — ⭐⭐⭐ Error en función async
// Pregunta: ¿Compila este código? Si no compila, ¿por qué?
// Si compila, ¿cuál es el comportamiento si fetchTemperature lanza un error?

func ejercicio4() async {
    let temp = try? await fetchTemperature(for: "Valencia")
    let display = temp.map { "\($0)°C" } ?? "No disponible"
    print(display)
}


// MARK: EJERCICIO 5 — ⭐⭐⭐⭐ La trampa del sequential await
// Pregunta: ¿Cuánto tarda este código aproximadamente?
// ¿Cómo lo harías más rápido sin cambiar fetchTemperature?

func ejercicio5() async throws {
    let cities = ["Madrid", "Barcelona", "Valencia", "Sevilla", "Bilbao"]
    var temperatures: [Double] = []

    for city in cities {
        let temp = try await fetchTemperature(for: city)
        temperatures.append(temp)
    }

    print("Temperaturas: \(temperatures)")
}


// =============================================================================
// MARK: - Respuestas (lee solo después de intentarlo)
// =============================================================================
//
// EJ 1: Imprime en orden: "1", "2", "3"
//        Los awaits son secuenciales dentro de una función async.
//        No hay sorpresa aquí — es el comportamiento "normal" que queremos.
//
// EJ 2: Imprime C, luego A, luego B.
//        Con @MainActor (default en este proyecto), Task.init hereda el actor.
//        La Task se AÑADE A LA COLA del main actor — no interrumpe el código
//        sincrónico actual. "C" se imprime primero porque el código síncrono
//        termina antes de que el main actor ejecute la Task.
//        Después: A (la Task empieza), luego sleep suspende, luego B.
//
// EJ 3: f1 y f2 SÍ corren en paralelo aunque son @MainActor.
//        Cuando f1 llega al await Task.sleep, se SUSPENDE y el main actor
//        puede ejecutar f2. Ambas "duermen" a la vez → terminan en ~500ms total.
//        La confusión es: @MainActor NO significa "síncrono" — significa
//        "serializado en el main actor", pero las suspensiones liberan el actor.
//
// EJ 4: Compila. `try?` convierte el error en nil, así que `temp` es Double?.
//        Si fetchTemperature lanza, `temp` es nil y display es "No disponible".
//        Esto puede ocultar errores silenciosamente — úsalo solo si realmente
//        no te importa el error.
//
// EJ 5: Tarda ~1000ms (5 ciudades × 200ms secuenciales).
//        Para mejorarlo: async let (conoces el número de ciudades en compilación)
//        o TaskGroup (número dinámico). Ver Módulo 05.
