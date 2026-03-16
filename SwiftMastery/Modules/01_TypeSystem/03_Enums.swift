// =============================================================================
// MÓDULO 01 · Swift Type System — Enums
// =============================================================================
// THEORY.md → sección "Enums" (pendiente de añadir)
// Prerequisito: 01_StructVsClass.swift
// Nivel: Fundamentos → Avanzado
// =============================================================================

import Foundation


// MARK: - ¿POR QUÉ los enums de Swift son diferentes?
//
// En C o Java, un enum es básicamente un entero con nombre. Eso es todo.
// En Swift, un enum es un tipo de PRIMERA CLASE:
//   · Puede tener métodos y propiedades computadas
//   · Puede conformar protocolos
//   · Puede tener valores asociados de cualquier tipo (associated values)
//   · Puede ser genérico
//   · Es un VALUE TYPE (vive en el stack, se copia)
//
// Los enums de Swift son la base de Result<T,E>, Optional<T>, y muchos
// patrones de arquitectura que veremos en módulos posteriores.


// MARK: - CONCEPTO 1: Enum básico y raw values
//
// Raw value: un valor primitivo fijo asociado a cada caso.
// Todos los casos del mismo enum tienen el mismo tipo de raw value.
// El raw value NO cambia — es una constante de compilación.

enum Direction: String {
    case north = "N"
    case south = "S"
    case east  = "E"
    case west  = "W"
}

// Si el raw value es Int, Swift asigna automáticamente 0, 1, 2...
enum Planet: Int {
    case mercury = 1   // empieza en 1
    case venus         // 2 automático
    case earth         // 3 automático
}

func demoRawValues() {
    let dir = Direction.north
    print(dir.rawValue)                      // "N"

    // Inicialización desde raw value — es failable (puede ser nil)
    let planet = Planet(rawValue: 3)         // Optional<Planet>
    print(planet == .earth)                  // true

    let invalid = Planet(rawValue: 99)       // nil — no existe ese caso
    print(invalid as Any)                    // nil
}


// MARK: - CONCEPTO 2: Associated Values — la característica más poderosa
//
// A diferencia de raw values, associated values son datos que van
// DENTRO de cada instancia del caso. Cada instancia puede tener
// valores diferentes. El tipo puede ser cualquier tipo Swift.
//
// Esto convierte el enum en algo similar a una "union tipada" en C,
// pero completamente type-safe.

enum NetworkResult {
    case success(data: Data, statusCode: Int)  // lleva datos + código
    case failure(error: Error)                 // lleva el error
    case loading(progress: Double)             // lleva el progreso 0.0-1.0
}

// ⚠️ Raw values y associated values son MUTUAMENTE EXCLUYENTES.
// No puedes tener ambos en el mismo enum.

func handle(result: NetworkResult) {
    // Pattern matching con switch para extraer associated values:
    switch result {
    case .success(let data, let statusCode):
        print("OK \(statusCode): \(data.count) bytes")

    case .failure(let error):
        print("Error: \(error.localizedDescription)")

    case .loading(let progress):
        print("Cargando: \(Int(progress * 100))%")
    }
}


// MARK: - CONCEPTO 3: Pattern matching avanzado
//
// El switch de Swift con enums es mucho más que un if/else con nombres.
// Puedes filtrar por valores, combinar casos, usar where clauses.

enum HTTPStatus {
    case ok
    case redirect(to: String)
    case clientError(code: Int)
    case serverError(code: Int)
}

func describeStatus(_ status: HTTPStatus) -> String {
    switch status {
    case .ok:
        return "Todo bien"

    case .redirect(let url):
        return "Redirigido a \(url)"

    // Agrupar casos con where:
    case .clientError(let code) where code == 404:
        return "No encontrado"

    case .clientError(let code) where code == 401:
        return "No autorizado"

    case .clientError(let code):
        return "Error cliente: \(code)"

    case .serverError(let code):
        return "Error servidor: \(code)"
    }
}

// También puedes usar if case para un solo caso sin switch:
func isRedirect(_ status: HTTPStatus) -> Bool {
    if case .redirect = status { return true }
    return false
}

// Y guard case:
func getRedirectURL(_ status: HTTPStatus) -> String? {
    guard case .redirect(let url) = status else { return nil }
    return url
}


// MARK: - CONCEPTO 4: Métodos y propiedades en enums

