// =============================================================================
// MÓDULO 02 · Concurrencia — Actors
// =============================================================================
// THEORY.md → sección "Actor" y "@MainActor"
// Prerequisito: 02_Tasks.swift · 00_Foundations (heap compartido)
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿POR QUÉ existen los Actors?
//
// Ya vimos que el heap es compartido entre todos los threads.
// Si dos tasks modifican el mismo objeto a la vez → data race → crash.
//
// Soluciones anteriores a los actores:
//   · DispatchQueue serial: .sync/.async manual, fácil olvidar
//   · NSLock / os_unfair_lock: propenso a deadlocks, no verificable
//   · @synchronized (ObjC): no existe en Swift
//
// El problema con todas: el compilador NO puede verificar que las uses correctamente.
//
// Actor: la solución con garantías del COMPILADOR.
//   · Solo una task puede ejecutar código dentro del actor a la vez
//   · Cualquier acceso desde fuera requiere `await` (hopeo al actor)
//   · Swift 6 convierte los olvidos en ERRORES de compilación


// MARK: - CONCEPTO 1: Actor básico — serialización de acceso

// Sin actor — data race posible:
class UnsafeCounter {
    var count = 0
    func increment() { count += 1 }
    // Si dos tasks llaman increment() simultáneamente → count puede perderse
}

// Con actor — serializado automáticamente:
actor SafeCounter {
    var count = 0  // solo accesible desde dentro del actor sin await

    func increment() {
        count += 1  // aquí estamos DENTRO del actor — acceso síncrono seguro
    }

    func value() -> Int { count }
}

func demoActor() async {
    let counter = SafeCounter()

    // Desde fuera del actor, todo acceso requiere await:
    await counter.increment()
    await counter.increment()
    let value = await counter.value()
    print(value)  // 2 — garantizado, sin race conditions
    
    // El compilador impide acceso directo:
    // counter.count  ← ERROR: actor-isolated property can only be accessed from inside the actor
}


// MARK: - CONCEPTO 2: nonisolated — escapar del actor

actor ImageCache {
    private var cache: [String: Data] = [:]
    let maxSize: Int  // constante — no necesita aislamiento

    init(maxSize: Int) { self.maxSize = maxSize }

    func store(_ data: Data, for key: String) {
        cache[key] = data
    }

    func retrieve(for key: String) -> Data? {
        cache[key]
    }

    // nonisolated: puede llamarse sin await desde cualquier contexto
    // Solo válido si no accede a estado mutable del actor
    nonisolated func description() -> String {
        "ImageCache(maxSize: \(maxSize))"  // maxSize es let — seguro
        // cache  ← ERROR si intentaras acceder aquí: cache es mutable
    }
}


// MARK: - CONCEPTO 3: @MainActor — el actor global del main thread
//
// @MainActor es un "global actor" — un actor especial del que existe
// exactamente UNA instancia en toda la app: el main thread.
//
// Todo código marcado @MainActor corre en el main thread.
// El compilador garantiza esto en Swift 6.

@MainActor
class ViewModel {
    var title = "Cargando..."
    var items: [String] = []

    func loadData() async {
        // Estamos en @MainActor aquí
        title = "Cargando..."  // ✅ — actualiza UI en main thread

        // Para trabajo pesado, salimos del main actor:
        let result = await Task.detached {
            // Este código corre fuera de @MainActor (cooperative pool)
            return Array(1...100).map { "Item \($0)" }
        }.value

        // Volvemos automáticamente a @MainActor al hacer await:
        items = result    // ✅ — seguimos en main thread
        title = "Listo"  // ✅
    }
}

// Marcar solo un método (no toda la clase):
class MixedClass {
    @MainActor func updateUI() { /* corre en main thread */ }
    func backgroundWork() { /* corre donde sea llamado */ }
}


// MARK: - CONCEPTO 4: Actor Reentrancy — LA trampa de entrevista
//
// Un actor puede INTERCALAR trabajo en sus suspension points (await).
// Si lees estado, haces await, y luego actúas basándote en lo leído —
// el estado puede haber cambiado durante el await.
//
// Esto parece obvio pero causa bugs sutiles en producción.

actor BankAccount {
    var balance: Double = 1000.0

    // ❌ PROBLEMA DE REENTRANCY:
    func withdrawBuggy(amount: Double) async {
        // 1. Leemos el balance
        guard balance >= amount else {
            print("Saldo insuficiente")
            return
        }

        // 2. await — el actor PUEDE procesar otras llamadas aquí
        //    Otra task puede llamar withdraw() durante este await
        //    y modificar el balance antes de que sigamos
        await processPayment(amount: amount)

        // 3. Actuamos basándonos en el balance que leímos en (1)
        //    ¡Pero el balance pudo cambiar en (2)!
        balance -= amount  // posible overdraft
    }

    // ✅ CORRECCIÓN — verificar DESPUÉS del await:
    func withdrawCorrect(amount: Double) async {
        await processPayment(amount: amount)

        // Verificamos después del await, cuando somos el único corriendo
        guard balance >= amount else {
            print("Saldo insuficiente (verificado después del await)")
            return
        }
        balance -= amount
    }

    private func processPayment(amount: Double) async {
        // Simula llamada a pasarela de pago
        try? await Task.sleep(for: .milliseconds(100))
    }
}

// REGLA: Nunca asumas que el estado es el mismo antes y después de un await
//         dentro de un actor. El actor puede interleave trabajo en ese punto.


// MARK: - CONCEPTO 5: Hopear entre actores

actor Database {
    func fetch(id: String) async -> String {
        "data-\(id)"
    }
}

