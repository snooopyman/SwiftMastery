//
//  08_ApproachableConcurrency.swift
//  SwiftMastery
//
//  Created by Armando Cáceres on 5/4/26.
//

// =============================================================================
// MÓDULO 08 · Concurrencia — Approachable Concurrency (Swift 6.2)
// =============================================================================
// Fuente: WWDC25 Session 268 — "Adopción de la concurrencia en Swift"
// Prerequisito: módulos 01–07 (especialmente 02_Tasks y 04_Actors)
// Nivel: Senior / Swift 6.2 / Xcode 26
// =============================================================================

import Foundation
import UIKit


// MARK: - ¿QUÉ ES APPROACHABLE CONCURRENCY?
//
// Swift 6.0 resolvió los data races con strict concurrency, pero el modelo
// era difícil de adoptar: todo el código existente se llenaba de errores
// de compilación de golpe.
//
// Swift 6.2 introduce "Approachable Concurrency": un modelo PROGRESIVO
// donde introduces concurrencia en capas, sin necesidad de reescribir todo
// de una vez. El compilador te guía en cada paso.
//
// Las dos novedades clave de Swift 6.2:
//   · @concurrent      — nueva forma de mover trabajo al cooperative pool
//   · nonisolated(unsafe) — escape hatch para propiedades, no métodos
//
// Build setting que lo activa:
//   SWIFT_APPROACHABLE_CONCURRENCY = YES
//   (reemplaza a SWIFT_STRICT_CONCURRENCY = complete en proyectos Xcode 26)


// MARK: - CONCEPTO 1: El modelo progresivo en 4 etapas
//
// Apple presenta un camino con 4 etapas. Puedes entrar en cualquier etapa
// según las necesidades de tu app. No tienes que llegar a la etapa 4.
//
// ┌────────────────────────────────────────────────────────────────────────┐
// │  ETAPA 1 — Single-threaded                                             │
// │  Todo corre en el main actor. Sin concurrencia.                        │
// │  El código es síncrono y fácil de razonar.                             │
// │                                                                        │
// │  ETAPA 2 — Async/await para latencia                                   │
// │  Añades `async` para operaciones lentas (red, disco).                  │
// │  El hilo se SUSPENDE pero no cambia de actor.                          │
// │  La UI sigue respondiendo durante el await.                            │
// │                                                                        │
// │  ETAPA 3 — @concurrent para trabajo pesado                             │
// │  Marcas funciones con @concurrent para moverlas al cooperative pool.   │
// │  El compilador detecta accesos inseguros automáticamente.              │
// │                                                                        │
// │  ETAPA 4 — actor para estado compartido                                │
// │  Introduces actores cuando múltiples tasks necesitan compartir datos.  │
// └────────────────────────────────────────────────────────────────────────┘
//
// La clave: puedes quedarte en Etapa 2 si tu app no hace trabajo pesado.
// No necesitas actores si no compartes estado entre tasks concurrentes.


// MARK: - CONCEPTO 2: @concurrent — la novedad principal de Swift 6.2
//
// @concurrent marca una función async para que SIEMPRE corra en el
// cooperative thread pool — nunca en el main actor, aunque la llames
// desde @MainActor.
//
// Antes (Swift 6.0): para trabajo pesado off-main necesitabas Task.detached.
// Ahora (Swift 6.2): @concurrent expresa la intención en la función misma,
// no en el call site. El caller escribe `await` como siempre.

// Sin @concurrent — si lo llamas desde @MainActor, corre en @MainActor:
func decodeImageOld(_ data: Data) async -> UIImage? {
    // Este trabajo pesado bloquearía el main actor
    // (aunque no "bloquee" un thread, satura el main actor)
    UIImage(data: data)
}

// Con @concurrent — siempre corre en el cooperative pool, sin importar quién llama:
@concurrent
func decodeImage(_ data: Data) async -> UIImage? {
    // Ahora el compilador garantiza que esto NO corre en @MainActor.
    // El caller puede ser @MainActor — el hop ocurre automáticamente.
    UIImage(data: data)
}

