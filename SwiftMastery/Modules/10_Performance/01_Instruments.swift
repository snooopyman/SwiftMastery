// =============================================================================
// MÓDULO 10 · Performance & Debug — Instruments
// =============================================================================
// Nivel: Senior
// NOTA: Instruments es una herramienta visual — este archivo documenta
//       cómo leer sus resultados y qué buscar. El código muestra patrones
//       que Instruments detectaría.
// =============================================================================

import Foundation
import os.signpost


// MARK: - ¿POR QUÉ INSTRUMENTS ES EL ARMA SECRETA DEL SENIOR?
//
// Cualquiera puede escribir código que funciona.
// Un senior escribe código que funciona RÁPIDO y usa poca MEMORIA.
//
// La diferencia entre un junior y un senior al optimizar:
//   Junior: "Creo que esto es lento por X, lo optimizo."
//   Senior: "Voy a medir primero. Instruments dice que el 80% del tiempo
//             está en Y. Optimizo Y, no mis suposiciones."
//
// Regla de oro: MIDE ANTES DE OPTIMIZAR.
// La optimización prematura es la raíz de todos los males. (Knuth)
//
// Los 4 instrumentos más importantes para apps iOS:
//   1. Time Profiler    → qué código consume más CPU
//   2. Allocations      → qué objetos consumen más memoria y cuántos se crean
//   3. Leaks            → objetos que nunca se liberan (retain cycles)
//   4. SwiftUI          → qué Views se re-renderizan y por qué


// MARK: - CONCEPTO 1: Time Profiler — encontrar cuellos de botella de CPU

// Time Profiler muestrea el call stack a intervalos regulares (~1ms).
// El resultado: un árbol de llamadas con el % de tiempo de cada función.
//
// Cómo leerlo:
//   1. Expande el árbol desde arriba — el primer nodo es el más costoso
//   2. Ignora el runtime de Swift y los frameworks de Apple
//   3. Busca TU código en el árbol — eso es lo que puedes optimizar
//   4. Usa "Heaviest Stack Trace" para ver el camino más frecuente
//
// Señales de alarma en Time Profiler:
//   · Tu código aparece en el main thread con > 10ms continuos
//   · Una función ocupa > 30% del tiempo total
//   · Bucles que procesan datos en el main thread

// Código que Time Profiler detectaría como lento:
func slowProcessing(items: [String]) -> [String] {
    // ❌ Procesamiento pesado en el main thread
    // Time Profiler mostraría esta función dominando el call stack
    items.filter { item in
        // Regex compilada dentro del bucle — muy costoso
        item.range(of: "^[A-Z].*[0-9]$", options: .regularExpression) != nil
    }
}

// ✅ Versión optimizada: compilar regex una vez, mover a background
func fastProcessing(items: [String]) async -> [String] {
    // Mover el trabajo pesado fuera del main thread
    await Task.detached(priority: .userInitiated) {
        let regex = try? Regex("^[A-Z].*[0-9]$")  // compilar una vez
        return items.filter { item in
            (try? regex?.firstMatch(in: item)) != nil
        }
    }.value
}


// MARK: - CONCEPTO 2: Signposts — marcar código para Instruments

// os.signpost permite añadir marcadores en tu código que aparecen
// en Instruments como eventos o intervalos con nombre.
// Imprescindible para medir partes específicas de tu código.

private let log = OSLog(subsystem: "com.myapp", category: .pointsOfInterest)

func loadDataWithSignposts() async {
    // Marcar el inicio de una operación
    os_signpost(.begin, log: log, name: "LoadData")

    // Simular trabajo
    try? await Task.sleep(for: .milliseconds(200))

    // Marcar el fin
    os_signpost(.end, log: log, name: "LoadData")
}

func processImageWithSignposts(imageData: Data) -> Data {
    // Evento puntual (no tiene duración) — útil para contar ocurrencias
    os_signpost(.event, log: log, name: "ImageProcess", "size: %d bytes", imageData.count)

    // Simular procesamiento
    return imageData
}

// En Instruments → Instruments > Add Instrument > Points of Interest
// Verás los intervalos "LoadData" como bloques de color en la línea de tiempo


// MARK: - CONCEPTO 3: Allocations — memoria y objetos

