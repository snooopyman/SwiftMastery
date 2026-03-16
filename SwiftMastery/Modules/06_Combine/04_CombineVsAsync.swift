// =============================================================================
// MÓDULO 06 · Combine — ¿Cuándo Combine sigue siendo mejor que async/await?
// =============================================================================
// Prerequisito: 02_Concurrency (completo) · 01-03_Combine
// Nivel: Senior
// =============================================================================

import Combine
import Foundation


// MARK: - La pregunta clave en toda entrevista senior
//
// "¿Cuándo usarías Combine en lugar de async/await?"
//
// La respuesta honesta: en código NUEVO, async/await casi siempre gana.
// Pero Combine sigue siendo la mejor herramienta en casos específicos.
// Un senior sabe cuándo usar cada uno — no es dogmático.
//
// Regla general (2026):
// - Lógica de negocio + operaciones únicas         → async/await
// - Flujos continuos de UI + composición de estado → Combine (o AsyncSequence)
// - Proyectos legacy con mucho Combine              → mantener Combine


// MARK: - CONCEPTO 1: Dónde async/await GANA claramente

// ── Operaciones únicas con secuencia lineal ──────────────────────────────────
// async/await: legible, lineal, fácil de razonar
func cargarPerfilAsync(id: Int) async throws -> String {
    let usuario = try await fetchUsuarioAsync(id: id)
    let detalle = try await fetchDetalleAsync(usuario: usuario)
    return detalle
}

// Combine: más verboso, más difícil de leer para lógica secuencial simple
var cancellables = Set<AnyCancellable>()

func cargarPerfilCombine(id: Int) -> AnyPublisher<String, Error> {
    fetchUsuarioCombine(id: id)
        .flatMap { usuario in fetchDetalleCombine(usuario: usuario) }
        .eraseToAnyPublisher()
    // Más operadores necesarios, más indirección
}

// Helpers (simulados):
func fetchUsuarioAsync(id: Int) async throws -> String { "usuario \(id)" }
func fetchDetalleAsync(usuario: String) async throws -> String { "detalle de \(usuario)" }
func fetchUsuarioCombine(id: Int) -> AnyPublisher<String, Error> {
    Just("usuario \(id)").setFailureType(to: Error.self).eraseToAnyPublisher()
}
func fetchDetalleCombine(usuario: String) -> AnyPublisher<String, Error> {
    Just("detalle de \(usuario)").setFailureType(to: Error.self).eraseToAnyPublisher()
}


// MARK: - CONCEPTO 2: Dónde Combine GANA o empata

// ── 1. Composición de múltiples streams de UI ─────────────────────────────────
// Validar un formulario con 4 campos simultáneamente es trivial con combineLatest.
// Con async/await necesitas estructuras más complejas (Task groups o withTaskGroup
// que no están diseñados para "observar cambios continuos").

let nombre = CurrentValueSubject<String, Never>("")
let email = CurrentValueSubject<String, Never>("")
let password = CurrentValueSubject<String, Never>("")
let confirmar = CurrentValueSubject<String, Never>("")

// ✅ Combine: elegante para combinar estado de múltiples fuentes
let formularioValido = nombre
    .combineLatest(email, password, confirmar)
    .map { n, e, p, c in
        n.count >= 2 &&
        e.contains("@") &&
        p.count >= 8 &&
        p == c
    }
    .removeDuplicates()
    .eraseToAnyPublisher()

// Con async/await: requeriría observar cada campo con AsyncStream y combinarlos
// manualmente — más código, menos intuitivo.


// ── 2. debounce + removeDuplicates para búsqueda en tiempo real ──────────────
// Combine tiene estos operadores nativos.
// Con async/await, deberías implementar el debounce a mano con Task.sleep.

let campoBusqueda = PassthroughSubject<String, Never>()

campoBusqueda
    .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
    .removeDuplicates()
    .filter { !$0.isEmpty }
    .sink { query in print("Buscar: \(query)") }
    .store(in: &cancellables)

// Con async/await:
func busquedaConDebounce() async {
    // Tienes que implementar el debounce a mano:
    var debounceTask: Task<Void, Never>?
    for await query in AsyncStream<String> { _ in } {
        debounceTask?.cancel()
        debounceTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled {
                print("Buscar: \(query)")
            }
        }
    }
    // Funciona, pero es más código y menos legible que Combine
}


// ── 3. Streams de estado continuo con historial ──────────────────────────────
// CurrentValueSubject permite leer el último valor de forma SÍNCRONA (.value).
// AsyncStream no tiene esa capacidad — es puramente asíncrono.

let estadoApp = CurrentValueSubject<String, Never>("activo")

// ✅ Lectura síncrona instantánea — útil en código imperativo
let estadoActual = estadoApp.value  // "activo"

// Con AsyncStream: no puedes leer el "último valor" sin suscribirte y esperar


// ── 4. switchToLatest — cancelar el request anterior ─────────────────────────
// Con Combine es un operador de una línea.
// Con async/await usas Task + cancelación, que es más verboso pero igualmente válido.

