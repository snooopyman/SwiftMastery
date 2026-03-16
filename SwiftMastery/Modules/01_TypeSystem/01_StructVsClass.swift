// =============================================================================
// MÓDULO 01 · Swift Type System — struct vs class
// =============================================================================
// THEORY.md → sección "Value types vs Reference types"
// Nivel: Fundamentos → Trampas de Senior
// =============================================================================

import Foundation

// MARK: - ¿POR QUÉ importa esta distinción?
//
// Es la pregunta más frecuente en entrevistas iOS senior.
// Pero no se trata de memorizar la respuesta — se trata de razonar sobre:
//   · dónde vive el dato en memoria (stack vs heap)
//   · qué pasa cuando lo copias o compartes
//   · qué errores puedes cometer con cada uno
//   · por qué Swift prefiere structs (y cuándo no)


// MARK: - CONCEPTO 1: Value Semantics — struct
//
// Un struct se COPIA en cada asignación o paso a función.
// Cada variable tiene su PROPIA copia independiente del dato.
//
//   ┌──────────┐        ┌──────────┐
//   │ pointA   │  ≠≠≠   │ pointB   │   ← copias independientes
//   │ x=1, y=2 │        │ x=99,y=2 │
//   └──────────┘        └──────────┘
//
// "Value semantics" significa que el VALOR define la identidad,
// no la dirección de memoria.

struct Point {
    var x: Double
    var y: Double
}

func demoValueSemantics() {
    var pointA = Point(x: 1, y: 2)
    var pointB = pointA          // ← copia completa en este momento

    pointB.x = 99                // solo afecta a pointB

    print(pointA.x)  // → 1  (pointA no se ve afectado)
    print(pointB.x)  // → 99
}

// ¿DÓNDE VIVE en memoria?
// Los structs "simples" (sin referencias internas) viven en el STACK.
//
// Stack: región de memoria LIFO, ultrarrápida, gestionada automáticamente.
//        Se libera cuando la función retorna. Tamaño limitado (~8MB en iOS).
//
// ⚠️ MATIZ IMPORTANTE (pregunta de entrevista trampa):
// Un struct NO SIEMPRE está en el stack. Ejemplos en que va al HEAP:
//   · Cuando es propiedad de una clase (la clase vive en el heap)
//   · Cuando es capturado por una closure que escapa (@escaping)
//   · Cuando es muy grande (el compilador puede moverlo al heap)
//   · Cuando contiene referencias (entonces parte está en el heap)


// MARK: - CONCEPTO 2: Reference Semantics — class
//
// Una clase vive en el HEAP. Las variables guardan una REFERENCIA (puntero).
// Copiar una variable de clase NO copia el objeto — copia el puntero.
//
//   pointRefA ──┐
//               ▼
//   pointRefB ──▶  [Objeto en heap: x=99, y=2]
//
// Ambas variables apuntan AL MISMO OBJETO.
// Cambiar uno cambia el otro — tienen la misma "identidad".

class PointRef {
    var x: Double
    var y: Double

