// =============================================================================
// MÓDULO 10 · Performance & Debug — Main Thread Hangs
// =============================================================================
// Prerequisito: 02_Concurrency/*, 01_Instruments.swift
// Nivel: Senior
// =============================================================================

import Foundation
import SwiftUI
import os.log


// MARK: - ¿POR QUÉ EL MAIN THREAD ES SAGRADO?
//
// El main thread tiene dos responsabilidades:
//   1. Renderizar la UI (60fps → 16ms por frame, 120fps → 8ms por frame)
//   2. Procesar eventos del usuario (toques, gestos, teclado)
//
// Si bloqueas el main thread por más de 16ms → dropped frames (jank visible).
// Si lo bloqueas por más de ~100ms → el usuario percibe la app como "congelada".
// Si lo bloqueas por más de ~8 segundos → Watchdog de iOS mata la app (SIGSEGV 0x8badf00d).
//
// El código de 0x8badf00d (ate bad food) es el identificador de Watchdog terminations.
// Aparece en los crash logs de producción — un senior debe reconocerlo.
//
// Fuentes comunes de bloqueo del main thread:
//   · JSON parsing de respuestas grandes
//   · Lectura/escritura de archivos
//   · Procesamiento de imágenes
//   · Operaciones de base de datos (CoreData/SwiftData sin background context)
//   · Llamadas síncronas a la red (URLSession.data(for:) síncrono — no existe en async API)
//   · Cálculos pesados (crypto, compresión, ML)


// MARK: - CONCEPTO 1: Detectar trabajo en el main thread

// Herramientas para detectar bloqueos:
//   1. Main Thread Checker (Xcode) → detecta accesos a UI desde background threads
//   2. Time Profiler (Instruments) → muestra qué código corre en el main thread
//   3. Hangs instrument → detecta hangs de > 100ms automáticamente
//   4. MetricKit → datos reales de usuarios en producción (hangs, OOM)

// Señal rápida en código — detectar si estás en el main thread:
func assertMainThread(file: String = #file, line: Int = #line) {
    assert(Thread.isMainThread, "Este código debe ejecutarse en el main thread — \(file):\(line)")
}

func assertBackgroundThread(file: String = #file, line: Int = #line) {
    assert(!Thread.isMainThread, "Este código NO debe ejecutarse en el main thread — \(file):\(line)")
}


// MARK: - CONCEPTO 2: Patrones de bloqueo comunes y sus soluciones

// ── PATRÓN 1: JSON parsing pesado ─────────────────────────────────────────────

struct LargeResponse: Decodable {
    let items: [ResponseItem]
}
struct ResponseItem: Decodable {
    let id: Int
    let title: String
    let description: String
}

// ❌ Parsear respuesta grande en el main thread
@MainActor
func loadFeedBad() async throws -> LargeResponse {
    let url = URL(string: "https://api.example.com/feed")!
    let (data, _) = try await URLSession.shared.data(from: url)

    // data(from:) suspende correctamente, pero el decode corre en @MainActor
    // Si la respuesta tiene 1000 items y tarda 50ms → dropped frames
    return try JSONDecoder().decode(LargeResponse.self, from: data)
}

// ✅ Mover el decode a background con Task.detached
@MainActor
func loadFeedGood() async throws -> LargeResponse {
    let url = URL(string: "https://api.example.com/feed")!
    let (data, _) = try await URLSession.shared.data(from: url)

    // Mover el parsing a un thread de background
    return try await Task.detached(priority: .userInitiated) {
        try JSONDecoder().decode(LargeResponse.self, from: data)
    }.value
    // El resultado vuelve automáticamente al @MainActor del caller
}


// ── PATRÓN 2: Lectura de archivos grandes ─────────────────────────────────────

// ❌ Leer archivo grande en el main thread
func loadConfigBad() -> Data? {
    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("large_config.json")
    return try? Data(contentsOf: url)  // bloquea el main thread
}

// ✅ Leer en background, volver al main actor para actualizar UI
@MainActor
func loadConfigGood() async -> Data? {
    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("large_config.json")

    return await Task.detached(priority: .utility) {
        try? Data(contentsOf: url)
    }.value
}


// ── PATRÓN 3: Operaciones de BD en SwiftData ──────────────────────────────────

// SwiftData crea un ModelContext vinculado al main actor por defecto.
// Para operaciones pesadas (imports masivos, migraciones), usa un context en background.

// ❌ Insertar 10.000 registros en el main context → jank garantizado
// ✅ Usar ModelContext en background con Task.detached
// (ver Módulo 05_SwiftData/02_Context.swift para el patrón completo)


