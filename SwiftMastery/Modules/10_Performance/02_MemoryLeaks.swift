// =============================================================================
// MÓDULO 10 · Performance & Debug — Memory Leaks y Retain Cycles
// =============================================================================
// Prerequisito: 01_TypeSystem/02_ARC.swift, 01_Instruments.swift
// Nivel: Senior
// =============================================================================

import Foundation
import SwiftUI
import Combine


// MARK: - ¿POR QUÉ LOS MEMORY LEAKS SON CRÍTICOS?
//
// Un memory leak es un objeto que debería haberse liberado pero sigue en memoria.
// En iOS, si la app supera ~150-200MB de RAM, el sistema la mata en segundo plano.
// En apps con navegación, un leak por pantalla significa que la memoria crece
// indefinidamente con cada visita — el usuario ve la app morir eventualmente.
//
// Regla de deinit: si abres una pantalla y la cierras, el ViewModel DEBE deinit.
// Si no lo hace → hay un retain cycle → hay un leak.
//
// La forma más rápida de detectarlo durante desarrollo:
//   print("deinit \(type(of: self))") en cada ViewModel/clase importante.


// MARK: - CONCEPTO 1: El retain cycle clásico — closure captura self

// Este es el retain cycle más frecuente en Swift.

// ❌ Con retain cycle:
final class FeedViewModel_Leaky {
    var items: [String] = []
    var onUpdate: (() -> Void)?  // closure almacenada

    init() {
        // La closure captura self fuertemente
        // self → onUpdate → closure → self (CYCLE)
        onUpdate = {
            print(self.items.count)  // retiene self
        }
    }

    deinit { print("FeedViewModel_Leaky deinit") }  // NUNCA se llama
}

// ✅ Sin retain cycle:
final class FeedViewModel_Clean {
    var items: [String] = []
    var onUpdate: (() -> Void)?

    init() {
        onUpdate = { [weak self] in
            // Si self fue liberado, no hace nada — no hay crash
            print(self?.items.count as Any)
        }
    }

    deinit { print("FeedViewModel_Clean deinit") }  // SÍ se llama
}


// MARK: - CONCEPTO 2: Cuándo [weak self] vs [unowned self]

// La pregunta que siempre hacen en entrevistas.
//
// [weak self]:
//   · self se convierte en Optional<Self>
//   · Si self se libera antes de que la closure corra, self es nil (seguro)
//   · Úsalo cuando la closure puede ejecutarse DESPUÉS de que self se libere
//   · Ejemplo: completion handlers, callbacks de red, timers
//
// [unowned self]:
//   · self NO es Optional — asumes que siempre está vivo cuando la closure corra
//   · Si self se libera antes → crash (EXC_BAD_ACCESS)
//   · Úsalo SOLO cuando tienes garantía de que self vive más que la closure
//   · Ejemplo: closures que se ejecutan sincrónicamente dentro del mismo scope

// [unowned self] seguro — la closure no puede escapar más allá de self
func processImmediately(completion: () -> Void) {
    completion()  // se ejecuta sincrónicamente — self está garantizado
}

final class SafeUnowned {
    var value = 42

    func doWork() {
        // ✅ [unowned self] es seguro aquí: la closure no escapa
        // Se ejecuta sincrónicamente dentro de doWork
        processImmediately { [unowned self] in
            print(self.value)  // self está garantizado — mismo scope
        }
    }
}

// [unowned self] peligroso — la closure puede escapar después de que self muera
final class DangerousUnowned {
    var value = 42

    func scheduleWork() {
        Task { [unowned self] in  // ❌ PELIGROSO
            try? await Task.sleep(for: .seconds(5))
            // Si DangerousUnowned fue liberado durante los 5 segundos → CRASH
            print(self.value)
        }
    }
}

// Regla simple: cuando dudes, usa [weak self]. Es más seguro.
// Usa [unowned self] solo cuando puedas probar que la closure no escapa.


// MARK: - CONCEPTO 3: Retain cycles con delegate pattern

// El delegate es el segundo retain cycle más frecuente.

protocol DataDelegate: AnyObject {
    func dataDidLoad(_ data: [String])
}