func buscarCombine(campo: AnyPublisher<String, Never>) -> AnyPublisher<[String], Never> {
    campo
        .map { query -> AnyPublisher<[String], Never> in
            Just(["Resultado: \(query)"])
                .delay(for: .milliseconds(200), scheduler: RunLoop.main)
                .eraseToAnyPublisher()
        }
        .switchToLatest()  // cancela el request anterior al llegar uno nuevo
        .eraseToAnyPublisher()
}

// Con async/await: también es posible pero requiere más código
actor BuscadorActor {
    private var tareaActual: Task<[String], Never>?

    func buscar(_ query: String) async -> [String] {
        tareaActual?.cancel()
        let tarea = Task {
            try? await Task.sleep(for: .milliseconds(200))
            return Task.isCancelled ? [] : ["Resultado: \(query)"]
        }
        tareaActual = tarea
        return await tarea.value
    }
}


// MARK: - CONCEPTO 3: Interoperabilidad Combine ↔ async/await
//
// Apple proporciona bridges nativos para convertir entre los dos mundos.

// ── Combine → async/await: .values ───────────────────────────────────────────
// Cualquier publisher expone .values como AsyncSequence
func consumirPublisher() async {
    let publisher = [1, 2, 3].publisher

    for await valor in publisher.values {
        print("Valor: \(valor)")
    }
    // .values convierte el publisher en un AsyncSequence iterable con for await
}

// ── async/await → Combine: Future + async ────────────────────────────────────
// Para integrar una función async en un pipeline Combine:
func operacionAsync() async throws -> String {
    try await Task.sleep(for: .seconds(1))
    return "Resultado async"
}

func asyncEnCombine() -> AnyPublisher<String, Error> {
    Future { promise in
        Task {
            do {
                let resultado = try await operacionAsync()
                promise(.success(resultado))
            } catch {
                promise(.failure(error))
            }
        }
    }
    .eraseToAnyPublisher()
}


// MARK: - CONCEPTO 4: Casos donde Combine ya no es necesario
//
// Con Swift Concurrency moderno (iOS 17+), estos casos se cubren bien con async:
//
// ❌ Combine para esto:
//   URLSession.shared.dataTaskPublisher(for: url)
//
// ✅ async/await es más limpio:
//   let (data, _) = try await URLSession.shared.data(from: url)
//
// ❌ Combine para operaciones paralelas:
//   Publishers.Zip(fetch1(), fetch2()).sink { ... }
//
// ✅ async let es más legible:
//   async let r1 = fetch1()
//   async let r2 = fetch2()
//   let (a, b) = try await (r1, r2)
//
// ❌ Combine para retry:
//   publisher.retry(3)
//
// ✅ async/await con bucle es más flexible (permite backoff exponencial):
//   for attempt in 1...3 { ... }


// MARK: - CONCEPTO 5: Resumen de decisión
//
// USAR async/await cuando:
// - Operación única con resultado (fetch, guardar, calcular)
// - Secuencia lineal de pasos async
// - Retry con lógica compleja (backoff exponencial)
// - Código que necesita ser legible por el equipo — es más familiar
//
// USAR Combine cuando:
// - Múltiples streams de UI que deben combinarse (combineLatest, merge)
// - debounce/throttle en campos de texto
// - Estado continuo que muchos observadores necesitan simultáneamente
// - Integrar con código legacy Combine existente
// - Expresar transformaciones declarativas de datos (pipeline complejo)
//
// USAR ambos cuando:
// - Pipeline Combine para lógica reactiva de UI
// - async/await para la lógica de negocio dentro de flatMap/Future


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum CombineVsAsync
// =============================================================================

enum CombineVsAsync {

    // MARK: EJ 1 — ⭐⭐ Decisión: ¿cuál usarías?
    // Para cada caso, indica si usarías Combine, async/await, o ambos. Justifica.
    //
    // a) Cargar el perfil de usuario al abrir la app (una sola vez)
    // b) Campo de búsqueda con debounce que lanza requests de red
    // c) Validar 5 campos de un formulario de registro en tiempo real
    // d) Subir una foto con progress updates
    // e) Escuchar notificaciones del sistema (Bluetooth state changes)
    //
    // TODO: responde aquí como comentario


    // MARK: EJ 2 — ⭐⭐⭐ Bridge Combine → async/await
    // Tienes este publisher existente (código legacy que no puedes cambiar):
    //   let publisher: AnyPublisher<[String], Never>
    // Necesitas usar su output en una función async.
    // Implementa una función `primerosResultados(_ pub:)` que devuelva
    // async el primer valor emitido por el publisher.

    static func primerosResultados(_ pub: AnyPublisher<[String], Never>) async -> [String] {
        // TODO: usa .values y for await, o usa withCheckedContinuation
        return []
    }


    // MARK: EJ 3 — ⭐⭐⭐ Bridge async → Combine
    // Tienes esta función async:
    //   func cargarDatos() async throws -> Data
    // Necesitas integrarla en un pipeline Combine existente.
    // Implementa `cargarDatosCombine()` que devuelva AnyPublisher<Data, Error>.

