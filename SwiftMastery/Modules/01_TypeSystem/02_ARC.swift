// =============================================================================
// MÓDULO 01 · Swift Type System — ARC (Automatic Reference Counting)
// =============================================================================
// THEORY.md → sección "ARC"
// Prerequisito: 01_StructVsClass.swift
// Nivel: Fundamentos → Trampas de Senior
// =============================================================================

import Foundation


// MARK: - ¿QUÉ ES ARC Y POR QUÉ EXISTE?
//
// Los structs se gestionan solos — cuando salen de scope, desaparecen del stack.
// Las clases viven en el heap. ¿Quién decide cuándo liberar esa memoria?
//
// Opciones históricas:
//   · Manual (C, C++): malloc/free. Rápido pero propenso a use-after-free y leaks.
//   · Garbage Collector (Java, C#): el runtime busca objetos sin referencias
//     periódicamente. Cómodo pero impredecible (pauses de GC en momentos críticos).
//   · ARC (Swift, ObjC): el COMPILADOR inserta retain/release automáticamente.
//     Determinístico (la memoria se libera exactamente cuando ya no hay referencias)
//     y sin pauses de GC.
//
// ARC funciona con un CONTADOR DE REFERENCIAS en cada objeto del heap:
//
//   objeto creado          → count = 1
//   nueva referencia       → count + 1  (retain)
//   referencia desaparece  → count - 1  (release)
//   count llega a 0        → deinit() + memoria liberada


// MARK: - CONCEPTO 1: El ciclo de vida de un objeto

class Dog {
    let name: String

    init(name: String) {
        self.name = name
        print("\(name): init — count = 1")
    }

    deinit {
        // deinit se llama exactamente cuando el retain count llega a 0
        // Momento determinístico — no depende de un GC
        print("\(name): deinit — memoria liberada")
    }
}

func demoLifecycle() {
    // count = 1 al crear
    let dog = Dog(name: "Rex")

    // count = 2 al asignar segunda referencia
    let alias = dog

    print("Usando dog y alias...")

    // Al salir del scope: alias desaparece (count → 1), dog desaparece (count → 0)
    // → deinit se llama aquí automáticamente
}
// Output:
// Rex: init — count = 1
// Usando dog y alias...
// Rex: deinit — memoria liberada


// MARK: - CONCEPTO 2: Retain Cycles — el problema más común con ARC
//
// ARC tiene un punto ciego: los CICLOS DE RETENCIÓN.
// Si A retiene B y B retiene A, ninguno llega a count = 0.
// El resultado es un MEMORY LEAK — objetos que nunca se liberan.
//
//   Owner ──strong──▶ Dog ──strong──▶ Owner
//      ▲                                 │
//      └─────────────────────────────────┘
//              ciclo → count nunca llega a 0

class Owner {
    let name: String
    var dog: Dog?          // strong reference — Owner retiene Dog

    init(name: String) { self.name = name }

    deinit { print("\(name): deinit") }
}

// ❌ RETAIN CYCLE — ninguno se libera nunca:
func demoRetainCycle() {
    // Usamos una clase auxiliar para poder hacer el ciclo
    class Pet {
        var owner: PetOwner?
        deinit { print("Pet: deinit") }
    }
    class PetOwner {
        var pet: Pet?
        deinit { print("PetOwner: deinit") }
    }

    let owner = PetOwner()
    let pet   = Pet()

    owner.pet   = pet    // PetOwner retiene Pet   (count Pet = 2)
    pet.owner   = owner  // Pet retiene PetOwner   (count PetOwner = 2)

    // Al salir del scope:
    // · owner sale → count PetOwner = 1 (Pet aún lo retiene)
    // · pet sale   → count Pet = 1 (PetOwner aún lo retiene)
    // Ninguno llega a 0 → deinit NUNCA se llama → MEMORY LEAK
}
// Output: (silencio — ningún deinit)


// MARK: - CONCEPTO 3: weak — romper ciclos cuando el target puede ser nil
//
// `weak var` NO incrementa el retain count.
// Si el objeto referenciado se libera, weak se convierte automáticamente en nil.
// Por eso `weak` siempre debe ser `var` y Optional.
//
// Regla de uso:
//   weak → cuando el objeto referenciado PUEDE desaparecer antes que el referenciador
//   Caso típico: delegate pattern, callbacks, parent-child donde el hijo referencia al padre

class Tenant {
    let name: String
    weak var apartment: Apartment?   // weak: el apartamento puede desaparecer sin el inquilino
    deinit { print("Tenant \(name): deinit") }
    init(name: String) { self.name = name }
}