    init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

func demoReferenceSemantics() {
    let pointRefA = PointRef(x: 1, y: 2)
    let pointRefB = pointRefA    // ← NO es una copia, es otro puntero al mismo objeto

    pointRefB.x = 99             // modifica el objeto compartido

    print(pointRefA.x)  // → 99  ← ¡sorpresa! pointRefA también cambió
    print(pointRefB.x)  // → 99
}

// HEAP: región de memoria dinámica. Más lenta que el stack.
//       Requiere ARC (Automatic Reference Counting) para gestionar su ciclo de vida.
//       No tiene límite práctico de tamaño (hasta la RAM disponible).


// MARK: - CONCEPTO 3: Identidad vs Igualdad
//
// Para structs: comparas VALORES (Equatable)
// Para clases:  puedes comparar IDENTIDAD (===) — "¿son el mismo objeto?"

struct PointEquatable: Equatable {
    var x: Double
    var y: Double
}

func demoIdentity() {
    // Structs — igualdad de valor:
    let s1 = PointEquatable(x: 1, y: 2)
    let s2 = PointEquatable(x: 1, y: 2)
    print(s1 == s2)   // → true  (mismo valor)

    // Clases — identidad de objeto:
    let r1 = PointRef(x: 1, y: 2)
    let r2 = PointRef(x: 1, y: 2)
    let r3 = r1

    print(r1 === r2)  // → false (objetos distintos, mismo contenido)
    print(r1 === r3)  // → true  (mismo objeto en memoria)
}


// MARK: - CONCEPTO 4: Mutabilidad — let vs var con structs y clases
//
// Aquí hay una diferencia importante que confunde a mucha gente.

func demoMutability() {
    // STRUCT con let → inmutable completamente
    let immutablePoint = Point(x: 1, y: 2)
    // immutablePoint.x = 99  ← ERROR de compilación: no puedes mutar una constante struct

    // STRUCT con var → mutable
    var mutablePoint = Point(x: 1, y: 2)
    mutablePoint.x = 99  // ✅ OK

    // CLASS con let → la REFERENCIA es constante, pero el OBJETO es mutable
    let immutableRef = PointRef(x: 1, y: 2)
    immutableRef.x = 99  // ✅ OK — estás mutando el objeto, no la referencia
    // immutableRef = PointRef(x: 3, y: 4)  ← ERROR: no puedes reasignar la referencia
}

// ¿POR QUÉ este comportamiento?
// `let` para structs: el VALOR no puede cambiar (la copia en stack está "congelada")
// `let` para clases: la DIRECCIÓN de memoria no puede cambiar, pero el objeto en esa dirección sí puede mutar.
// Esta asimetría es una fuente frecuente de bugs en código heredado.


// MARK: - CONCEPTO 5: Cuándo usar struct vs class
//
// REGLA GENERAL: empieza con struct. Cambia a class solo cuando necesites:
//
// USA struct cuando:
//   ✓ Modelas datos (coordenadas, configuración, respuesta de API)
//   ✓ Quieres value semantics (copias independientes)
//   ✓ No necesitas herencia
//   ✓ El tipo es Sendable por naturaleza (seguro para concurrencia)
//
// USA class cuando:
//   ✓ Necesitas IDENTIDAD (el mismo objeto en varios lugares)
//   ✓ Necesitas herencia
//   ✓ Interop con Objective-C (UIKit, CoreData)
//   ✓ El ciclo de vida del objeto importa (necesitas deinit para liberar recursos)
//   ✓ Quieres compartir y mutar estado (con cuidado — ver Módulo 02 Concurrencia)

// Ejemplo real: ViewModel como clase (necesitas identidad — la vista y el modelo
// comparten el mismo ViewModel):
class WeatherViewModel {
    var temperature: Double = 0
    var isLoading: Bool = false
    // La vista y el presenter apuntan al MISMO ViewModel — referencia compartida necesaria
}

// Ejemplo real: Modelo de datos como struct (no necesitas compartirlo):
struct WeatherSnapshot {
    let temperature: Double
    let humidity: Double
    let timestamp: Date
}


// MARK: - CONCEPTO 6: Structs con métodos mutating
//
// Cuando un método de un struct modifica sus propiedades,
// debes marcarlo como `mutating`.
// ¿Por qué? Porque mutar un struct es en realidad REEMPLAZAR la copia.

struct Counter {
    var count: Int = 0

    // Sin `mutating` → error de compilación si intentas modificar self
    mutating func increment() {
        count += 1
        // Lo que ocurre realmente:
        // self = Counter(count: self.count + 1)
        // Se reemplaza la copia en el stack — por eso necesita `mutating`
    }