    static func cargarDatosAsync() async throws -> Data {
        Data("hola".utf8)
    }

    static func cargarDatosCombine() -> AnyPublisher<Data, Error> {
        // TODO: usa Future + Task
        return Fail(error: URLError(.badURL)).eraseToAnyPublisher()
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Refactorizar Combine a async/await
    // Refactoriza este pipeline Combine a async/await.
    // ¿Es más legible? ¿Pierde algo?

    static func legacyPipeline(id: Int) -> AnyPublisher<String, Error> {
        fetchUsuarioCombineLegacy(id: id)
            .flatMap { usuario in fetchDetalleCombineLegacy(usuario: usuario) }
            .map { $0.uppercased() }
            .retry(2)
            .eraseToAnyPublisher()
    }

    static func fetchUsuarioCombineLegacy(_ id: Int) -> AnyPublisher<String, Error> {
        Just("usuario \(id)").setFailureType(to: Error.self).eraseToAnyPublisher()
    }
    static func fetchDetalleCombineLegacy(usuario: String) -> AnyPublisher<String, Error> {
        Just("detalle").setFailureType(to: Error.self).eraseToAnyPublisher()
    }

    // TODO: implementa la versión async/await equivalente


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: busqueda en tiempo real completa
    // Implementa la lógica completa de un buscador usando la herramienta más adecuada:
    // - Campo de texto con debounce 300ms
    // - Ignora queries vacías y duplicadas
    // - Cancela el request anterior si llega uno nuevo
    // - Expone un @Published var resultados: [String] para la vista
    // Puedes usar Combine, async/await, o una combinación.
    // Justifica tu elección.

    // TODO: implementa BuscadorViewModel
}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   a) async/await — operación única, secuencial → más legible, sin estado continuo
//   b) Combine (debounce + switchToLatest) O async/await con debounce manual
//      En 2026 Combine sigue siendo más idiomático para este patrón
//   c) Combine — combineLatest de 5 streams es trivial en Combine, complejo en async
//   d) async/await con AsyncStream para los progress updates
//      URLSession ya expone progreso con delegates o bytes(for:)
//   e) Combine — NotificationCenter.publisher es idiomático y bien integrado
//
// EJ 2:
//   static func primerosResultados(_ pub: AnyPublisher<[String], Never>) async -> [String] {
//       // Opción A: .values + for await (más limpio en Swift 5.9+)
//       for await resultado in pub.values {
//           return resultado  // primer valor → retornamos
//       }
//       return []
//
//       // Opción B: withCheckedContinuation (más compatible)
//       // return await withCheckedContinuation { continuation in
//       //     var cancellable: AnyCancellable?
//       //     cancellable = pub.first().sink { valor in
//       //         continuation.resume(returning: valor)
//       //         cancellable = nil
//       //     }
//       // }
//   }
//
// EJ 3:
//   static func cargarDatosCombine() -> AnyPublisher<Data, Error> {
//       Future { promise in
//           Task {
//               do {
//                   let data = try await cargarDatosAsync()
//                   promise(.success(data))
//               } catch {
//                   promise(.failure(error))
//               }
//           }
//       }
//       .eraseToAnyPublisher()
//   }
//
// EJ 4: Versión async/await
//   static func modernoPipeline(id: Int) async throws -> String {
//       var lastError: Error?
//       for _ in 0...2 {  // intento inicial + 2 reintentos
//           do {
//               let usuario = try await fetchUsuarioAsync(id: id)
//               let detalle = try await fetchDetalleAsync(usuario: usuario)
//               return detalle.uppercased()
//           } catch {
//               lastError = error
//           }
//       }
//       throw lastError!
//   }
//   Más legible: sí. ¿Pierde algo? El retry es más explícito (más código).
//   A cambio, el retry podría tener backoff exponencial fácilmente.
//
// EJ 5: Solución mixta (la más pragmática):
//   @MainActor
//   class BuscadorViewModel: ObservableObject {
//       @Published var resultados: [String] = []
//       private let campo = PassthroughSubject<String, Never>()
//       private var cancellables = Set<AnyCancellable>()
//
//       init() {
//           campo
//               .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
//               .removeDuplicates()
//               .filter { !$0.isEmpty }
//               .map { query -> AnyPublisher<[String], Never> in
//                   Future { promise in
//                       Task {
//                           let r = try? await self.buscarAsync(query)
//                           promise(.success(r ?? []))
//                       }
//                   }.eraseToAnyPublisher()
//               }
//               .switchToLatest()
//               .assign(to: &$resultados)
//       }
//
//       func actualizarCampo(_ texto: String) { campo.send(texto) }
//
//       private func buscarAsync(_ query: String) async throws -> [String] {
//           try await Task.sleep(for: .milliseconds(200))
//           return ["Resultado: \(query)"]
//       }
//   }
//   Justificación: debounce + switchToLatest es más elegante en Combine.
//   La lógica de la búsqueda en sí usa async/await (más legible para el equipo).
