// =============================================================================
// MÓDULO 06 · Combine — Publishers, Subscribers y el modelo de datos reactivo
// =============================================================================
// Prerequisito: 02_Concurrency (async/await) · conocer closures
// Nivel: Intermedio → Senior
// =============================================================================

import Combine
import Foundation


// MARK: - ¿QUÉ es Combine?
//
// Combine es el framework reactivo de Apple (iOS 13+).
// Modela flujos de valores asíncronos como una cadena de operadores.
//
// Tres conceptos centrales:
//
// 1. Publisher — produce valores a lo largo del tiempo
//    Tipo genérico: Publisher<Output, Failure>
//    Output = tipo de los valores que emite
//    Failure = tipo del error (Never si no puede fallar)
//
// 2. Operator — transforma, filtra o combina publishers
//    map, filter, flatMap, combineLatest... (ver 02_Operators.swift)
//
// 3. Subscriber — consume los valores finales
//    sink(receiveValue:) → el más común
//    assign(to:on:) → asigna directamente a una propiedad
//
// El flujo siempre es: Publisher → [Operators] → Subscriber
// Sin subscriber, el publisher NO emite nada (pull-based por defecto).


// MARK: - CONCEPTO 1: Publishers fundamentales

// ── Just: emite UN valor y termina ──────────────────────────────────────────
let just = Just(42)
// Output: Int, Failure: Never

// ── Empty: no emite nada y termina inmediatamente ───────────────────────────
let empty = Empty<Int, Never>()

// ── Fail: emite un error inmediatamente ─────────────────────────────────────
struct MiError: Error {}
let fail = Fail<Int, MiError>(error: MiError())

// ── Future: emite UN valor de forma asíncrona (como una Promise) ─────────────
let future = Future<String, Error> { promise in
    // Ejecuta trabajo asíncrono y llama promise cuando termina
    DispatchQueue.global().asyncAfter(deadline: .now() + 1) {
        promise(.success("Resultado"))
        // o promise(.failure(MiError()))
    }
}
// Nota: Future ejecuta su closure INMEDIATAMENTE (eager), no cuando hay subscriber.
// Esto lo diferencia de lazy publishers como Deferred.

// ── Deferred: crea el publisher cuando alguien se suscribe (lazy) ───────────
let deferred = Deferred {
    // Este closure se ejecuta en el momento de la suscripción
    Future<Int, Never> { promise in
        promise(.success(Int.random(in: 1...100)))
    }
}

// ── Timer.publish: emite valores en intervalos regulares ────────────────────
let timer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()
// Output: Date, Failure: Never


// MARK: - CONCEPTO 2: Subscriber con sink

// sink recibe el completion (finished o failure) y cada valor emitido.
// Devuelve un AnyCancellable — DEBES guardarlo o la suscripción muere.

var cancellables = Set<AnyCancellable>()

Just("Hola Combine")
    .sink(
        receiveCompletion: { completion in
            switch completion {
            case .finished:
                print("Completado sin error")
            case .failure(let error):
                print("Error: \(error)")
            }
        },
        receiveValue: { valor in
            print("Recibido: \(valor)")
        }
    )
    .store(in: &cancellables)  // guarda el AnyCancellable


// MARK: - CONCEPTO 3: AnyCancellable — gestión del ciclo de vida
//
// Cuando un AnyCancellable se destruye → cancela la suscripción.
// Por eso SIEMPRE debes guardarlos.
//
// Patrones comunes:
//   var cancellables = Set<AnyCancellable>()   → para múltiples suscripciones
//   var cancellable: AnyCancellable?           → para una sola
//
// Si no guardas el AnyCancellable, la suscripción se cancela INMEDIATAMENTE.

class VistaModelo {
    private var cancellables = Set<AnyCancellable>()

    init() {
        // ❌ MAL — la suscripción muere al salir del scope
        // Just(42).sink { print($0) }

        // ✅ BIEN — guardado en el Set
        Just(42)
            .sink { print($0) }
            .store(in: &cancellables)
    }

    deinit {
        // Cuando VistaModelo se destruye, cancellables se destruye
        // y todas las suscripciones se cancelan automáticamente
    }
}