// Cómo se usa desde @MainActor (igual que cualquier función async):
@MainActor
func loadAndDisplay(url: URL) async throws {
    let (data, _) = try await URLSession.shared.data(from: url)

    // El await hace el hop al cooperative pool automáticamente:
    let image = await decodeImage(data)

    // Volvemos a @MainActor para la UI:
    // view.image = image  ✅ — estamos de vuelta en @MainActor
}


// MARK: - CONCEPTO 3: @concurrent vs Task.detached — diferencias clave
//
// Ambos mueven trabajo fuera del main actor. ¿Cuál usar?
//
// ┌─────────────────────────────────────────────────────────────────────────┐
// │  @concurrent                       Task.detached                        │
// │  · Atributo de la función          · Creación de task en el call site   │
// │  · Structured concurrency (safe)   · Unstructured (puede escapar scope) │
// │  · El caller usa `await` normal    · El caller crea una Task explícita  │
// │  · Cancelación propagada           · Sin cancelación automática         │
// │  · Funciona con async let          · No funciona con async let           │
// │  · El compilador verifica Sendable · El compilador verifica Sendable    │
// │  · Preferido en Swift 6.2          · Válido para casos legacy/control   │
// └─────────────────────────────────────────────────────────────────────────┘
//
// REGLA: Usar @concurrent por defecto. Task.detached solo cuando necesites
// control explícito sobre el ciclo de vida (sin cancelación del padre, etc.)

// ❌ Patrón antiguo — Task.detached para trabajo pesado:
@MainActor
func loadImageOld(url: URL) async throws -> UIImage? {
    let (data, _) = try await URLSession.shared.data(from: url)

    return try await Task.detached(priority: .userInitiated) {
        UIImage(data: data)
    }.value
    // Problemas: crea una task sin estructura, verbose, no propagación de cancelación
}

// ✅ Patrón moderno — @concurrent:
@MainActor
func loadImageNew(url: URL) async throws -> UIImage? {
    let (data, _) = try await URLSession.shared.data(from: url)
    return await decodeImage(data)
    // Limpio, estructurado, cancelación propagada, el compilador verifica todo
}


// MARK: - CONCEPTO 4: @concurrent y Sendable — qué verifica el compilador

// Cuando una función es @concurrent, el compilador verifica que los
// tipos que pasan entre el main actor y el cooperative pool sean Sendable.

struct ImageRequest: Sendable {  // ✅ struct es Sendable
    let url: URL
    let maxSize: CGSize
}

// ✅ ImageRequest es Sendable — puede cruzar el boundary sin problemas:
@concurrent
func process(_ request: ImageRequest) async -> UIImage? {
    // request puede usarse aquí con seguridad
    nil
}

// Una clase mutable NO es Sendable:
class MutableConfig {
    var quality: Int = 80
}

// ❌ ERROR: 'MutableConfig' no es Sendable — no puede cruzar a @concurrent
// @concurrent
// func processWithConfig(_ config: MutableConfig) async -> UIImage? { nil }

// Soluciones:
// 1. Convertir a struct (preferido)
// 2. Convertir a actor
// 3. Capturar solo los valores primitivos que necesitas (Int, String, etc.)

@concurrent
func processWithQuality(_ quality: Int) async -> UIImage? {
    // Int es Sendable — sin problema
    nil
}


// MARK: - CONCEPTO 5: @concurrent con async let y TaskGroup
//
// Una de las ventajas de @concurrent sobre Task.detached:
// funciona perfectamente con concurrencia estructurada.

@concurrent
func resize(_ image: UIImage, to size: CGSize) async -> UIImage {
    // Simulación de trabajo pesado
    image
}

@concurrent
func applyFilter(_ image: UIImage, name: String) async -> UIImage {
    image
}

// @concurrent + async let → paralelismo estructurado con trabajo pesado:
@MainActor
func processImagePipeline(_ image: UIImage) async -> UIImage {
    // Ambas operaciones corren en el cooperative pool EN PARALELO:
    async let resized  = resize(image, to: CGSize(width: 800, height: 600))
    async let filtered = applyFilter(image, name: "CISepiaTone")

    // Si se cancela el scope padre, ambas se cancelan automáticamente:
    let (r, f) = await (resized, filtered)

    // Combinar resultados (en este caso simplificado, devolvemos uno):
    _ = f
    return r
}


