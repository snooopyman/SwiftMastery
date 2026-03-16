// =============================================================================
// MÓDULO 01 · Swift Type System — Copy-on-Write (COW)
// =============================================================================
// THEORY.md → sección "Copy-on-Write"
// Prerequisito: 01_StructVsClass.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿QUÉ ES COPY-ON-WRITE Y POR QUÉ EXISTE?
//
// Dijimos que los structs se COPIAN al asignarse. Pero hay un problema:
//
//   var a = [1, 2, 3, 4, 5, ... 1_000_000]  // array con 1M de elementos
//   var b = a                                // ¿copiar 1M de elementos? 😱
//
// Copiar cada vez sería brutalmente ineficiente.
// Copy-on-Write (COW) es la solución: los tipos de la stdlib (Array, Dictionary,
// String, Set) parecen value types pero comparten el buffer interno
// hasta que REALMENTE es necesario copiar — justo antes de una mutación.
//
// RESULTADO: tienes semántica de valor (copias independientes) sin el
// coste de copiar hasta que es estrictamente necesario.


// MARK: - CONCEPTO 1: Cómo funciona COW internamente
//
// Array, Dictionary, String son structs que contienen una REFERENCIA
// a un buffer en el heap. Cuando asignas, copias el struct (barato —
// solo el puntero), pero el buffer se comparte.
//
//   var a = [1, 2, 3]
//   var b = a
//
//   struct Array {          struct Array {
//     ref ──────────────────────▶ [ buffer: 1, 2, 3 ]
//   } (a)   ▲             ▲
//            └─────────────┘
//   struct Array {
//     ref ──┘
//   } (b)
//
// Cuando mutes `b`:
//   b.append(4)
//   → el runtime comprueba: ¿es este buffer compartido?
//   → SÍ → hace una copia del buffer
//   → muta la copia
//
//   struct Array {          struct Array {
//     ref ──────────────────────▶ [ buffer: 1, 2, 3 ]
//   } (a)
//   struct Array {
//     ref ──────────────────────▶ [ buffer: 1, 2, 3, 4 ]  (copia nueva)
//   } (b)
//
// La clave es isKnownUniquelyReferenced() — función del runtime que
// comprueba si el buffer tiene exactamente 1 owner (count == 1).


// MARK: - CONCEPTO 2: Demostración con Array

func demoCOW() {
    var a = [1, 2, 3]
    var b = a           // b apunta al mismo buffer — sin copia todavía

    // En este punto, a y b comparten buffer (COW pendiente)

    b.append(4)         // aquí sí se copia el buffer de b
                        // porque tiene 2 owners (a y b lo referenciaban)

    print(a)  // [1, 2, 3]   — no se vio afectado
    print(b)  // [1, 2, 3, 4]
}

// ¿Cuándo NO se copia?
// Si b es el ÚNICO owner del buffer cuando lo mutas:
func demoNoCopy() {
    var a = [1, 2, 3]
    a.append(4)  // a es el único owner → NO hay copia, mutación in-place
                 // isKnownUniquelyReferenced → true → mutación directa
}


// MARK: - CONCEPTO 3: Implementar COW desde cero
//
// Puedes aplicar el patrón COW a tus propios tipos.
// Necesitas:
//   1. Una clase que contenga los datos (para poder compartir la referencia)
//   2. Un struct que la envuelva (para dar semántica de valor)
//   3. isKnownUniquelyReferenced() antes de mutar

// Paso 1: clase interna que almacena los datos
private final class StorageBox<T> {
    var value: T
    init(_ value: T) { self.value = value }
}

// Paso 2: struct público con COW
struct COWArray<T> {
    private var storage: StorageBox<[T]>

    init(_ elements: [T] = []) {
        self.storage = StorageBox(elements)
    }

    // Paso 3: copiar solo cuando hay más de un owner
    private mutating func ensureUnique() {
        if !isKnownUniquelyReferenced(&storage) {
            // Hay más de un struct apuntando a este storage → copiar
            storage = StorageBox(storage.value)
        }
    }

    var count: Int { storage.value.count }

    subscript(index: Int) -> T { storage.value[index] }

    mutating func append(_ element: T) {
        ensureUnique()          // ← COW: copia solo si es necesario
        storage.value.append(element)
    }
}

func demoCOWCustom() {
    var a = COWArray([1, 2, 3])
    var b = a           // comparten storage, sin copia

    b.append(4)         // ensureUnique detecta 2 owners → copia storage de b

    print(a.count)  // 3
    print(b.count)  // 4
}


// MARK: - CONCEPTO 4: String también es COW

func demoStringCOW() {
    var s1 = "Hello, World!"
    var s2 = s1       // comparten buffer

    s2 += " Swift"    // copia al mutar

    print(s1)  // "Hello, World!"
    print(s2)  // "Hello, World! Swift"
}


// MARK: - CONCEPTO 5: La trampa — COW y las clases
//
// COW solo funciona con value types (structs).
// Si metes un Array dentro de una clase, PIERDES COW y value semantics.

class DataContainer {
    var items: [Int] = []  // el array tiene COW...
}

func demoCOWLost() {
    let c1 = DataContainer()
    c1.items = [1, 2, 3]

    let c2 = c1          // copia el puntero a DataContainer (clase)
    c2.items.append(4)   // muta items a través del MISMO objeto

    print(c1.items)  // [1, 2, 3, 4] — c1 también cambió
    print(c2.items)  // [1, 2, 3, 4]
    // COW no ayuda aquí porque c1 y c2 son el mismo objeto — no hay
    // dos structs independientes, hay una sola clase compartida.
}