// MARK: - CONCEPTO 4: assign(to:on:) y assign(to:)
//
// assign asigna directamente a una propiedad @Published o a un objeto.
// Más conciso que sink cuando solo quieres actualizar una propiedad.

class ContadorVM {
    @Published var conteo: Int = 0
    private var cancellables = Set<AnyCancellable>()

    init() {
        // assign(to:on:) — asigna a una propiedad de un objeto
        // Crea un retain cycle si el objeto se referencia a sí mismo → usar [weak self]
        Just(10)
            .assign(to: \.conteo, on: self)
            .store(in: &cancellables)

        // assign(to:) — asigna a un @Published directamente (sin retain cycle)
        // Solo disponible con @Published
        Just(20)
            .assign(to: &$conteo)  // &$ = inout binding al Publisher de @Published
    }
}


// MARK: - CONCEPTO 5: NotificationCenter como Publisher
//
// NotificationCenter tiene un publisher nativo — sin necesidad de addObserver.
// Permite componer la notificación con operadores Combine.

let notificacion = NotificationCenter.default
    .publisher(for: UIApplication.didBecomeActiveNotification)
// Output: Notification, Failure: Never

// Uso típico:
NotificationCenter.default
    .publisher(for: UIApplication.didBecomeActiveNotification)
    .sink { _ in print("App activa") }
    .store(in: &cancellables)

// Necesitamos importar UIKit para el ejemplo — simulamos con otra notificación
NotificationCenter.default
    .publisher(for: NSNotification.Name("MiNotificacion"))
    .compactMap { $0.userInfo?["clave"] as? String }
    .sink { print("Valor: \($0)") }
    .store(in: &cancellables)


// MARK: - CONCEPTO 6: URLSession.DataTaskPublisher
//
// URLSession tiene un publisher para hacer requests de red.
// Es la alternativa Combine a async/await data(from:).
// (Para código nuevo preferir async/await — ver 04_CombineVsAsync.swift)

func fetchJSON(url: URL) -> AnyPublisher<Data, URLError> {
    URLSession.shared
        .dataTaskPublisher(for: url)
        .map(\.data)           // solo nos interesa el Data (no la URLResponse)
        .eraseToAnyPublisher() // borra el tipo concreto → AnyPublisher
}

// eraseToAnyPublisher() es fundamental para exponer publishers en APIs públicas.
// Sin él, el tipo sería algo como:
// Publishers.Map<URLSession.DataTaskPublisher, Data>
// — imposible de escribir en una firma de función.


// MARK: - CONCEPTO 7: AnyPublisher — type erasure
//
// AnyPublisher<Output, Failure> borra el tipo concreto del publisher.
// Uso obligatorio en APIs públicas para no exponer detalles de implementación.
// Equivale a `any Publisher` pero es la convención establecida en Combine.

protocol ServicioRed {
    func obtenerUsuario(id: Int) -> AnyPublisher<String, Error>
    // ✅ AnyPublisher — el caller no necesita saber si es Future, DataTaskPublisher, etc.
}