// ❌ Delegate fuerte → retain cycle
final class DataService_Leaky {
    var delegate: (any DataDelegate)?  // sin weak → retiene al delegate

    func load() {
        delegate?.dataDidLoad(["item1"])
    }
}

// ✅ Delegate weak → sin retain cycle
final class DataService_Clean {
    weak var delegate: (any DataDelegate)?  // weak → no retiene

    func load() {
        delegate?.dataDidLoad(["item1"])
    }
}

// Por qué weak: el patrón es Caller(ViewController) → Service,
// y el Service notifica al Caller via delegate.
// Si el delegate fuera strong: ViewController → Service → ViewController (cycle)


// MARK: - CONCEPTO 4: Retain cycles con NotificationCenter

// NotificationCenter puede causar leaks si no eliminas los observers.

// ❌ Observer que nunca se elimina
final class LeakyObserver {
    init() {
        // Este observer retiene self para siempre — incluso después del deinit
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleNotification),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    @objc func handleNotification() {}

    deinit {
        // ❌ Sin removeObserver, la notificación puede llegar a un objeto ya liberado
        // → crash en iOS < 9.0 (en >= 9.0 se elimina automáticamente)
        // Pero el objeto puede estar "zombie" en memoria
    }
}

// ✅ Con removeObserver en deinit
final class CleanObserver {
    init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleNotification),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    @objc func handleNotification() {}

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}

// ✅ Mejor aún: usar la versión con closure y guardar el token
final class BestObserver {
    private var token: NSObjectProtocol?

    init() {
        // La versión con closure devuelve un token que se auto-elimina al soltarlo
        token = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleNotification()
        }
    }

    private func handleNotification() {}

    deinit {
        if let token { NotificationCenter.default.removeObserver(token) }
    }
}


// MARK: - CONCEPTO 5: Retain cycles con Combine

// Combine es especialmente propenso a retain cycles si no tienes cuidado.

final class CombineViewModel {
    private var cancellables = Set<AnyCancellable>()
    var value = 0

    func setup(publisher: some Publisher<Int, Never>) {

        // ❌ Retiene self fuertemente dentro del sink
        publisher.sink { value in
            self.value = value  // self retenido → si publisher vive mucho: leak
        }.store(in: &cancellables)

        // ✅ [weak self] en el sink
        publisher.sink { [weak self] value in
            self?.value = value
        }.store(in: &cancellables)
    }

    deinit {
        // cancellables.removeAll() libera todos los subscriptions automáticamente
        // al liberar la instancia (si no hay retain cycle, claro)
        print("CombineViewModel deinit")
    }
}


// MARK: - CONCEPTO 6: Timer y retain cycles

// Timer retiene su target fuertemente — otra fuente clásica de leaks.

// ❌ Timer con retain cycle
final class LeakyTimer {
    private var timer: Timer?

    func start() {
        // Timer retiene self fuertemente como target
        // self → timer → self (CYCLE)
        timer = Timer.scheduledTimer(
            timeInterval: 1.0,
            target: self,    // ← retención fuerte
            selector: #selector(tick),
            userInfo: nil,
            repeats: true
        )
    }

    @objc func tick() { print("tick") }

    deinit {
        timer?.invalidate()  // Si hay cycle, deinit nunca se llama
        print("LeakyTimer deinit")  // NUNCA se imprime
    }
}

// ✅ Timer con closure y [weak self]
final class CleanTimer {
    private var timer: Timer?

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func tick() { print("tick") }