// MARK: - CONCEPTO 6: Rendimiento — cuándo importa COW

// COW hace que estas operaciones sean O(1) en lugar de O(n):
//   · Asignación de arrays grandes
//   · Paso de arrays a funciones
//   · Retorno de arrays desde funciones (cuando el caller no muta)
//
// La copia real solo ocurre si:
//   1. El buffer tiene más de un owner (isKnownUniquelyReferenced = false)
//   2. Se intenta mutar
//
// Implicación para entrevistas:
//   "¿Cuánto cuesta pasar un Array de 1M elementos a una función?"
//   → O(1) si la función no lo muta (COW — solo se copia el struct, no el buffer)
//   → O(n) si la función lo muta (COW obliga a copiar el buffer completo)

func processReadOnly(_ arr: [Int]) -> Int {
    arr.reduce(0, +)   // no muta → O(1) al pasar el array
}

func processWithMutation(_ arr: inout [Int]) {
    arr.append(0)      // muta → O(n) si arr tenía otros owners
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum COW
// =============================================================================

enum COWExercises {

    // MARK: EJ 1 — ⭐⭐ ¿Cuándo se copia?
    // ¿En cuál de estos casos se realiza una copia real del buffer?
    // Explica por qué en cada caso.

    static func ej1() {
        var original = [1, 2, 3, 4, 5]

        // Caso A:
        let caseA = original

        // Caso B:
        var caseB = original
        caseB.append(6)

        // Caso C:
        var caseC = original
        caseC[0] = 99

        // Caso D:
        original.append(6)

        print(caseA, caseB, caseC, original)
    }


    // MARK: EJ 2 — ⭐⭐ COW y funciones
    // ¿Cuánto "cuesta" cada llamada en términos de copia de buffer?

    static func ej2() {
        let bigArray = Array(1...1_000_000)

        // Llamada A — ¿se copia el buffer?
        let sum = bigArray.reduce(0, +)

        // Llamada B — ¿se copia el buffer?
        var copy = bigArray
        copy.append(1_000_001)

        print(sum, copy.count)
    }


    // MARK: EJ 3 — ⭐⭐⭐ Detectar si entiendes isKnownUniquelyReferenced
    // ¿Por qué isKnownUniquelyReferenced necesita `inout`?
    // ¿Qué devuelve en cada punto?

    final class Box { var value: Int; init(_ v: Int) { value = v } }

    static func ej3() {
        var box = Box(42)

        // Punto A: ¿qué devuelve?
        let resultA = isKnownUniquelyReferenced(&box)

        let alias = box

        // Punto B: ¿qué devuelve?
        let resultB = isKnownUniquelyReferenced(&box)

        print(resultA, resultB)
        _ = alias
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: ¿este tipo tiene COW real?
    // Analiza la implementación. ¿Hay algún bug en el patrón COW?

    final class Storage {
        var data: [Int]
        init(_ data: [Int]) { self.data = data }
    }

    struct BuggyVector {
        private var storage: Storage

        init(_ data: [Int]) { storage = Storage(data) }

        // ¿Está bien implementado el COW aquí?
        var first: Int? {
            storage.data.first
        }

        mutating func append(_ value: Int) {
            // Falta algo aquí — ¿qué es?
            storage.data.append(value)
        }
    }

    static func ej4() {
        var v1 = BuggyVector([1, 2, 3])
        var v2 = v1         // comparten storage

        v2.append(4)        // ¿muta v1 también?

        print(v1.first!)    // ¿1 o qué?
        print(v2.first!)
    }

}


// =============================================================================
// MARK: - Respuestas (lee solo después de intentarlo)
// =============================================================================
//
// EJ 1:
//   A → NO copia: `let caseA = original` solo copia el struct (puntero).
//       caseA nunca se muta → buffer compartido para siempre.
//   B → SÍ copia: `caseB.append(6)` detecta 2 owners → copia el buffer de caseB.
//   C → SÍ copia: `caseC[0] = 99` es una mutación → copia el buffer de caseC.
//   D → DEPENDE: si en este punto `original` es el único owner de su buffer
//       (caseA, caseB, caseC ya tienen sus propias copias) → NO copia (mutación in-place).
//       Si aún hay owners → SÍ copia.
//
// EJ 2:
//   A → NO copia el buffer: reduce no muta, bigArray sigue siendo el único/compartido.
//       Coste de pasar el array: O(1) — solo se copia el struct (puntero + metadatos).
//   B → SÍ copia el buffer: `copy = bigArray` comparte el buffer,
//       luego `copy.append(...)` detecta 2 owners → copia O(n) el buffer completo.
//
// EJ 3:
//   Punto A → true: box es el único owner de la instancia Box.
//   Punto B → false: alias también retiene la misma instancia (2 owners).
//   `inout` es necesario porque isKnownUniquelyReferenced necesita acceso
//   directo a la variable (no una copia del puntero) para contar owners correctamente.
//
// EJ 4: BuggyVector NO tiene COW real.
//   En `append`, falta `ensureUnique()` antes de mutar.
//   `storage.data.append(value)` accede directamente al storage compartido.
//   v2.append(4) muta el mismo storage que v1 usa → v1.first también cambia.
//   Fix: añadir `if !isKnownUniquelyReferenced(&storage) { storage = Storage(storage.data) }`
//   antes de cualquier mutación.