// MARK: - CONCEPTO 6: nonisolated(unsafe) — el escape hatch de propiedades
//
// DISTINTO de `nonisolated` (que aplica a métodos).
// `nonisolated(unsafe)` aplica a PROPIEDADES ALMACENADAS.
//
// Le dice al compilador: "esta propiedad puede accederse desde cualquier
// contexto — yo garantizo la thread safety, no el compilador."
//
// Cuándo tiene sentido:
//   · Propiedades inicializadas UNA VEZ antes de cualquier concurrencia
//   · Wrappers sobre objetos ObjC ya thread-safe internamente
//   · Migraciones legacy donde refactorizar no es viable aún
//
// ⚠️ PELIGRO: el compilador no verifica nada. Usarlo mal = data race silencioso.

@MainActor
class AppEnvironment {
    // Esta propiedad se setea en el AppDelegate antes de cualquier
    // tarea concurrente — es seguro, pero el compilador no puede saberlo.
    nonisolated(unsafe) var apiKey: String = ""

    // NO usar nonisolated(unsafe) en propiedades que cambian después del init:
    // nonisolated(unsafe) var currentUser: User?  ← PELIGROSO
}

// nonisolated sin (unsafe) — aplica a MÉTODOS, no a propiedades:
actor Cache {
    let name: String  // let → nonisolated implícito, sin unsafe

    init(name: String) { self.name = name }

    nonisolated func description() -> String {
        "Cache(\(name))"  // accede a `let` — seguro
    }
}


// MARK: - CONCEPTO 7: @MainActor por defecto — implicaciones en Xcode 26
//
// Con SWIFT_APPROACHABLE_CONCURRENCY = YES (o el equivalente en Xcode 26),
// los nuevos tipos definidos en el módulo principal de una app reciben
// @MainActor isolation por defecto.
//
// Implicaciones que debes entender:
//
// 1. Task.init hereda @MainActor — si tu código es @MainActor por defecto,
//    una Task { } también corre en @MainActor. Para escapar: Task.detached
//    o una función @concurrent.
//
// 2. Las funciones @concurrent son el puente hacia el cooperative pool
//    sin necesidad de Task.detached explícito.
//
// 3. Los protocolos NO heredan la isolation por defecto — solo tipos concretos.
//    Si un protocolo es adoptado por un tipo @MainActor, sus métodos
//    deben marcarse @MainActor explícitamente si lo necesitan.

// Con @MainActor por defecto, este código:
class ViewModel {
    var items: [String] = []

    func load() {
        Task {
            // ← Esta Task hereda @MainActor — corre en el main thread
            // Cualquier trabajo pesado aquí SATURARÁ el main actor
            // aunque no "bloquee" en el sentido clásico
        }

        Task.detached {
            // ← Esta Task NO hereda — corre en el cooperative pool
            // Pero es unstructured y verbose
        }
    }

    @concurrent
    func heavyWork() async -> [String] {
        // ← Corre en el cooperative pool, aunque ViewModel sea @MainActor
        // Esta es la forma correcta en Swift 6.2
        []
    }
}


// =============================================================================
// MARK: - ÁRBOL DE DECISIÓN — qué herramienta usar (referencia rápida)
// =============================================================================
//
// Pregunta 1: ¿Necesitas esperar una operación lenta (red, disco)?
//   → async/await sin cambiar isolation. El thread se suspende, no bloquea.
//
// Pregunta 2: ¿Necesitas hacer trabajo pesado CPU (decode, compresión, cálculo)?
//   → @concurrent en la función. El trabajo sale del main actor automáticamente.
//
// Pregunta 3: ¿Número fijo de operaciones paralelas (2-4)?
//   → async let + funciones @concurrent
//
// Pregunta 4: ¿Número dinámico de operaciones paralelas (array de N elementos)?
//   → TaskGroup con funciones @concurrent dentro
//
// Pregunta 5: ¿Necesitas compartir estado mutable entre tasks concurrentes?
//   → actor
//
// Pregunta 6: ¿Callback de sistema (delegate, closure @escaping) que actualiza UI?
//   → Task { @MainActor in ... } o Task.init (hereda @MainActor si ya estás en él)
//
// Pregunta 7: ¿Clase ObjC legacy thread-safe que necesitas pasar entre actores?
//   → @unchecked Sendable (ver Módulo 06)
//
// Pregunta 8: ¿Propiedad que inicializas una vez antes de cualquier concurrencia?
//   → nonisolated(unsafe) (con cuidado)
//
// ┌──────────────────────────────────────────────────────────────────────┐
// │  Operación lenta (I/O)    → async/await                              │
// │  Trabajo pesado (CPU)     → @concurrent                              │
// │  Paralelo fijo            → async let                                │
// │  Paralelo dinámico        → TaskGroup                                │
// │  Estado compartido        → actor                                    │
// │  Callback → UI            → Task { @MainActor in }                   │
// │  Tipo legacy thread-safe  → @unchecked Sendable                      │
// │  Propiedad init-once      → nonisolated(unsafe)                      │
// └──────────────────────────────────────────────────────────────────────┘


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum ApproachableConc
// =============================================================================