    deinit {
        timer?.invalidate()
        print("CleanTimer deinit")  // SÍ se imprime
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum MemoryLeakExercises
// =============================================================================

enum MemoryLeakExercises {

    // MARK: EJ 1 — ⭐⭐ Encontrar el retain cycle
    // ¿Dónde está el retain cycle en este código? ¿Cómo lo corriges?

    final class NetworkManager {
        var onError: ((Error) -> Void)?
        var lastError: Error?

        func fetch(url: URL) {
            Task {
                do {
                    _ = try await URLSession.shared.data(from: url)
                } catch {
                    self.lastError = error
                    self.onError?(error)
                }
            }
        }

        func configure() {
            onError = { error in
                print("Error: \(error)")
                self.retry()  // ← ¿hay cycle aquí?
            }
        }

        func retry() { /* ... */ }
        deinit { print("NetworkManager deinit") }
    }


    // MARK: EJ 2 — ⭐⭐⭐ [weak self] vs [unowned self]
    // Para cada caso, decide si [weak self] o [unowned self] es más apropiado,
    // y explica por qué:
    //
    //   a) Una closure que se ejecuta inmediatamente (síncrona, no escapa)
    //   b) Un completion handler de URLSession (respuesta puede llegar después de deinit)
    //   c) Un observer de NotificationCenter registrado en init y eliminado en deinit
    //   d) Una animación SwiftUI con withAnimation {} (síncrona, no escapa)
    //   e) Un Timer que puede seguir corriendo después de que la VC desaparezca

    // Responde en comentario


    // MARK: EJ 3 — ⭐⭐⭐ Leak en ViewModel con @Observable
    // ¿Este ViewModel tiene un retain cycle? ¿Por qué sí o no?

    @Observable @MainActor
    final class ProfileViewModel {
        var displayName = ""
        private var updateTask: Task<Void, Never>?

        func startAutoUpdate() {
            updateTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(30))
                    self?.refresh()
                }
            }
        }

        func refresh() { displayName = "Updated: \(Date.now)" }

        deinit {
            updateTask?.cancel()
            print("ProfileViewModel deinit")
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: detectar leaks en producción
    // Tu app lleva 3 meses en producción. Crashlytics muestra OOM (out of memory)
    // en el 0.5% de sesiones, siempre en dispositivos con < 2GB RAM.
    // Describe tu proceso de investigación y las herramientas que usarías.

    // Responde en comentario

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: El cycle está en configure():
//   onError = { error in self.retry() }
//   → self retiene onUpdate (strong property)
//   → onError retiene self dentro de la closure
//   → CYCLE: self → onError → closure → self
//   Corrección: onError = { [weak self] error in self?.retry() }
//   La Task en fetch() NO es un cycle — la Task no retiene self indefinidamente,
//   solo durante su ejecución. Una vez completa, la referencia se libera.
//
// EJ 2:
//   a) [unowned self] es seguro — la closure es síncrona, self está garantizado
//   b) [weak self] — el completion puede llegar después de que la VC desaparezca
//   c) [weak self] — aunque lo eliminas en deinit, es más seguro ser defensivo
//   d) [unowned self] podría usarse — withAnimation es síncrono
//      Pero en la práctica muchos devs prefieren [weak self] por consistencia
//   e) [weak self] OBLIGATORIO — el Timer puede ejecutarse después de deinit
//
// EJ 3: NO tiene retain cycle.
//   La Task usa [weak self] → no retiene a ProfileViewModel fuertemente.
//   Si ProfileViewModel se libera, self es nil en la siguiente iteración y
//   el bucle simplemente no llama a refresh().
//   El deinit cancela la Task → el bucle termina limpiamente.
//   CORRECTO: Task { [weak self] in } es el patrón estándar para tasks en ViewModels.
//
// EJ 4: Proceso de investigación:
//   1. Crashlytics: ¿en qué pantalla ocurre el OOM? ¿Hay una pantalla común?
//      ¿El OOM ocurre tras larga sesión (leak acumulativo) o inmediatamente?
//   2. Instruments (Allocations) en dispositivo real de 2GB:
//      Navegar por la pantalla sospechosa 10 veces y volver.
//      "# Living" de ViewModels ¿sube con cada visita?
//   3. Instruments (Leaks): buscar retain cycles explícitos.
//   4. Memory Graph Debugger: inspeccionar el grafo de retención.
//      Buscar ViewModels que deberían estar deinit pero siguen en el grafo.
//   5. Añadir deinit con print/logging en producción (con flag):
//      Si deinit no se llama tras cerrar la pantalla → leak confirmado.
//   6. En producción: MetricKit o Firebase Performance para monitorizar
//      memoria a lo largo del tiempo en usuarios reales.