@MainActor
class DataViewController {
    let db = Database()
    var displayText = ""

    func loadAndDisplay(id: String) async {
        // Estamos en @MainActor

        // Hop al actor Database (await = cambio de actor):
        let data = await db.fetch(id: id)

        // Volvemos automáticamente a @MainActor después del await:
        displayText = data  // ✅ en main thread
    }
}


// MARK: - CONCEPTO 6: actor vs class con DispatchQueue

// Antes de los actores, el patrón equivalente era:
class OldSafeCounter {
    private var count = 0
    private let queue = DispatchQueue(label: "counter")  // serial queue

    func increment() {
        queue.sync { count += 1 }  // sin esto → race condition
    }

    func value(completion: @escaping (Int) -> Void) {
        queue.async { completion(self.count) }
    }
    // Problemas: fácil olvidar el queue.sync, el compilador no lo verifica,
    // completion handlers en lugar de async/await.
}

// Con actor: todo esto lo hace el compilador automáticamente y con verificación.


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum Actors
// =============================================================================

enum Actors {

    // MARK: EJ 1 — ⭐⭐ Acceso a actor
    // ¿Cuáles de estas líneas compilan en Swift 6? ¿Por qué?

    actor Inventory {
        var stock: Int = 100
        let name: String = "Widget"

        func reserve(amount: Int) -> Bool {
            guard stock >= amount else { return false }
            stock -= amount
            return true
        }
    }

    static func ej1() async {
        let inv = Inventory()
        // Línea A: print(inv.name)
        // Línea B: print(inv.stock)
        // Línea C: print(await inv.stock)
        // Línea D: let ok = await inv.reserve(amount: 10)

        let ok = await inv.reserve(amount: 10)
        print(ok)
    }


    // MARK: EJ 2 — ⭐⭐⭐ Detecta el reentrancy bug
    // ¿Cuál es el problema en este actor? ¿En qué condición se manifiesta?

    actor TokenBucket {
        var tokens: Int = 10

        func consume() async -> Bool {
            guard tokens > 0 else { return false }
            await refillIfNeeded()  // suspension point
            tokens -= 1
            return true
        }

        private func refillIfNeeded() async {
            if tokens < 5 {
                try? await Task.sleep(for: .milliseconds(10))
                tokens = 10
            }
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ @MainActor y Task.detached
    // ¿Compila? ¿Qué actor ejecuta cada línea?

    @MainActor
    static func ej3() async {
        let value = await Task.detached {
            // ¿Qué actor/thread ejecuta este bloque?
            return 42
        }.value

        // ¿Qué actor/thread ejecuta esta línea?
        print(value)
    }


    // MARK: EJ 4 — ⭐⭐⭐ nonisolated
    // ¿Cuál de estos métodos puede ser nonisolated? ¿Por qué los otros no?

    actor Config {
        var theme: String = "dark"
        let version: String = "1.0"
        var settings: [String: String] = [:]

        // ¿Puede ser nonisolated?
        func getVersion() -> String { version }

        // ¿Puede ser nonisolated?
        func getTheme() -> String { theme }

        // ¿Puede ser nonisolated?
        func resetSettings() { settings = [:] }
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: diseña sin reentrancy bug
    // Reescribe withdraw() para que sea correcto aunque haya reentrancy.
    // Pista: la clave es CUÁNDO verificas la condición.

    actor Wallet {
        var balance: Double = 500.0

        func withdraw(amount: Double) async -> Bool {
            // ❌ Versión buggy — corrígela:
            guard balance >= amount else { return false }
            try? await Task.sleep(for: .milliseconds(50))  // simula proceso
            balance -= amount
            return true
        }
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   A: print(inv.name) → NO compila en Swift 6.
//      name es propiedad del actor, aunque sea `let`, requiere await desde fuera.
//      (Excepción: si fuera nonisolated, sí compilaría)
//   B: print(inv.stock) → NO compila. Acceso a propiedad mutable sin await.
//   C: print(await inv.stock) → Compila. Acceso correcto con await.
//   D: let ok = await inv.reserve(amount:) → Compila. Llamada correcta con await.
//
// EJ 2: El bug de reentrancy:
//   1. Task A llama consume() → tokens = 10 > 0 → pasa el guard
//   2. Task A hace await refillIfNeeded() → el actor puede procesar otras llamadas
//   3. Task B llama consume() 10 veces mientras Task A está suspendida → tokens = 0
//   4. Task A reanuda → tokens = 0, hace tokens -= 1 → tokens = -1 (negativo!)
//   Fix: verificar tokens DESPUÉS del await:
//   func consume() async -> Bool {
//       await refillIfNeeded()
//       guard tokens > 0 else { return false }  // verificar después del await
//       tokens -= 1
//       return true
//   }
//
// EJ 3: Compila.
//   Bloque Task.detached → corre en el cooperative pool (no en @MainActor)
//   print(value) → corre en @MainActor (volvemos al actor tras el await)
//
// EJ 4:
//   getVersion() → SÍ puede ser nonisolated. Solo accede a `version` que es `let`.
//   getTheme()   → NO puede ser nonisolated. `theme` es var — mutable, aislado.
//   resetSettings() → NO puede ser nonisolated. Muta `settings`.
//
// EJ 5: Fix correcto:
//   func withdraw(amount: Double) async -> Bool {
//       try? await Task.sleep(for: .milliseconds(50))  // proceso ANTES del guard
//       guard balance >= amount else { return false }  // verificar después del await
//       balance -= amount
//       return true
//   }
//   La verificación debe hacerse DESPUÉS del último await, cuando somos
//   el único corriendo en el actor y el estado es "fresco".