enum ApproachableConc {

    // MARK: EJ 1 — ⭐⭐ ¿Qué herramienta?
    // Para cada escenario, elige la herramienta correcta y explica por qué.
    //
    // A) Descargar el JSON de perfil de un usuario desde una API REST.
    // B) Procesar 500 imágenes redimensionándolas a thumbnail.
    // C) Mantener un contador de peticiones en vuelo accesible desde varias tasks.
    // D) Escuchar eventos de WebSocket que llegan como callbacks.
    // E) Comparar 10 strings para ordenar un array.

    // Tu respuesta aquí (conceptual)


    // MARK: EJ 2 — ⭐⭐⭐ ¿Compila? ¿Por qué?
    // Indica si cada bloque compila con SWIFT_APPROACHABLE_CONCURRENCY = YES
    // y strict concurrency. Si no compila, explica el error y cómo arreglarlo.

    class Report {
        var title: String = ""
        var pages: Int = 0
    }

    struct ReportData: Sendable {
        let title: String
        let pages: Int
    }

    // Bloque A:
    @concurrent
    static func generateA(_ report: Report) async -> String {
        report.title  // ¿Compila?
    }

    // Bloque B:
    @concurrent
    static func generateB(_ data: ReportData) async -> String {
        data.title  // ¿Compila?
    }

    // Bloque C:
    @MainActor
    static func bloque_c() async {
        let report = Report()
        report.title = "Informe 2026"
        let result = await generateA(report)  // ¿Compila?
        _ = result
    }


    // MARK: EJ 3 — ⭐⭐⭐ Refactoriza a @concurrent
    // Este código funciona pero usa Task.detached que es verbose y sin estructura.
    // Reescríbelo usando @concurrent y async let.

    static func processFilesOld(paths: [String]) async -> [String] {
        var results: [String] = []
        for path in paths {
            let result = try? await Task.detached(priority: .utility) {
                path.uppercased()  // simulación de trabajo pesado
            }.value
            if let result { results.append(result) }
        }
        return results
    }

    // Tu implementación aquí usando @concurrent + TaskGroup:
    static func processFilesNew(paths: [String]) async -> [String] {
        []
    }


    // MARK: EJ 4 — ⭐⭐⭐ Pipeline con @concurrent + actor
    // Implementa un pipeline de procesamiento de imágenes:
    //   1. Descargar datos (async, en @MainActor)
    //   2. Decodificar imagen (@concurrent)
    //   3. Redimensionar (@concurrent)
    //   4. Guardar en caché (actor)
    //   5. Mostrar en UI (@MainActor)
    //
    // Diseña las firmas y el flujo (no necesitas implementar el body de cada función).

    actor ImageCache2 {
        private var cache: [URL: UIImage] = [:]

        func store(_ image: UIImage, for url: URL) {
            cache[url] = image
        }

        func retrieve(for url: URL) -> UIImage? {
            cache[url]
        }
    }

    // Tu diseño aquí


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: ¿es nonisolated(unsafe) correcto aquí?
    // Para cada caso, indica si nonisolated(unsafe) es correcto o peligroso.
    // Si es peligroso, indica la alternativa correcta.

    // Caso A: configuración leída desde un plist al arrancar la app,
    //         nunca modificada después.
    @MainActor
    class AppConfig2 {
        nonisolated(unsafe) var serverURL: String = "https://api.example.com"
        // ¿Correcto o peligroso?
    }