// Allocations rastrea cada objeto creado en el heap con su tamaño y stack de creación.
//
// Cómo usarlo:
//   1. Lanza Instruments → Allocations
//   2. Usa la app normalmente durante 30-60 segundos
//   3. Activa "Generation Analysis" (botón de la cámara) al inicio y al final
//   4. Busca objetos que crecen sin cesar → probable leak o retención innecesaria
//
// Métricas clave:
//   · Live Bytes: memoria actualmente en uso
//   · # Living: objetos actualmente vivos
//   · # Transient: objetos creados y liberados (normal, pero demasiados → presión en GC)
//
// Señales de alarma:
//   · "# Living" de un tipo crece con cada acción del usuario y nunca baja
//   · "Live Bytes" supera 150MB en una app típica
//   · Ves 10.000 instancias de un struct que debería tener 100

// Código que Allocations detectaría como problemático:
final class ImageProcessor {
    // ❌ Cache sin límite — crece indefinidamente hasta OOM
    private var cache: [String: Data] = [:]

    func process(key: String, data: Data) -> Data {
        if let cached = cache[key] { return cached }
        let processed = data  // simulación de procesamiento
        cache[key] = processed  // se acumula sin límite
        return processed
    }
}

// ✅ NSCache tiene límite de memoria y libera automáticamente bajo presión
final class BetterImageProcessor {
    private let cache = NSCache<NSString, NSData>()

    init() {
        cache.totalCostLimit = 50 * 1024 * 1024  // 50MB máximo
        cache.countLimit = 100                    // máximo 100 objetos
    }

    func process(key: String, data: Data) -> Data {
        if let cached = cache.object(forKey: key as NSString) {
            return cached as Data
        }
        let processed = data
        cache.setObject(processed as NSData, forKey: key as NSString,
                       cost: processed.count)
        return processed
    }
}


// MARK: - CONCEPTO 4: Leaks — objetos que nunca se liberan

// El instrumento Leaks detecta objetos en el heap que ya no son alcanzables
// desde ninguna referencia pero tampoco han sido liberados.
// En Swift esto ocurre principalmente por retain cycles.
//
// Cómo usarlo:
//   1. Lanza Instruments → Leaks
//   2. Usa la app: abre y cierra pantallas, repite la misma acción varias veces
//   3. Instruments muestra "leaks" como puntos rojos en la línea de tiempo
//   4. Haz clic en el leak para ver el retain cycle en el gráfico
//
// Los leaks más comunes en Swift:
//   · Closure captura [self] sin [weak self] → retain cycle
//   · Delegate fuerte en lugar de weak
//   · NotificationCenter observer que no se elimina
//   · Timer que retiene su target fuertemente

// Este código tiene un retain cycle — Leaks lo detectaría:
final class LeakyViewController {
    var onComplete: (() -> Void)?

    func setup() {
        // ❌ La closure captura self fuertemente
        // self → onComplete → closure → self (cycle)
        onComplete = {
            self.finish()  // self retenido fuertemente
        }
    }

    func finish() { print("finished") }

    deinit {
        // Si hay retain cycle, este deinit NUNCA se llama
        // Instruments → Leaks lo mostraría como un punto rojo
        print("LeakyViewController deinit")
    }
}

// ✅ Corrección con [weak self]:
final class CleanViewController {
    var onComplete: (() -> Void)?

    func setup() {
        onComplete = { [weak self] in
            // Si self fue liberado, simplemente no hace nada
            self?.finish()
        }
    }

    func finish() { print("finished") }

    deinit {
        // Con [weak self], este deinit SÍ se llama
        print("CleanViewController deinit")
    }
}


// MARK: - CONCEPTO 5: Memory Graph Debugger — alternativa en Xcode

// Sin abrir Instruments, Xcode tiene el Memory Graph Debugger:
// Debug > View Debugging > Capture Memory Graph (o el botón del gráfico en la toolbar)
//
// Muestra todos los objetos vivos y sus referencias como un grafo.
// Para encontrar retain cycles: busca ciclos en el grafo (A → B → A).
//
// Ventajas sobre Leaks de Instruments:
//   · Más rápido de usar durante desarrollo
//   · Muestra el grafo de referencias completo
//   · Puedes filtrar por tipo de objeto
//
// Desventajas:
//   · Es una foto fija, no un análisis continuo como Instruments
//   · No detecta leaks que aún no ocurrieron


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum InstrumentsExercises
// =============================================================================

enum InstrumentsExercises {

    // MARK: EJ 1 — ⭐⭐ Identificar cuellos de botella
    // ¿Qué problema detectaría Time Profiler en este código?
    // ¿Cómo lo optimizarías?

    static func processUserList(_ users: [String]) -> [[String]] {
        var result: [[String]] = []
        for user in users {
            // Ordenar la lista completa por cada usuario — O(n² log n)
            let sorted = users.sorted { $0.localizedCompare($1) == .orderedAscending }
            if sorted.contains(user) {
                result.append(sorted)
            }
        }
        return result
    }