// ── PATRÓN 4: Procesamiento de imágenes ──────────────────────────────────────

// ❌ Redimensionar imagen en el main thread
func resizeImageBad(data: Data, targetSize: CGSize) -> Data? {
    // Procesamiento de imagen — puede tardar decenas de ms
    guard let image = UIImage(data: data) else { return nil }
    let renderer = UIGraphicsImageRenderer(size: targetSize)
    return renderer.jpegData(withCompressionQuality: 0.8) { ctx in
        image.draw(in: CGRect(origin: .zero, size: targetSize))
    }
}

// ✅ Mover el procesamiento a background
func resizeImageGood(data: Data, targetSize: CGSize) async -> Data? {
    await Task.detached(priority: .userInitiated) {
        guard let image = UIImage(data: data) else { return nil }
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.jpegData(withCompressionQuality: 0.8) { ctx in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }.value
}


// MARK: - CONCEPTO 3: Main Thread Checker de Xcode

// Main Thread Checker (MTC) detecta accesos a UIKit/AppKit desde background threads.
// Se activa automáticamente en Debug builds.
//
// Cómo activarlo: Product > Scheme > Edit Scheme > Run > Diagnostics > Main Thread Checker
//
// Cuando detecta un problema, Xcode pausa la app y muestra:
// "UIView.frame must be used from main thread only"
//
// El error más común que detecta:
//   · Actualizar @Published desde un background thread (antes de @MainActor)
//   · Acceder a UIApplication desde background
//   · Llamar a reloadData() de UITableView desde background

// Código que MTC detectaría:
final class BadViewModel: ObservableObject {
    @Published var items: [String] = []

    func loadData() {
        // Task.detached corre en background
        Task.detached {
            let newItems = ["a", "b", "c"]
            // ❌ @Published debe actualizarse en @MainActor
            // MTC lanzaría una advertencia aquí
            self.items = newItems  // acceso desde background
        }
    }
}

// ✅ Corrección con @MainActor
@MainActor
final class GoodViewModel: ObservableObject {
    @Published var items: [String] = []

    func loadData() {
        Task.detached {
            let newItems = ["a", "b", "c"]
            // Volver al main actor explícitamente
            await MainActor.run {
                self.items = newItems  // ✅ seguro
            }
        }
    }
}


// MARK: - CONCEPTO 4: Hangs instrument y MetricKit

// Para apps en producción, MetricKit recoge métricas reales de usuarios:
//   · MXHangDiagnostic → hangs de > 250ms
//   · MXCrashDiagnostic → crashes (incluyendo Watchdog 0x8badf00d)
//   · MXMemoryDiagnostic → OOM terminations

import MetricKit

final class MetricsHandler: NSObject, MXMetricManagerSubscriber {

    static let shared = MetricsHandler()

    override init() {
        super.init()
        MXMetricManager.shared.add(self)
    }

    // Se llama diariamente con métricas del día anterior
    func didReceive(_ payloads: [MXMetricPayload]) {
        for payload in payloads {
            if let hangs = payload.applicationResponsivenessMetrics {
                // Número de hangs por severidad
                let logger = Logger(subsystem: "com.myapp", category: "Metrics")
                logger.info("Hangs 250ms+: \(hangs.histogrammedApplicationHangTime)")
            }
        }
    }

    // Se llama cuando hay un diagnóstico de hang/crash
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads {
            // Los hang diagnostics incluyen el call stack del hang
            if let hangDiagnostics = payload.hangDiagnostics {
                for hang in hangDiagnostics {
                    let logger = Logger(subsystem: "com.myapp", category: "Hangs")
                    logger.fault("Hang detectado: \(hang.callStackTree.description)")
                }
            }
        }
    }
}


// MARK: - CONCEPTO 5: Reglas para evitar hangs

// Guía práctica que se puede aplicar en code review:
//
//   NUNCA en @MainActor / sin async:
//     · Data(contentsOf:) para archivos > 100KB
//     · URLSession.data(for:) síncrono (no existe en modern API, pero cuidado con semaphores)
//     · JSONDecoder().decode() para respuestas > ~500 items
//     · Operaciones criptográficas (hashing, cifrado)
//     · Compresión/descompresión de datos
//     · Procesamiento de imágenes
//     · Acceso a CoreData/SwiftData sin background context
//
//   SIEMPRE:
//     · Mover trabajo pesado a Task.detached(priority: .userInitiated)
//     · Actualizar UI solo desde @MainActor
//     · Verificar que el actor correcto en code review


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum MainThreadExercises
// =============================================================================

