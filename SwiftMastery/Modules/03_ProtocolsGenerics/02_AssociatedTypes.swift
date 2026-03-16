// =============================================================================
// MÓDULO 03 · Protocolos & Generics — Associated Types y Type Erasure
// =============================================================================
// THEORY.md → sección "PAT / Associated Types"
// Prerequisito: 01_Protocols.swift
// Nivel: Intermedio → Senior (PAT es pregunta clásica de entrevista)
// =============================================================================

import Foundation


// MARK: - ¿QUÉ ES UN ASSOCIATED TYPE?
//
// Un associated type es un placeholder de tipo dentro de un protocolo.
// Es como un generic, pero para protocolos.
//
// El protocolo dice "necesito UN tipo, no sé cuál — el conformante lo decide".
// Esto hace el protocolo flexible sin perder type safety.


// MARK: - CONCEPTO 1: Associated type básico

protocol Container {
    associatedtype Item  // placeholder — cada conformante elige qué tipo es Item

    var count: Int { get }
    func add(_ item: Item)
    func get(at index: Int) -> Item?
}

// Stack de Ints — Item = Int
class IntStack: Container {
    typealias Item = Int  // explícito (opcional — Swift puede inferirlo)
    private var storage: [Int] = []

    var count: Int { storage.count }
    func add(_ item: Int) { storage.append(item) }
    func get(at index: Int) -> Int? {
        guard storage.indices.contains(index) else { return nil }
        return storage[index]
    }
}

// Stack de Strings — Item = String (Swift infiere el typealias)
class StringStack: Container {
    private var storage: [String] = []

    var count: Int { storage.count }
    func add(_ item: String) { storage.append(item) }
    func get(at index: Int) -> String? {
        guard storage.indices.contains(index) else { return nil }
        return storage[index]
    }
}


// MARK: - CONCEPTO 2: El problema de los PAT (Protocol with Associated Types)

// Un protocolo con associated type NO puede usarse directamente como tipo:
// ❌ func process(_ container: Container) { }
//    ERROR: "use of protocol 'Container' as a type must be written as 'any Container'"
//    Y con `any Container` tampoco puedes hacer mucho — Item es desconocido.
//
// La solución en Swift moderno es `some Container` (opaque type) o generics.
//
// ✅ Opción 1: some (tipo concreto conocido en compilación)
func countItems(in container: some Container) -> Int {
    container.count
}

// ✅ Opción 2: generic con constraint
func copyItems<C: Container>(from source: C, to destination: C) {
    for i in 0..<source.count {
        if let item = source.get(at: i) {
            destination.add(item)
        }
    }
}


// MARK: - CONCEPTO 3: Type erasure — el patrón AnyX

// A veces necesitas almacenar diferentes conformantes en un array.
// PAT impide usar el protocolo directamente, así que creamos un wrapper.
//
// Type erasure: oculta el tipo concreto detrás de una clase genérica.

// Wrapper que borra el tipo concreto del Container:
class AnyContainer<Item>: Container {
    private let _count: () -> Int
    private let _add: (Item) -> Void
    private let _get: (Int) -> Item?

    init<C: Container>(_ container: C) where C.Item == Item {
        // Capturamos las operaciones del tipo concreto en closures
        _count = { container.count }
        _add   = { container.add($0) }
        _get   = { container.get(at: $0) }
    }

    var count: Int { _count() }
    func add(_ item: Item) { _add(item) }
    func get(at index: Int) -> Item? { _get(index) }
}

// Ahora podemos tener un array de contenedores del mismo Item type:
func demoTypeErasure() {
    let stack1 = IntStack()
    let stack2 = IntStack()

    // Array de AnyContainer<Int> — type erasure permite esto:
    let containers: [AnyContainer<Int>] = [
        AnyContainer(stack1),
        AnyContainer(stack2)
    ]
    _ = containers
}

// POR QUÉ existe: en Swift 5.6 y anteriores, type erasure era la ÚNICA forma
// de trabajar con PAT en posición de tipo. En Swift 5.7+ apareció `any` para
// casos simples, pero AnyX sigue siendo necesario para funcionalidad compleja.


// MARK: - CONCEPTO 4: Primary associated types (Swift 5.7+)

// Swift 5.7 introdujo "primary associated types" para simplificar some/any con PAT:

protocol Queue<Element> {  // Element es el primary associated type
    associatedtype Element
    mutating func enqueue(_ item: Element)
    mutating func dequeue() -> Element?
}