class ServicioRedReal: ServicioRed {
    func obtenerUsuario(id: Int) -> AnyPublisher<String, Error> {
        Just("Usuario \(id)")
            .setFailureType(to: Error.self)  // convierte Never a Error
            .eraseToAnyPublisher()
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum CombinePublishers
// =============================================================================

enum CombinePublishers {

    // MARK: EJ 1 — ⭐⭐ Suscripción básica
    // Crea un publisher que emita los números del 1 al 5,
    // filtre los pares, y los imprima con sink.
    // Recuerda guardar el AnyCancellable.

    static func ej1() {
        var cancellables = Set<AnyCancellable>()
        // TODO: implementa usando [1,2,3,4,5].publisher
    }


    // MARK: EJ 2 — ⭐⭐ Ciclo de vida del AnyCancellable
    // ¿Qué imprime este código? ¿Por qué?

    static func ej2() {
        // Versión A
        Just("A").sink { print($0) }
        // Versión B
        var c: AnyCancellable?
        c = Just("B").sink { print($0) }
        _ = c
        // Versión C
        var cancellables = Set<AnyCancellable>()
        Just("C").sink { print($0) }.store(in: &cancellables)
        // TODO: explica qué imprime y por qué
    }


    // MARK: EJ 3 — ⭐⭐⭐ Future vs Deferred
    // Implementa dos funciones que devuelvan un número aleatorio:
    // a) usando Future (eager)
    // b) usando Deferred { Future { } } (lazy)
    // ¿Cuándo se genera el número en cada caso?
    // Pista: añade un print dentro para observar cuándo se ejecuta.

    static func numeroAleatorioEager() -> AnyPublisher<Int, Never> {
        // TODO: implementa con Future
        return Just(0).eraseToAnyPublisher()
    }

    static func numeroAleatorioLazy() -> AnyPublisher<Int, Never> {
        // TODO: implementa con Deferred { Future { } }
        return Just(0).eraseToAnyPublisher()
    }


    // MARK: EJ 4 — ⭐⭐⭐ URLSession publisher
    // Implementa `fetchTitulo(url:)` que devuelva
    // AnyPublisher<String, Error> con el título de la página
    // (simula decodificando JSON con Codable, no hace falta URL real).
    // Estructura esperada: { "titulo": "Mi titulo" }

    struct Pagina: Decodable { let titulo: String }

    static func fetchTitulo(url: URL) -> AnyPublisher<String, Error> {
        // TODO: usa dataTaskPublisher + decode + map(\.titulo)
        return Fail(error: URLError(.badURL)).eraseToAnyPublisher()
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: diseñar una API reactiva
    // Diseña un protocolo `RepositorioUsuarios` con un publisher
    // que emita [Usuario] cada vez que cambien los datos.
    // Implementa una versión mock que emita datos de prueba.
    // ¿Por qué usar AnyPublisher en el protocolo y no el tipo concreto?

    struct Usuario: Identifiable {
        let id: Int
        let nombre: String
    }

    // TODO: define el protocolo y la implementación mock

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   [1,2,3,4,5].publisher
//       .filter { $0 % 2 == 0 }
//       .sink { print($0) }
//       .store(in: &cancellables)
//   // Imprime: 2, 4
//
// EJ 2:
//   - Versión A: NO imprime "A" — el AnyCancellable se descarta inmediatamente
//     al no asignarse a ninguna variable. La suscripción se cancela al instante.
//   - Versión B: SÍ imprime "B" — c guarda el AnyCancellable hasta el final del scope
//   - Versión C: SÍ imprime "C" — cancellables retiene el AnyCancellable
//
// EJ 3:
//   func numeroAleatorioEager() -> AnyPublisher<Int, Never> {
//       Future { promise in
//           print("Generando eager")  // se ejecuta AL CREAR el Future
//           promise(.success(Int.random(in: 1...100)))
//       }.eraseToAnyPublisher()
//   }
//   func numeroAleatorioLazy() -> AnyPublisher<Int, Never> {
//       Deferred {
//           Future { promise in
//               print("Generando lazy")  // se ejecuta AL SUSCRIBIRSE
//               promise(.success(Int.random(in: 1...100)))
//           }
//       }.eraseToAnyPublisher()
//   }
//   Con eager: el número se genera al llamar la función (aunque nadie se suscriba).
//   Con lazy: el número se genera solo cuando alguien llama .sink()
//
// EJ 4:
//   static func fetchTitulo(url: URL) -> AnyPublisher<String, Error> {
//       URLSession.shared
//           .dataTaskPublisher(for: url)
//           .map(\.data)
//           .decode(type: Pagina.self, decoder: JSONDecoder())
//           .map(\.titulo)
//           .eraseToAnyPublisher()
//   }
//
// EJ 5:
//   protocol RepositorioUsuarios {
//       var usuarios: AnyPublisher<[Usuario], Never> { get }
//   }
//   class RepositorioMock: RepositorioUsuarios {
//       private let subject = CurrentValueSubject<[Usuario], Never>([
//           Usuario(id: 1, nombre: "Ana"), Usuario(id: 2, nombre: "Luis")
//       ])
//       var usuarios: AnyPublisher<[Usuario], Never> { subject.eraseToAnyPublisher() }
//   }
//   AnyPublisher en el protocolo: el caller no depende de si el publisher es
//   un Subject, un dataTaskPublisher, o cualquier otra implementación.
//   Oculta detalles de implementación y permite cambiarlos sin romper la API.