    // Los métodos sin `mutating` solo pueden leer, no escribir
    func description() -> String {
        "Contador: \(count)"
    }
}

func demoMutating() {
    var counter = Counter()
    counter.increment()   // ✅

    let fixedCounter = Counter()
    // fixedCounter.increment()  ← ERROR: no puedes llamar mutating en let
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum StructClass — evita conflictos de nombre entre módulos
// Uso: StructClass.ej1(), StructClass.ej2(), etc.
// =============================================================================

enum StructClass {

    // MARK: EJ 1 — ⭐ Predice el output
    // ¿Qué imprime? ¿Por qué?

    struct Config { var timeout: Int = 30 }

    static func ej1() {
        var config = Config()
        var copy = config
        copy.timeout = 60

        print("original:", config.timeout)
        print("copia:   ", copy.timeout)
    }


    // MARK: EJ 2 — ⭐⭐ Mutabilidad de clase
    // ¿Qué imprime? ¿Por qué es diferente al ejercicio anterior?
    // Pista: session es `let` — ¿da error de compilación al mutar alias?

    class Session { var timeout: Int = 30 }

    static func ej2() {
        let session = Session()
        let alias = session
        alias.timeout = 60

        print("session:", session.timeout)
        print("alias:  ", alias.timeout)
    }


    // MARK: EJ 3 — ⭐⭐ let vs var con struct y class
    // ¿Cuáles de estas líneas compilan y cuáles no? Explica por qué en cada caso.

    static func ej3() {
        let s1 = Point(x: 1, y: 2)
        var s2 = Point(x: 1, y: 2)
        let r1 = PointRef(x: 1, y: 2)

        // Línea A: s1.x = 10
        // Línea B: s2.x = 10
        // Línea C: r1.x = 10
        // Línea D: r1 = PointRef(x: 5, y: 5)

        _ = s1; s2.x = 10; r1.x = 10
        print(s2.x, r1.x)
    }


    // MARK: EJ 4 — ⭐⭐⭐ La trampa del struct dentro de una clase
    // ¿Qué imprimen user1 y user2? ¿Son realmente independientes?
    // Pista: piensa dónde vive Address cuando es propiedad de User.

    struct Address { var street: String }

    class User {
        var address: Address
        init(street: String) { self.address = Address(street: street) }
    }

    static func ej4() {
        let user1 = User(street: "Calle Mayor")
        let user2 = user1                    // ← ¿qué se copia aquí?

        user2.address.street = "Gran Vía"

        print("user1:", user1.address.street)
        print("user2:", user2.address.street)
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: ¿dónde vive este struct?
    // `point` es un struct — ¿está en el stack o en el heap? ¿Por qué?

    static func ej5() {
        let counter = makeCounter()
        print(counter())  // ?
        print(counter())  // ?
        print(counter())  // ?
    }

    private static func makeCounter() -> () -> Int {
        var point = Point(x: 0, y: 0)   // ← struct
        return {
            point.x += 1
            return Int(point.x)
        }
    }

}


// =============================================================================
// MARK: - Respuestas (lee solo después de intentarlo)
// =============================================================================
//
// EJ 1: original: 30 / copia: 60
//        `copy = config` hace una copia completa. Son independientes.
//        Cambiar copy.timeout no afecta a config.
//
// EJ 2: session: 60 / alias: 60
//        `alias = session` copia el PUNTERO, no el objeto.
//        Ambas variables apuntan al mismo Session en el heap.
//        Mutar uno muta el otro — son el mismo objeto.
//
// EJ 3:
//        A → NO compila: s1 es `let` struct, inmutable completamente.
//        B → Compila: s2 es `var` struct, mutable.
//        C → Compila: r1 es `let` CLASS. La referencia es constante
//            pero el OBJETO al que apunta es mutable. Esto sorprende mucho.
//        D → NO compila: no puedes reasignar la referencia constante.
//
// EJ 4: user1: "Gran Vía" / user2: "Gran Vía"
//        `user2 = user1` copia el PUNTERO de la clase User.
//        Ambos apuntan al mismo objeto User en el heap.
//        El struct Address es una PROPIEDAD del objeto User, no una variable independiente.
//        Cuando cambias user2.address, estás mutando el objeto compartido.
//        → La lección: meter un struct en una clase no te da value semantics.
//
// EJ 5: `point` vive en el HEAP.
//        Aunque Point es un struct (normalmente en stack), la closure lo CAPTURA.
//        Una @escaping closure (aquí retornada) tiene que guardar sus capturas
//        en el heap para que sobrevivan más allá del scope de makeCounter().
//        El compilador mueve automáticamente `point` al heap (heap allocation).
//        → Los structs NO siempre están en el stack. Esta es la trampa senior.
