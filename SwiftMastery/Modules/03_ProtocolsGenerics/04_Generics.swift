// =============================================================================
// MÓDULO 03 · Protocolos & Generics — Generics
// =============================================================================
// THEORY.md → sección "Generics"
// Prerequisito: 03_SomeVsAny.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿POR QUÉ EXISTEN LOS GENERICS?
//
// Sin generics, tendrías que escribir una función por cada tipo:
//   func swapInts(_ a: inout Int, _ b: inout Int)
//   func swapStrings(_ a: inout String, _ b: inout String)
//   func swapDoubles(...)
//
// Con generics, escribes UNA función que funciona para TODOS los tipos:
//   func swap<T>(_ a: inout T, _ b: inout T)
//
// El compilador genera versiones especializadas por tipo en compilación
// (monomorphization) — sin overhead de runtime, a diferencia de `any`.


// MARK: - CONCEPTO 1: Funciones genéricas

func swapValues<T>(_ a: inout T, _ b: inout T) {
    let temp = a
    a = b
    b = temp
}

// T es el type parameter — el compilador lo resuelve en cada llamada:
func demoSwap() {
    var x = 1, y = 2
    swapValues(&x, &y)        // T = Int

    var s1 = "hola", s2 = "mundo"
    swapValues(&s1, &s2)      // T = String
}

// Múltiples type parameters:
func zip<A, B>(_ a: A, _ b: B) -> (A, B) { (a, b) }


// MARK: - CONCEPTO 2: Tipos genéricos

struct Pair<First, Second> {
    let first: First
    let second: Second

    func swapped() -> Pair<Second, First> {
        Pair<Second, First>(first: second, second: first)
    }
}

// Result es un tipo genérico de la stdlib:
// enum Result<Success, Failure: Error> {
//     case success(Success)
//     case failure(Failure)
// }

// Optional también es genérico:
// enum Optional<Wrapped> {
//     case none
//     case some(Wrapped)
// }


// MARK: - CONCEPTO 3: Constraints — restringir el tipo genérico

// Sin constraint, T puede ser CUALQUIER tipo — no puedes llamar métodos sobre él.
// Con constraint, el compilador sabe qué puede hacer con T.

// Constraint con protocolo:
func findMax<T: Comparable>(_ array: [T]) -> T? {
    array.max()  // max() requiere Comparable — sin el constraint no compilaría
}

// Constraint con clase:
func clone<T: NSCopying>(_ object: T) -> T {
    object.copy() as! T
}

// Múltiples constraints con &:
func sortAndPrint<T: Comparable & CustomStringConvertible>(_ array: [T]) {
    array.sorted().forEach { print($0.description) }
}


// MARK: - CONCEPTO 4: where clauses — constraints más expresivos

// where permite constraints más complejos que no caben en los angle brackets:

// Constraint en associated type:
func sumCollection<C: Collection>(_ collection: C) -> C.Element
    where C.Element: Numeric
{
    collection.reduce(0, +)
}

// Constraint de igualdad entre associated types:
func areEqual<C1: Collection, C2: Collection>(_ a: C1, _ b: C2) -> Bool
    where C1.Element == C2.Element, C1.Element: Equatable
{
    guard a.count == b.count else { return false }
    return zip(a, b).allSatisfy { $0 == $1 }
}

// where en extensiones — conditional conformance:
extension Array: CustomStringConvertible where Element: CustomStringConvertible {
    public var description: String {
        "[" + map { $0.description }.joined(separator: ", ") + "]"
    }
}
// Array<Int> tiene description. Array<UIView> no (UIView no es CustomStringConvertible).


// MARK: - CONCEPTO 5: Conditional conformance

// Un tipo genérico puede conformar un protocolo solo bajo ciertas condiciones.
// La stdlib usa esto extensamente:

// Array: Equatable solo si Element: Equatable
// Array: Hashable solo si Element: Hashable
// Optional: Codable solo si Wrapped: Codable

struct Box<T> {
    let value: T
}

// Box es Equatable solo si T es Equatable:
extension Box: Equatable where T: Equatable {
    static func == (lhs: Box<T>, rhs: Box<T>) -> Bool {
        lhs.value == rhs.value
    }
}

// Box es Hashable solo si T es Hashable:
extension Box: Hashable where T: Hashable {
    func hash(into hasher: inout Hasher) {
        hasher.combine(value)
    }
}

func demoConditionalConformance() {
    let a = Box(value: 42)
    let b = Box(value: 42)
    print(a == b)  // ✅ — Int es Equatable

    // let c = Box(value: UIView())
    // let d = Box(value: UIView())
    // print(c == d)  // ❌ — UIView no es Equatable → Box<UIView> tampoco
}