enum Coin: Double {
    case penny   = 0.01
    case nickel  = 0.05
    case dime    = 0.10
    case quarter = 0.25

    // Propiedad computada:
    var name: String {
        switch self {
        case .penny:   return "Penny"
        case .nickel:  return "Nickel"
        case .dime:    return "Dime"
        case .quarter: return "Quarter"
        }
    }

    // Método estático:
    static func totalValue(of coins: [Coin]) -> Double {
        coins.reduce(0) { $0 + $1.rawValue }
    }

    // Método mutating — cambia self (el enum es value type):
    mutating func upgrade() {
        switch self {
        case .penny:   self = .nickel
        case .nickel:  self = .dime
        case .dime:    self = .quarter
        case .quarter: break   // ya es el máximo
        }
    }
}


// MARK: - CONCEPTO 5: CaseIterable
//
// Cuando conformas CaseIterable, Swift genera automáticamente
// un array con todos los casos: `Coin.allCases`.
// Solo funciona si NINGÚN caso tiene associated values.

enum Season: CaseIterable {
    case spring, summer, autumn, winter
}

func demoIterable() {
    for season in Season.allCases {
        print(season)
    }
    print("Total estaciones: \(Season.allCases.count)")
}


// MARK: - CONCEPTO 6: Indirect enums — estructuras recursivas
//
// Un enum no puede contenerse a sí mismo directamente (sería de tamaño infinito).
// `indirect` indica al compilador que use una referencia en el heap para ese caso,
// rompiendo la recursión de tamaño.
//
// Uso típico: estructuras de datos recursivas (listas, árboles, expresiones).

indirect enum BinaryTree<T> {
    case empty
    case node(value: T, left: BinaryTree<T>, right: BinaryTree<T>)
}

func treeDepth<T>(_ tree: BinaryTree<T>) -> Int {
    switch tree {
    case .empty:
        return 0
    case .node(_, let left, let right):
        return 1 + max(treeDepth(left), treeDepth(right))
    }
}

func demoTree() {
    let tree = BinaryTree.node(
        value: 10,
        left: .node(value: 5, left: .empty, right: .empty),
        right: .node(value: 15, left: .empty, right: .empty)
    )
    print("Profundidad:", treeDepth(tree))  // 2
}


// MARK: - CONCEPTO 7: Enums como alternativa a subclases
//
// Un patrón muy habitual en Swift moderno:
// donde en otros lenguajes usarías una jerarquía de clases,
// en Swift usas un enum con associated values.
//
// VENTAJA: el switch es EXHAUSTIVO — el compilador te obliga a manejar
// todos los casos. Si añades un caso nuevo, TODOS los switches del proyecto
// darán error de compilación hasta que lo manejes.
// Con herencia, puedes olvidar un subtipo fácilmente.

// ❌ Patrón OOP clásico (propensa a olvidar casos):
// class Shape { func area() -> Double { 0 } }
// class Circle: Shape { ... }
// class Rectangle: Shape { ... }

// ✅ Patrón Swift con enum:
enum Shape {
    case circle(radius: Double)
    case rectangle(width: Double, height: Double)
    case triangle(base: Double, height: Double)

