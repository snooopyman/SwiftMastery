// =============================================================================
// MÓDULO 02 · Concurrencia — Sendable y Swift 6
// =============================================================================
// THEORY.md → sección "Sendable"
// Prerequisito: 04_Actors.swift
// Nivel: Intermedio → Senior (muy preguntado en entrevistas Swift 6)
// =============================================================================

import Foundation


// MARK: - ¿QUÉ ES SENDABLE Y POR QUÉ EXISTE?
//
// Cuando pasas un valor entre tasks o actores, estás cruzando una
// "boundary de concurrencia". El dato puede ser accedido desde
// diferentes threads simultáneamente.
//
// Sendable es un protocolo marcador que le dice al compilador:
// "este tipo es SEGURO para cruzar boundaries de concurrencia".
//
// En Swift 6 con strict concurrency, pasar un tipo no-Sendable
// entre actores es un ERROR de compilación — no un warning, un error.


// MARK: - CONCEPTO 1: ¿Qué tipos son Sendable automáticamente?

// Value types cuyos miembros son Sendable → automáticamente Sendable:
struct Temperature: Sendable {   // Sendable implícito (Int es Sendable)
    let celsius: Double
}

// También son Sendable automáticamente:
// · Int, Double, String, Bool y todos los tipos primitivos
// · Struct con todas sus propiedades Sendable
// · Enum con todos sus associated values Sendable
// · Tuplas de tipos Sendable
// · Optional de tipo Sendable
// · Array/Dictionary/Set de tipos Sendable

// Los actores son siempre Sendable (protegen su estado internamente):
actor SessionManager: Sendable {  // Sendable implícito en actores
    var token: String = ""
}

// Las clases NO son Sendable por defecto (estado mutable compartido = peligroso):
class NetworkClient {  // NO es Sendable
    var baseURL: String = ""
}


// MARK: - CONCEPTO 2: El error más común de Swift 6

// Este código compila en Swift 5, pero en Swift 6 es un ERROR:
class UserCache {
    var users: [String: String] = [:]
}

// ❌ ERROR en Swift 6: "Sending 'cache' risks causing data races"
// func badExample() async {
//     let cache = UserCache()
//     Task {
//         cache.users["key"] = "value"  // no-Sendable cruzando boundary
//     }
// }

// ✅ Solución 1: convertir en actor
actor UserCacheActor {
    var users: [String: String] = [:]

    func set(_ value: String, for key: String) {
        users[key] = value
    }
}

// ✅ Solución 2: convertir en struct (value type)
struct UserCacheStruct: Sendable {
    var users: [String: String] = [:]
    // Cada task tiene su propia copia — no hay estado compartido
}


// MARK: - CONCEPTO 3: @Sendable closures

// Una closure @Sendable no puede capturar valores no-Sendable.
// Task { } requiere que su closure sea @Sendable.

func demoSendableClosure() {
    let safeValue = 42       // Int es Sendable ✅
    let unsafeObj = UserCache()  // No Sendable ❌

    Task {  // la closure de Task es @Sendable
        print(safeValue)    // ✅ OK — Int es Sendable
        // print(unsafeObj.users)  // ❌ ERROR: captura de tipo no-Sendable
    }
}


// MARK: - CONCEPTO 4: @unchecked Sendable — la válvula de escape

// A veces tienes una clase que ES thread-safe pero el compilador no puede
// demostrarlo automáticamente (porque usa un lock manual, por ejemplo).
// @unchecked Sendable le dice al compilador "confía en mí, es seguro".
//
// PELIGRO: tú eres responsable de garantizar la thread safety. El compilador
// no verifica nada — solo deja de quejarse.

final class ThreadSafeCache: @unchecked Sendable {
    private var cache: [String: Data] = [:]
    private let lock = NSLock()  // proteges tú manualmente

    func set(_ data: Data, for key: String) {
        lock.withLock { cache[key] = data }
    }

    func get(_ key: String) -> Data? {
        lock.withLock { cache[key] }
    }
}

// Cuándo usar @unchecked Sendable:
//   ✅ Clase legacy con lock manual que no puedes refactorizar
//   ✅ Wrapper sobre tipos ObjC que son thread-safe por documentación
//   ❌ NUNCA como atajo para silenciar errores sin implementar thread safety


// MARK: - CONCEPTO 5: Sendable y generics

// Los genéricos pueden requerir Sendable cuando cruzan boundaries:
func processInBackground<T: Sendable>(_ value: T) async -> T {
    await Task.detached {
        // Aquí podemos usar value porque T: Sendable garantiza que es seguro
        value
    }.value
}

// Sin el constraint :Sendable, el compilador no puede garantizar
// que T sea seguro para cruzar a la Task.detached


// MARK: - CONCEPTO 6: Lo que Swift 6 strict concurrency verifica

// Swift 6 con SWIFT_STRICT_CONCURRENCY = complete verifica:
//
// 1. Paso de datos no-Sendable entre actores:
//    let obj = NonSendableClass()
//    await someActor.process(obj)  // ERROR si process recibe NonSendable
//
// 2. Captura de no-Sendable en @Sendable closures:
//    Task { use(nonSendable) }  // ERROR
//
// 3. Acceso a estado @MainActor desde nonisolated context:
//    class VM { @MainActor var title = "" }
//    Task.detached { vm.title = "x" }  // ERROR
//
// 4. Mutación de propiedades de actor sin await:
//    actor A { var x = 0 }
//    let a = A(); a.x = 1  // ERROR — necesita await