enum MainThreadExercises {

    // MARK: EJ 1 — ⭐⭐ Identificar el bloqueo
    // ¿Qué bloquea el main thread en este código? ¿Cómo lo corriges?

    @MainActor
    static func loadAndDisplay(folderURL: URL) async throws -> [String] {
        // Listar todos los archivos de un directorio grande
        let files = try FileManager.default.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.fileSizeKey],
            options: .skipsHiddenFiles
        )

        // Leer y procesar cada archivo
        var results: [String] = []
        for file in files {
            let data = try Data(contentsOf: file)  // ← ¿problema aquí?
            let text = String(data: data, encoding: .utf8) ?? ""
            results.append(text.uppercased())
        }
        return results
    }


    // MARK: EJ 2 — ⭐⭐⭐ Código 0x8badf00d
    // Este código puede causar un Watchdog termination. Identifica por qué.

    @MainActor
    static func syncDatabaseOnLaunch() {
        // Sincronizar con el servidor al arrancar la app
        let semaphore = DispatchSemaphore(value: 0)
        var syncedData: Data?

        // ← ¿qué pasa si esto tarda más de 8 segundos?
        URLSession.shared.dataTask(with: URL(string: "https://api.example.com/sync")!) { data, _, _ in
            syncedData = data
            semaphore.signal()
        }.resume()

        semaphore.wait()  // ← BLOQUEA el main thread hasta que responda la red
        _ = syncedData
    }


    // MARK: EJ 3 — ⭐⭐⭐ Refactorizar para no bloquear
    // Refactoriza syncDatabaseOnLaunch() para que no bloquee el main thread.
    // Usa async/await correctamente.

    // Tu implementación aquí


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: detectar el actor incorrecto
    // ¿Este ViewModel tiene trabajo pesado en el actor incorrecto? ¿Dónde?

    @Observable @MainActor
    final class SearchViewModel {
        var results: [String] = []
        var isSearching = false
        private let allItems = Array(0..<100_000).map { "item_\($0)" }

        func search(query: String) async {
            isSearching = true

            // ← ¿este trabajo corre en qué actor? ¿es correcto?
            let filtered = allItems.filter {
                $0.localizedCaseInsensitiveContains(query)
            }

            results = filtered
            isSearching = false
        }
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Data(contentsOf:) es una llamada bloqueante de I/O.
//   Si el directorio tiene 100 archivos de 1MB cada uno → 100 operaciones de disco
//   bloqueando el main thread → jank total.
//   Corrección:
//   static func loadAndDisplay(folderURL: URL) async throws -> [String] {
//       let files = try FileManager.default.contentsOfDirectory(...)
//       return try await Task.detached(priority: .userInitiated) {
//           var results: [String] = []
//           for file in files {
//               let data = try Data(contentsOf: file)
//               results.append(String(data: data, encoding: .utf8)?.uppercased() ?? "")
//           }
//           return results
//       }.value
//   }
//
// EJ 2: semaphore.wait() bloquea el main thread indefinidamente.
//   Si la respuesta tarda > 8 segundos (timeout de red, servidor lento),
//   el Watchdog mata la app con código 0x8badf00d.
//   Señal en el crash log: "Exception Type: EXC_CRASH (SIGKILL)"
//   "Exception Subtype: SIGKILL" con "Exception Code: 0x8badf00d"
//   También: usar DispatchSemaphore.wait() en el main thread ES el problema —
//   el main thread nunca debe bloquearse esperando una operación async.
//
// EJ 3:
//   @MainActor static func syncDatabaseOnLaunch() async {
//       guard let url = URL(string: "https://api.example.com/sync") else { return }
//       do {
//           let (data, _) = try await URLSession.shared.data(from: url)
//           // Procesar data — si es pesado, mover a background
//           _ = data
//       } catch {
//           print("Sync failed: \(error)")
//       }
//   }
//
// EJ 4: El filtro de 100.000 elementos corre en @MainActor.
//   allItems.filter { ... } es trabajo de CPU puro y puede tardar varios ms.
//   Con 100.000 items y una búsqueda por letra, esto BLOQUEA el main thread en cada keystroke.
//   Corrección:
//   func search(query: String) async {
//       isSearching = true
//       let items = allItems  // capturar fuera del actor
//       let filtered = await Task.detached(priority: .userInitiated) {
//           items.filter { $0.localizedCaseInsensitiveContains(query) }
//       }.value
//       results = filtered   // vuelve a @MainActor para actualizar UI
//       isSearching = false
//   }