class Apartment {
    let number: Int
    var tenant: Tenant?              // strong: el apartamento "posee" al inquilino
    deinit { print("Apartment \(number): deinit") }
    init(number: Int) { self.number = number }
}

// ✅ SIN RETAIN CYCLE — weak rompe el ciclo:
func demoWeak() {
    let apt    = Apartment(number: 42)
    let tenant = Tenant(name: "Ana")

    apt.tenant      = tenant   // Apartment retiene Tenant (count Tenant = 2)
    tenant.apartment = apt     // weak — NO incrementa count de Apartment

    // Al salir del scope:
    // · apt sale    → count Apartment = 0 → deinit Apartment
    // · tenant sale → count Tenant = 0    → deinit Tenant
}
// Output:
// Apartment 42: deinit
// Tenant Ana: deinit


// MARK: - CONCEPTO 4: unowned — cuando garantizas que el target siempre vive más
//
// `unowned` tampoco incrementa el retain count.
// PERO: si accedes a un unowned cuyo objeto ya fue liberado → CRASH.
// No es Optional — asumes que el objeto siempre existe cuando lo usas.
//
// Regla de uso:
//   unowned → cuando el referenciador NO PUEDE vivir sin el objeto referenciado
//   Caso típico: una closure dentro de un objeto que no puede existir sin ese objeto

class CreditCard {
    let number: String
    unowned let owner: Customer   // una tarjeta NO puede existir sin su cliente
                                  // si Customer muere, CreditCard también muere antes
    init(number: String, owner: Customer) {
        self.number = number
        self.owner  = owner
    }
    deinit { print("Card \(number): deinit") }
}

class Customer {
    let name: String
    var card: CreditCard?
    init(name: String) { self.name = name }
    deinit { print("Customer \(name): deinit") }
}

func demoUnowned() {
    let customer = Customer(name: "Luis")
    customer.card = CreditCard(number: "1234", owner: customer)
    // Al salir: customer → count 0 → deinit Customer → libera card → deinit Card
}
// Output:
// Customer Luis: deinit
// Card 1234: deinit


// MARK: - CONCEPTO 5: Retain cycles en closures — el más frecuente en iOS
//
// Las closures capturan referencias STRONG por defecto.
// Si una closure captura self y self retiene la closure → ciclo.
//
// Patrón extremadamente frecuente en iOS:

class NetworkManager {
    var onComplete: (() -> Void)?
    deinit { print("NetworkManager: deinit") }

    // ❌ CICLO: self retiene onComplete, onComplete retiene self
    func setupCycleLeak() {
        onComplete = {
            print(self)   // captura strong de self → ciclo
        }
    }

    // ✅ SIN CICLO: [weak self] en la capture list
    func setupCorrect() {
        onComplete = { [weak self] in
            guard let self else { return }   // self puede ser nil
            print(self)
        }
    }

    // ✅ También correcto si NetworkManager no puede existir sin este contexto:
    func setupUnowned() {
        onComplete = { [unowned self] in
            print(self)   // cuidado: crash si self ya fue liberado
        }
    }
}


// MARK: - CONCEPTO 6: weak vs unowned — cómo elegir

//  ┌─────────────────────────────────────────────────────────────────────┐
//  │                    weak vs unowned                                  │
//  │                                                                     │
//  │  weak                          unowned                              │
//  │  · siempre Optional            · nunca Optional                     │
//  │  · nil si el objeto desaparece · crash si el objeto desaparece      │
//  │  · más seguro                  · más conveniente (no necesitas ?)   │
//  │                                                                     │
//  │  Usa weak cuando:              Usa unowned cuando:                  │
//  │  · el target puede vivir       · el referenciador NO PUEDE          │
//  │    menos que self              · existir sin el target              │
//  │  · delegate pattern            · closures dentro de objetos         │
//  │  · referencias opcionales      · donde el lifetime está ligado      │
//  │                                                                     │
//  │  Regla práctica: ante la duda, usa weak. Es siempre seguro.         │
//  └─────────────────────────────────────────────────────────────────────┘


// MARK: - CONCEPTO 7: ARC y los threads
//
// Las operaciones de retain y release son ATÓMICAS (thread-safe a nivel de contador).
// Pero eso NO significa que el acceso a las propiedades del objeto sea thread-safe.
//
// ARC garantiza: el objeto no se libera mientras alguien lo retenga.
// ARC NO garantiza: que dos threads no modifiquen las propiedades a la vez.
//
// Por eso existen los actores — para sincronizar el acceso al estado,
// no solo para gestionar el ciclo de vida.


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum ARC
// =============================================================================

enum ARCExercises {

    // MARK: EJ 1 — ⭐ Ciclo de vida
    // ¿Cuántas veces se llama deinit y cuándo exactamente?