    // Caso B: caché de imágenes que se actualiza en background y se lee en main.
    @MainActor
    class ImageCacheBad {
        nonisolated(unsafe) var images: [String: UIImage] = [:]
        // ¿Correcto o peligroso?
    }

    // Caso C: un NSObject de un SDK de terceros documentado como thread-safe.
    final class ThirdPartySDK: NSObject {
        func performOperation() -> String { "result" }
    }

    @MainActor
    class Wrapper {
        nonisolated(unsafe) let sdk = ThirdPartySDK()
        // ¿Correcto o peligroso?
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   A) async/await — es I/O, el thread se suspende mientras espera la red.
//      No necesitas salir del main actor para esto.
//   B) @concurrent en una función de resize + TaskGroup para procesar las 500.
//      El trabajo es CPU-intensivo — necesitas el cooperative pool.
//   C) actor — estado mutable compartido entre tasks concurrentes.
//   D) Task { @MainActor in } si el callback viene de un thread del sistema
//      y necesitas actualizar la UI. O AsyncStream si quieres un flujo más limpio.
//   E) Nada especial — es síncrono y rápido. Un .sorted {} normal sin async.
//
// EJ 2:
//   Bloque A → ❌ NO compila. Report es una class no-Sendable. Cruzar una
//     referencia mutable a @concurrent es un error de strict concurrency.
//     Fix: convertir Report a struct Sendable, o pasar solo los valores que necesitas.
//   Bloque B → ✅ Compila. ReportData es Sendable (struct con String e Int).
//   Bloque C → ❌ NO compila por la misma razón que A: report es Report (no-Sendable)
//     y se captura en la llamada a generateA (que es @concurrent = boundary).
//     Fix: crear un ReportData desde report y llamar generateB.
//
// EJ 3: Implementación con @concurrent + TaskGroup:
//
//   @concurrent
//   func heavyProcess(_ path: String) async -> String {
//       path.uppercased()
//   }
//
//   func processFilesNew(paths: [String]) async -> [String] {
//       await withTaskGroup(of: String?.self) { group in
//           for path in paths {
//               group.addTask { await heavyProcess(path) }
//           }
//           var results: [String] = []
//           for await result in group {
//               if let result { results.append(result) }
//           }
//           return results
//       }
//   }
//
//   Ventajas sobre Task.detached:
//   · Structured: las tasks no pueden vivir más que el scope
//   · Cancelación propagada automáticamente
//   · Más limpio en el call site (sin .value)
//
// EJ 4: Diseño del pipeline:
//
//   @concurrent func decodeImageData(_ data: Data) async -> UIImage? { ... }
//   @concurrent func resizeImage(_ image: UIImage, to size: CGSize) async -> UIImage { ... }
//
//   @MainActor
//   func displayImage(url: URL, cache: ImageCache2) async throws {
//       if let cached = await cache.retrieve(for: url) {
//           // show cached image
//           return
//       }
//       let (data, _) = try await URLSession.shared.data(from: url)  // suspende, @MainActor
//       guard let decoded = await decodeImageData(data) else { return } // hop a concurrent
//       let resized = await resizeImage(decoded, to: CGSize(width: 200, height: 200)) // concurrent
//       await cache.store(resized, for: url)  // hop al actor
//       // show resized — volvemos a @MainActor automáticamente
//   }
//
// EJ 5:
//   Caso A → ✅ Correcto. La propiedad se inicializa antes de cualquier concurrencia
//     y es solo lectura después. El riesgo es real si alguien la escribe después — añade
//     un comentario que lo prohíba explícitamente.
//
//   Caso B → ❌ PELIGROSO. El diccionario se modifica en background y se lee en main —
//     es un data race clásico. nonisolated(unsafe) lo silencia pero no lo elimina.
//     Fix correcto: convertir ImageCacheBad en actor, o usar actor separado.
//
//   Caso C → ✅ Correcto si el SDK es realmente thread-safe por documentación.
//     Es el caso de uso canónico de nonisolated(unsafe): wrappear un tipo ObjC
//     documentado como thread-safe que el compilador no puede verificar.
//     Equivalente a @unchecked Sendable en una class wrapper.