    // MARK: EJ 2 — ⭐⭐⭐ Signposts para medir
    // Añade signposts a esta función para poder medir en Instruments
    // cuánto tarda cada fase: "fetch", "decode", "transform".

    static func loadAndTransform(url: URL) async throws -> [String] {
        // Fase 1: fetch
        let (data, _) = try await URLSession.shared.data(from: url)

        // Fase 2: decode
        let strings = try JSONDecoder().decode([String].self, from: data)

        // Fase 3: transform
        return strings.map { $0.uppercased() }
    }


    // MARK: EJ 3 — ⭐⭐⭐ Encontrar el leak
    // Este código tiene un retain cycle. Identifícalo y corrígelo.
    // ¿Qué vería Instruments → Leaks?

    final class DataLoader {
        var completion: ((Data) -> Void)?
        var data: Data?

        func load(url: URL) {
            Task {
                let (d, _) = try await URLSession.shared.data(from: url)
                self.data = d
                self.completion?(d)  // ← ¿hay leak aquí?
            }
        }

        func onData(_ handler: @escaping (Data) -> Void) {
            // ← ¿hay leak aquí si el caller guarda referencia a DataLoader?
            completion = { [self] data in  // ← [self] fuerte
                handler(data)
            }
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: estrategia de profiling
    // Tu app tiene una pantalla de feed que "va lenta" según usuarios.
    // Describe paso a paso cómo diagnosticarías el problema con Instruments.
    // ¿Qué instrumentos usarías y en qué orden? ¿Qué señales buscarías?

    // Responde en comentario

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Time Profiler mostraría processUserList dominando el main thread.
//   Problema: users.sorted() se llama dentro del bucle → O(n² log n).
//   Para 1000 usuarios: 1000 sorts de 1000 elementos = millones de comparaciones.
//   Optimización:
//   static func processUserList(_ users: [String]) -> [[String]] {
//       let sorted = users.sorted { $0.localizedCompare($1) == .orderedAscending }
//       let userSet = Set(users)  // O(1) lookup
//       return userSet.map { _ in sorted }  // sorted se calcula una sola vez
//   }
//   O más probable: la función entera es un anti-patrón — ¿qué intenta hacer realmente?
//
// EJ 2:
//   private let perfLog = OSLog(subsystem: "com.myapp", category: "Performance")
//   static func loadAndTransform(url: URL) async throws -> [String] {
//       os_signpost(.begin, log: perfLog, name: "fetch")
//       let (data, _) = try await URLSession.shared.data(from: url)
//       os_signpost(.end, log: perfLog, name: "fetch")
//       os_signpost(.begin, log: perfLog, name: "decode")
//       let strings = try JSONDecoder().decode([String].self, from: data)
//       os_signpost(.end, log: perfLog, name: "decode")
//       os_signpost(.begin, log: perfLog, name: "transform")
//       let result = strings.map { $0.uppercased() }
//       os_signpost(.end, log: perfLog, name: "transform")
//       return result
//   }
//
// EJ 3: El leak está en onData: [self] captura self fuertemente.
//   Si el caller retiene DataLoader, y DataLoader.completion retiene al caller
//   via el handler → retain cycle.
//   Corrección: completion = { [weak self] data in self?.... }
//   La Task dentro de load() NO es un leak porque Task no retiene self
//   después de completarse — es una retención temporal, no un cycle.
//
// EJ 4: Estrategia de diagnóstico:
//   1. Reproducir en un dispositivo REAL (no simulador) — el simulador no refleja
//      la performance real en hardware limitado.
//   2. Time Profiler: grabar 30s de scrolling del feed.
//      Buscar: ¿hay frames > 16ms? ¿Qué función domina el main thread?
//   3. Si hay jank (frames perdidos): mirar qué ocurre en cada frame drop.
//      ¿Es layout? ¿Decoding de imágenes? ¿JSON parsing?
//   4. SwiftUI instrument: ¿qué Views se re-renderizan en cada scroll?
//      Views que se recrean sin necesidad → añadir Equatable o .id() estable.
//   5. Allocations: ¿las celdas de la lista crean objetos nuevos en cada scroll
//      o los reutilizan? Muchos objetos transitorios → presión de memoria.
//   6. Leaks: ¿"# Living" de ViewModels crece con el scroll y nunca baja?
//      Indica que los ViewModels no se están destruyendo al salir del viewport.