// MARK: - CONCEPTO 7: Sendable en la práctica — patrones comunes

// PATRÓN 1: Capturar solo lo necesario, no self completo
@MainActor
class ViewController {
    var items: [String] = []

    func loadItems() {
        let currentItems = items  // copia local Sendable

        Task.detached {
            // ✅ currentItems es [String] — Sendable
            let processed = currentItems.map { $0.uppercased() }
            // ❌ self.items = processed  ← no-Sendable cruzando boundary
        }
    }
}

// PATRÓN 2: Usar struct en lugar de class para datos entre tasks
struct FetchRequest: Sendable {  // ✅ struct es Sendable
    let url: URL
    let timeout: Double
}

// PATRÓN 3: Aislar en actor el estado mutable compartido
actor SharedState {
    var counter = 0

    func increment() { counter += 1 }
    func value() -> Int { counter }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum SendableExercises
// =============================================================================

enum SendableExercises {

    // MARK: EJ 1 — ⭐⭐ ¿Es Sendable?
    // ¿Cuáles de estos tipos son Sendable automáticamente en Swift 6? ¿Por qué?

    struct A {
        let x: Int
        let y: String
    }

    struct B {
        var items: [Int]
        var name: String
    }

    class C {
        let id: Int = 0
    }

    struct D {
        var ref: C
    }

    enum E {
        case one(Int)
        case two(String)
    }


    // MARK: EJ 2 — ⭐⭐⭐ Compila en Swift 6?
    // ¿Cuáles de estas líneas son errores con strict concurrency?

    class Config {
        var timeout: Int = 30
    }

    static func ej2() async {
        let config = Config()

        // Línea A:
        Task { print(config.timeout) }

        // Línea B:
        let timeout = config.timeout
        Task { print(timeout) }

        // Línea C:
        await Task.detached { print(config.timeout) }.value

        // Línea D:
        await Task.detached { [timeout] in print(timeout) }.value
    }


    // MARK: EJ 3 — ⭐⭐⭐ Arregla el código
    // Haz que este código compile en Swift 6 de la forma más idiomática.

    class DataProcessor {
        var results: [String] = []

        func process(_ inputs: [String]) {
            Task {
                for input in inputs {
                    results.append(input.uppercased())  // ❌
                }
            }
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: @unchecked Sendable correcto
    // Implementa ReadWriteLockCache que sea @unchecked Sendable correctamente.
    // Usa un mecanismo de sincronización apropiado para lecturas concurrentes.

    // Tu implementación aquí


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: ¿cuándo elegir actor vs @unchecked Sendable?
    // Tienes una clase legacy ObjectiveCCache (de un SDK de terceros).
    // Su documentación dice que es thread-safe internamente.
    // ¿Cómo la harías usable en Swift 6 sin reescribirla?
    // ¿Por qué NO la convertirías en actor?

    class ObjectiveCCache {
        func get(key: String) -> Any? { nil }
        func set(value: Any, key: String) {}
        // implementación interna thread-safe (usa locks de ObjC)
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   A → ✅ Sendable automático: struct con Int y String (ambos Sendable)
//   B → ✅ Sendable automático: struct con [Int] y String (ambos Sendable)
//   C → ❌ NO Sendable: class sin conformance explícita
//   D → ❌ NO Sendable: struct contiene C que no es Sendable
//   E → ✅ Sendable automático: enum con Int y String (ambos Sendable)
//
// EJ 2:
//   A → ❌ ERROR: Config no es Sendable, se captura en closure @Sendable de Task
//   B → ✅ OK: timeout es Int (Sendable), se captura por valor
//   C → ❌ ERROR: Task.detached también requiere @Sendable, Config no es Sendable
//   D → ✅ OK: capture list [timeout] captura Int por valor
//
// EJ 3: Dos opciones idiomáticas:
//   Opción 1 — actor:
//     actor DataProcessor {
//         var results: [String] = []
//         func process(_ inputs: [String]) async {
//             for input in inputs { results.append(input.uppercased()) }
//         }
//     }
//   Opción 2 — @MainActor si DataProcessor es un ViewModel:
//     @MainActor class DataProcessor {
//         var results: [String] = []
//         func process(_ inputs: [String]) {
//             Task { results = inputs.map { $0.uppercased() } }
//         }
//     }
//
// EJ 4: Usar un concurrent DispatchQueue con barrier para writes:
//   final class ReadWriteLockCache: @unchecked Sendable {
//       private var cache: [String: Data] = [:]
//       private let queue = DispatchQueue(label: "cache", attributes: .concurrent)
//       func get(_ key: String) -> Data? { queue.sync { cache[key] } }
//       func set(_ data: Data, for key: String) {
//           queue.async(flags: .barrier) { self.cache[key] = data }
//       }
//   }
//
// EJ 5: Usar @unchecked Sendable (wrapper):
//   final class CacheWrapper: @unchecked Sendable {
//       private let cache = ObjectiveCCache()
//       func get(key: String) -> Any? { cache.get(key: key) }
//       func set(value: Any, key: String) { cache.set(value: value, key: key) }
//   }
//   NO usar actor porque: actor añade overhead de serialización (await en cada acceso)
//   cuando ObjectiveCCache ya es thread-safe internamente con reads concurrentes.
//   @unchecked Sendable preserva el rendimiento original sin serializar innecesariamente.