// MARK: - CONCEPTO 6: Generics vs any — diferencia de rendimiento

// Generic (monomorphization):
func processGeneric<T: Drawable>(_ shape: T) -> String {
    shape.draw()
    // El compilador genera una versión de esta función POR CADA tipo T.
    // processGeneric(Circle(...)) → función especializada para Circle
    // processGeneric(Square(...)) → función especializada para Square
    // Sin overhead — dispatch estático, inline posible.
}

// any (existential):
func processExistential(_ shape: any Drawable) -> String {
    shape.draw()
    // Una sola función que trabaja con cualquier tipo.
    // Pero necesita witness table lookup en cada llamada.
    // No puede hacer inline.
}

// En la práctica: la diferencia importa en hot paths o con tipos grandes.
// Para código de aplicación normal, la diferencia es negligible.

protocol Drawable {
    func draw() -> String
}

extension Circle: Drawable {
    func draw() -> String { "⬤" }
}

struct Circle {
    let radius: Double
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum Generics
// =============================================================================

enum Generics {

    // MARK: EJ 1 — ⭐⭐ Generic básico
    // Implementa una función genérica `first` que devuelva
    // el primer elemento de cualquier Collection, o nil si está vacía.

    static func first<C: Collection>(_ collection: C) -> C.Element? {
        // Tu implementación aquí
        collection.first
    }


    // MARK: EJ 2 — ⭐⭐⭐ Stack genérico con constraints
    // Implementa Stack<T> donde T debe ser Equatable.
    // Añade un método `contains(_ element: T) -> Bool`.

    struct Stack<T: Equatable> {
        private var storage: [T] = []

        mutating func push(_ item: T) { storage.append(item) }
        mutating func pop() -> T? { storage.popLast() }

        func contains(_ element: T) -> Bool {
            // Tu implementación aquí
            storage.contains(element)
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ where clause
    // ¿Qué hace esta extensión? ¿A qué tipos aplica?

    // extension Collection where Element == String {
    //     func joined(with separator: String) -> String {
    //         self.joined(separator: separator)
    //     }
    // }


    // MARK: EJ 4 — ⭐⭐⭐ Conditional conformance
    // Haz que Pair sea Equatable solo cuando ambos tipos son Equatable.

    struct Pair<A, B> {
        let first: A
        let second: B
    }

    // Tu extensión aquí


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: generic vs any
    // Tienes estas dos implementaciones. ¿Cuál prefieres y cuándo?
    // ¿Hay casos donde DEBES usar una u otra?

    // func logA<T: CustomStringConvertible>(_ value: T) { print(value) }
    // func logB(_ value: any CustomStringConvertible) { print(value) }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: collection.first — Collection ya tiene `first` que devuelve Element?.
//        La versión genérica con constraint Collection es más flexible que [T]:
//        acepta Array, Set, Dictionary.values, Slice, etc.
//
// EJ 2: storage.contains(element) funciona porque T: Equatable.
//        Sin el constraint Equatable, contains no compilaría — el compilador
//        no sabría cómo comparar dos T.
//
// EJ 3: La extensión añade joined(with:) a cualquier Collection cuyo Element
//        sea String exactamente. Aplica a [String], ArraySlice<String>, etc.
//        NO aplica a [Substring] ni a [any StringProtocol].
//        Esto es un "same-type constraint" — más restrictivo que un protocol constraint.
//
// EJ 4:
//   extension Pair: Equatable where A: Equatable, B: Equatable {
//       static func == (lhs: Pair, rhs: Pair) -> Bool {
//           lhs.first == rhs.first && lhs.second == rhs.second
//       }
//   }
//   Pair<Int, String> es Equatable. Pair<UIView, Int> no.
//
// EJ 5:
//   logA (generic) — más eficiente: dispatch estático, posible inline.
//   Pero genera código binario más grande (una versión por tipo — code bloat).
//
//   logB (any) — un solo código, más flexible: acepta tipos distintos en runtime,
//   se puede almacenar en arrays, pasar por variables heterogéneas.
//
//   DEBES usar any cuando:
//   · El tipo varía en runtime (array heterogéneo, inyección de dependencias)
//   · El generic causaría code bloat inaceptable
//
//   DEBES usar generic cuando:
//   · El protocolo tiene associated types (PAT no funciona con any sin primary AT)
//   · Necesitas que dos parámetros sean del mismo tipo: func f<T>(_ a: T, _ b: T)
//   · El rendimiento es crítico (hot path)