    class Node {
        let id: Int
        init(_ id: Int) { self.id = id }
        deinit { print("Node \(id): deinit") }
    }

    static func ej1() {
        var a: Node? = Node(1)
        var b = a
        a = nil
        print("--- punto medio ---")
        b = nil
        print("--- fin ---")
    }


    // MARK: EJ 2 — ⭐⭐ ¿Hay retain cycle?
    // Analiza este código. ¿Se llama deinit al salir del scope? ¿Por qué?

    class Engine {
        var car: Car2?
        deinit { print("Engine: deinit") }
    }

    class Car2 {
        var engine: Engine?
        deinit { print("Car2: deinit") }
    }

    static func ej2() {
        let engine = Engine()
        let car    = Car2()
        engine.car    = car
        car.engine    = engine
    }


    // MARK: EJ 3 — ⭐⭐ weak o unowned
    // ¿Qué usarías aquí y por qué? ¿Qué pasa si usas el contrario?

    class VideoPlayer {
        var onBuffering: (() -> Void)?

        func setup() {
            // Esta closure se almacena en onBuffering (propiedad de VideoPlayer)
            // y referencia self (VideoPlayer)
            onBuffering = { /* [???] in */
                // print(self.state
            }
        }
        deinit { print("VideoPlayer: deinit") }
    }


    // MARK: EJ 4 — ⭐⭐⭐ Closure con weak self y guard let
    // ¿Qué imprime este código? ¿Por qué?

    class Loader {
        var name = "Loader"
        deinit { print("Loader: deinit") }

        func load(completion: @escaping () -> Void) {
            completion()
        }
    }

    static func ej4() {
        var loader: Loader? = Loader()

        loader?.load { [weak loader] in
            loader = nil                    // ← ¿qué pasa aquí?
            print(loader?.name ?? "nil")
        }

        print("¿Llegamos aquí?")
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: ¿cuántos retain cycles hay?
    // Identifica todos los ciclos de retención en este código.
    // ¿Cómo los romperías?

    class ProfileViewController {
        var viewModel: ProfileViewModel2?
        var onDismiss: (() -> Void)?

        func setup() {
            viewModel = ProfileViewModel2()

            viewModel?.onUpdate = {
                self.render()          // captura A
            }

            onDismiss = {
                self.viewModel = nil   // captura B
            }
        }

        func render() { print("render") }
        deinit { print("ProfileViewController: deinit") }
    }

    class ProfileViewModel2 {
        var onUpdate: (() -> Void)?
        deinit { print("ProfileViewModel2: deinit") }
    }

}


// =============================================================================
// MARK: - Respuestas (lee solo después de intentarlo)
// =============================================================================
//
// EJ 1: deinit se llama UNA vez, al final ("--- fin ---"):
//        · a = nil → b aún retiene Node(1), count = 1, NO deinit
//        · b = nil → count = 0 → deinit Node 1
//        · "--- punto medio ---" aparece antes del deinit
//
// EJ 2: NO se llama deinit. Retain cycle clásico:
//        engine.car = car     → Car2 count = 2
//        car.engine = engine  → Engine count = 2
//        Al salir del scope locales bajan a 1, nunca llegan a 0 → leak.
//        Fix: uno de los dos debe ser `weak var`.
//
// EJ 3: Usar `weak` (o `unowned` con cuidado).
//        `self` (VideoPlayer) retiene `onBuffering`,
//        `onBuffering` capturaría `self` → ciclo.
//        `weak`: seguro, self puede ser nil al ejecutar la closure.
//        `unowned`: solo si garantizas que VideoPlayer vive siempre que
//        se llame a onBuffering (arriesgado con closures almacenadas).
//
// EJ 4: Imprime "nil" y luego "¿Llegamos aquí?"
//        [weak loader] captura loader débilmente.
//        Dentro de la closure, `loader = nil` libera la referencia LOCAL
//        de la capture list — pero NO el objeto original fuera de la closure.
//        El objeto Loader no se libera aquí (sigue retenido por la variable
//        exterior `loader`). La closure imprime nil porque su weak ref local
//        es nil, pero el objeto aún vive fuera.
//
// EJ 5: DOS retain cycles:
//        Ciclo A: ProfileViewController retiene viewModel (strong var)
//                 viewModel.onUpdate retiene self (ProfileViewController) → ciclo
//        Ciclo B: ProfileViewController retiene onDismiss (strong var)
//                 onDismiss retiene self (ProfileViewController) → ciclo
//
//        Fix: [weak self] en ambas closures:
//        viewModel?.onUpdate = { [weak self] in self?.render() }
//        onDismiss = { [weak self] in self?.viewModel = nil }