    var area: Double {
        switch self {
        case .circle(let r):
            return .pi * r * r
        case .rectangle(let w, let h):
            return w * h
        case .triangle(let b, let h):
            return 0.5 * b * h
        }
        // Si añades `.pentagon`, este switch dará error de compilación → seguro
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum EnumsExercises
// =============================================================================

enum EnumsExercises {

    // MARK: EJ 1 — ⭐ Raw values
    // ¿Qué imprime este código? ¿Por qué `invalid` es nil?

    enum Weekday: Int {
        case monday = 1
        case tuesday, wednesday, thursday, friday
        case saturday, sunday
    }

    static func ej1() {
        let day  = Weekday(rawValue: 3)
        let invalid = Weekday(rawValue: 8)

        print(day as Any)
        print(invalid as Any)
        print(Weekday.friday.rawValue)
    }


    // MARK: EJ 2 — ⭐⭐ Associated values vs raw values
    // ¿Compila este código? Si no, ¿por qué y cómo lo arreglarías?

    // enum Response: String {
    //     case success(data: String) = "ok"
    //     case failure = "error"
    // }


    // MARK: EJ 3 — ⭐⭐ Pattern matching
    // ¿Qué imprime? Fíjate en el orden de los casos del switch.

    enum Temperature {
        case freezing              // < 0
        case cold(degrees: Int)    // 0-15
        case warm(degrees: Int)    // 16-25
        case hot                   // > 25
    }

    static func ej3() {
        let temps: [Temperature] = [
            .cold(degrees: 10),
            .warm(degrees: 22),
            .freezing,
            .hot,
            .cold(degrees: 5)
        ]

        var coldCount = 0
        for temp in temps {
            if case .cold = temp { coldCount += 1 }
        }
        print("Días fríos: \(coldCount)")

        // ¿Qué imprime este switch?
        let t = Temperature.warm(degrees: 22)
        switch t {
        case .cold, .freezing:
            print("Abrígate")
        case .warm(let d) where d > 20:
            print("Agradable: \(d)°")
        case .warm:
            print("Fresquito")
        case .hot:
            print("Calor")
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐ Enum como máquina de estados
    // Implementa `transition(event:)` para que el switch sea exhaustivo.
    // ¿Qué ventaja tiene este diseño frente a usar un String o Int para el estado?

    enum PlayerState {
        case idle
        case loading(url: String)
        case playing(url: String, position: Double)
        case paused(url: String, position: Double)
        case error(message: String)
    }

    enum PlayerEvent {
        case play(url: String)
        case pause
        case resume
        case stop
        case fail(message: String)
    }

    static func transition(state: PlayerState, event: PlayerEvent) -> PlayerState {
        switch (state, event) {
        case (.idle, .play(let url)):
            return .loading(url: url)

        case (.loading(let url), _) where {
            if case .fail(let msg) = event { return true }
            return false
        }():
            if case .fail(let msg) = event { return .error(message: msg) }
            return state

        // ── Completa los casos que faltan ──
        // .loading → cuando termina de cargar → .playing
        // .playing → .pause → .paused
        // .paused  → .resume → .playing
        // cualquier estado → .stop → .idle
        // cualquier estado → .fail → .error

        default:
            return state
        }
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: Optional es un enum
    // Optional<T> en Swift está definido así:
    //
    //   enum Optional<Wrapped> {
    //       case none
    //       case some(Wrapped)
    //   }
    //
    // Teniendo esto en cuenta, ¿qué hacen estas expresiones?
    // Escribe el equivalente sin syntactic sugar (sin ?, sin if let).

    static func ej5() {
        let value: Int? = 42

        // Expresión A: if let x = value { print(x) }
        // ¿Cuál es el equivalente con switch/case?

        // Expresión B: value ?? 0
        // ¿Cuál es el equivalente con switch/case?

        // Expresión C: value?.description
        // ¿Cuál es el equivalente con switch/case?

        _ = value
    }

}


// =============================================================================
// MARK: - Respuestas (lee solo después de intentarlo)
// =============================================================================
//
// EJ 1: Optional(wednesday) / nil / 5
//        rawValue 3 → wednesday (monday=1, tuesday=2, wednesday=3).
//        rawValue 8 → nil: solo hay 7 días (1-7).
//        friday = 5 (monday=1 + 4 incrementos automáticos).
//
// EJ 2: NO compila.
//        Associated values y raw values son mutuamente excluyentes.
//        Fix opción A: quitar el raw value String y usar solo associated values.
//        Fix opción B: quitar associated values y usar solo raw values.
//        No hay forma de tener ambos en el mismo enum.
//
// EJ 3: "Días fríos: 2" (cold(10) y cold(5))
//        "Agradable: 22°" (warm(22), cumple where d > 20)
//        El caso .warm sin where actúa como fallback para warm ≤ 20.
//        El orden importa: Swift evalúa casos de arriba a abajo.
//
// EJ 4: Ventaja vs String/Int:
//        · El switch es EXHAUSTIVO — el compilador obliga a manejar todos los estados
//        · Los datos del estado (url, position) van ligados al estado mismo
//        · Imposible llegar a un estado inválido (ej: "playing" sin url)
//        · Añadir un estado nuevo → errores de compilación en todos los switches → 0 casos olvidados
//
// EJ 5:
//        A: switch value { case .some(let x): print(x); case .none: break }
//        B: switch value { case .some(let x): x; case .none: 0 }  (o if case)
//        C: switch value { case .some(let x): x.description; case .none: nil }
//           El ?. es básicamente un flatMap sobre el Optional.