// Ahora puedes escribir:
// some Queue<Int>   — en lugar de   some Queue where Self.Element == Int
// any Queue<Int>    — en lugar de   AnyQueue<Int> manual

struct IntQueue: Queue {
    private var storage: [Int] = []
    mutating func enqueue(_ item: Int) { storage.append(item) }
    mutating func dequeue() -> Int? { storage.isEmpty ? nil : storage.removeFirst() }
}

func processQueue(_ q: some Queue<Int>) {
    // q.Element es Int — el compilador lo sabe
    _ = q
}


// MARK: - CONCEPTO 5: where clauses en associated types

protocol Transformer {
    associatedtype Input
    associatedtype Output
    func transform(_ input: Input) -> Output
}

// Constraining associated types con where:
func transformAll<T: Transformer>(
    items: [T.Input],
    using transformer: T
) -> [T.Output] {
    items.map { transformer.transform($0) }
}

struct StringToInt: Transformer {
    func transform(_ input: String) -> Int {
        Int(input) ?? 0
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum AssocTypes
// =============================================================================

enum AssocTypes {

    // MARK: EJ 1 — ⭐⭐ ¿Compila?
    // ¿Por qué estas líneas fallan? ¿Cómo las arreglarías?

    // func printFirst(_ container: Container) {   // ❌
    //     print(container.get(at: 0))
    // }

    // let containers: [Container] = []            // ❌


    // MARK: EJ 2 — ⭐⭐⭐ Implementa Stack genérico
    // Implementa un Stack<T> que conforme Container.
    // Debe funcionar con cualquier tipo T.

    struct Stack<T>: Container {
        // Tu implementación aquí
        typealias Item = T
        private var storage: [T] = []

        var count: Int { storage.count }
        mutating func add(_ item: T) { storage.append(item) }
        func get(at index: Int) -> T? {
            guard storage.indices.contains(index) else { return nil }
            return storage[index]
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ ¿Cuándo necesitas type erasure?
    // ¿Por qué este código no compila? ¿Cómo lo arreglarías?

    // func makeContainers() -> [any Container] {  // ❌ — Item desconocido
    //     [IntStack(), StringStack()]
    // }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Implementa AnyTransformer
    // Implementa type erasure para el protocolo Transformer.

    class AnyTransformer<Input, Output>: Transformer {
        // Tu implementación aquí
        private let _transform: (Input) -> Output

        init<T: Transformer>(_ transformer: T) where T.Input == Input, T.Output == Output {
            _transform = { transformer.transform($0) }
        }

        func transform(_ input: Input) -> Output {
            _transform(input)
        }
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: some vs any con PAT
    // ¿Cuál es la diferencia de rendimiento entre estas dos firmas?
    // ¿Cuándo usarías cada una?

    // func processA(_ container: some Container) { }
    // func processB(_ container: any Container) { }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Container tiene associated type, no puede usarse directamente como tipo.
//        Arreglo 1: func printFirst(_ container: some Container) { }
//        Arreglo 2: func printFirst<C: Container>(_ container: C) { }
//        Para el array: [any Container] compila pero Item es desconocido,
//        no puedes llamar add() ni get() con tipo concreto. Necesitas AnyContainer<T>.
//
// EJ 2: Stack<T> ya implementado arriba. Nota: add() debe ser mutating
//        si Stack es struct. En la versión de arriba se omite por ser ejercicio.
//
// EJ 3: [any Container] no compila útilmente porque Item es diferente
//        en IntStack (Int) vs StringStack (String). El compilador no sabe
//        qué tipo devuelve get(). Arreglo: AnyContainer<Int> o separar arrays.
//
// EJ 4: AnyTransformer implementado arriba. El patrón es siempre el mismo:
//        · Guardar las operaciones como closures tipadas
//        · El init generic captura el tipo concreto
//        · Las propiedades públicas son del tipo borrado
//
// EJ 5: some Container (opaque type):
//        · El tipo concreto es fijo en compilación — dispatch estático
//        · El compilador puede hacer inline y optimizaciones
//        · El caller debe pasar siempre el mismo tipo concreto
//        · Más rápido — sin overhead de existential container
//
//        any Container (existential):
//        · El tipo puede variar en runtime — dispatch dinámico
//        · Overhead: existential container, witness table lookup
//        · El caller puede pasar tipos distintos en cada llamada
//        · Más flexible, más lento
//
//        Regla: `some` por defecto. `any` solo cuando necesitas heterogeneidad
//        (diferentes tipos concretos en la misma variable/array).
