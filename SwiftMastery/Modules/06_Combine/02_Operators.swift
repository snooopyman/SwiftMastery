// =============================================================================
// MÓDULO 06 · Combine — Operadores esenciales
// =============================================================================
// Prerequisito: 01_Publishers.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Combine
import Foundation


// MARK: - ¿POR QUÉ importan los operadores?
//
// Los operadores son funciones que transforman publishers.
// Cada operador devuelve un NUEVO publisher — no mutan el original.
// Se encadenan como pipes: publisher.op1().op2().op3().sink()
//
// Hay más de 100 operadores en Combine. Los esenciales para entrevistas:
// Transformación: map, flatMap, compactMap, tryMap
// Filtrado:       filter, removeDuplicates, debounce, throttle
// Combinación:    combineLatest, merge, zip, switchToLatest
// Tiempo:         delay, timeout, debounce, throttle
// Error:          catch, replaceError, retry


var cancellables = Set<AnyCancellable>()


// MARK: - CONCEPTO 1: Operadores de transformación

// ── map: transforma cada valor ───────────────────────────────────────────────
[1, 2, 3].publisher
    .map { $0 * 2 }          // Int → Int
    .sink { print($0) }      // 2, 4, 6
    .store(in: &cancellables)

// ── compactMap: filtra nils resultado de transformación ──────────────────────
["1", "dos", "3", "cuatro"].publisher
    .compactMap { Int($0) }  // String → Int? → elimina nils
    .sink { print($0) }      // 1, 3
    .store(in: &cancellables)

// ── tryMap: map que puede lanzar errores ─────────────────────────────────────
struct ParseError: Error {}

["42", "abc"].publisher
    .tryMap { str -> Int in
        guard let n = Int(str) else { throw ParseError() }
        return n
    }
    .sink(
        receiveCompletion: { print("Completion: \($0)") },
        receiveValue: { print("Valor: \($0)") }
    )
    .store(in: &cancellables)
// Output: Valor: 42 → Completion: failure(ParseError())


// MARK: - CONCEPTO 2: flatMap — el operador más importante
//
// flatMap transforma cada valor en un NUEVO publisher y los aplana.
// Equivale al flatMap de arrays, pero con publishers.
//
// Caso de uso clásico: encadenar requests de red.
// El primer publisher emite un ID → flatMap lo convierte en un publisher de detalles.
//
// IMPORTANTE: flatMap suscribe a TODOS los publishers internos simultáneamente.
// Si eso no es lo que quieres, usa switchToLatest (ver más abajo).

struct Usuario { let id: Int; let nombre: String }
struct Detalle { let bio: String }

func fetchUsuario(id: Int) -> AnyPublisher<Usuario, Never> {
    Just(Usuario(id: id, nombre: "Usuario \(id)")).eraseToAnyPublisher()
}

func fetchDetalle(usuario: Usuario) -> AnyPublisher<Detalle, Never> {
    Just(Detalle(bio: "Bio de \(usuario.nombre)")).eraseToAnyPublisher()
}

// Encadenar dos requests:
[1, 2, 3].publisher
    .flatMap { id in fetchUsuario(id: id) }       // Int → Publisher<Usuario>
    .flatMap { usuario in fetchDetalle(usuario: usuario) }  // Usuario → Publisher<Detalle>
    .sink { print($0.bio) }
    .store(in: &cancellables)


// MARK: - CONCEPTO 3: Operadores de filtrado

// ── filter ───────────────────────────────────────────────────────────────────
[1,2,3,4,5].publisher
    .filter { $0.isMultiple(of: 2) }
    .sink { print($0) }  // 2, 4
    .store(in: &cancellables)

// ── removeDuplicates: filtra valores consecutivos iguales ────────────────────
// Útil para evitar re-renders innecesarios en SwiftUI
[1, 1, 2, 2, 2, 3, 1].publisher
    .removeDuplicates()
    .sink { print($0) }  // 1, 2, 3, 1  (no elimina no-consecutivos)
    .store(in: &cancellables)

// ── debounce: espera N segundos sin emisiones antes de pasar el último valor ─
// Caso de uso típico: búsqueda en tiempo real — esperar a que el usuario deje de escribir
let textoBusqueda = PassthroughSubject<String, Never>()

textoBusqueda
    .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
    .removeDuplicates()
    .sink { query in print("Buscando: \(query)") }
    .store(in: &cancellables)

// Aunque el usuario escriba "s", "sw", "swi", "swif", "swift"
// solo se ejecuta la búsqueda con "swift" si hay 300ms de silencio.

// ── throttle: limita la frecuencia de emisión ─────────────────────────────────
// A diferencia de debounce, throttle emite con regularidad (no espera silencio)
// latest: true → emite el último valor del intervalo
//         false → emite el primero del intervalo

let contador = PassthroughSubject<Int, Never>()
contador
    .throttle(for: .seconds(1), scheduler: RunLoop.main, latest: true)
    .sink { print("Throttled: \($0)") }
    .store(in: &cancellables)


// MARK: - CONCEPTO 4: combineLatest — combinar el estado de múltiples publishers
//
// combineLatest emite un nuevo valor cuando CUALQUIERA de los publishers emite.
// Siempre necesita al menos un valor de CADA publisher para poder emitir.
//
// Caso de uso clásico: validación de formulario (todos los campos deben ser válidos).

let nombreField = PassthroughSubject<String, Never>()
let emailField = PassthroughSubject<String, Never>()

nombreField
    .combineLatest(emailField)
    .map { nombre, email in
        !nombre.isEmpty && email.contains("@")
    }
    .sink { habilitado in print("Botón habilitado: \(habilitado)") }
    .store(in: &cancellables)

// Diferencia con zip:
// combineLatest: emite con CUALQUIER cambio (usa el último valor conocido)
// zip: emite solo cuando TODOS emiten un nuevo par (sincronizado)


// MARK: - CONCEPTO 5: merge vs combineLatest vs zip

// ── merge: une múltiples publishers del mismo tipo en uno ────────────────────
// Emite cualquier valor de cualquier publisher.
// Todos los publishers deben tener el mismo Output y Failure.
let p1 = [1, 3, 5].publisher
let p2 = [2, 4, 6].publisher

p1.merge(with: p2)
    .sink { print($0) }  // orden no garantizado: podría ser 1,2,3,4,5,6 o mezclado
    .store(in: &cancellables)

// ── zip: emite pares uno-a-uno ───────────────────────────────────────────────
// Emite cuando AMBOS publishers tienen un valor pendiente.
// Útil para sincronizar dos streams independientes.
let nombres = ["Ana", "Luis", "Eva"].publisher
let edades = [30, 25, 35].publisher

nombres.zip(edades)
    .sink { nombre, edad in print("\(nombre): \(edad)") }
    .store(in: &cancellables)
// Output: ("Ana", 30), ("Luis", 25), ("Eva", 35)  — siempre en pares


// MARK: - CONCEPTO 6: switchToLatest — cancelar el anterior al llegar uno nuevo
//
// switchToLatest recibe un Publisher<Publisher<T, E>, E> y emite solo del más reciente.
// Cuando llega un nuevo Publisher interno, cancela el anterior.
//
// Caso de uso: búsqueda en tiempo real donde cada keystroke inicia un nuevo request.
// No quieres ver resultados de búsquedas antiguas sobreescribiendo las nuevas.

func buscarEnRed(_ query: String) -> AnyPublisher<[String], Never> {
    // Simula un request de red con delay
    Just(["Resultado para: \(query)"])
        .delay(for: .milliseconds(200), scheduler: RunLoop.main)
        .eraseToAnyPublisher()
}

let campoBusqueda = PassthroughSubject<String, Never>()

campoBusqueda
    .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
    .map { query in buscarEnRed(query) }  // String → Publisher<[String]>
    .switchToLatest()                      // cancela búsquedas anteriores
    .sink { resultados in print("Resultados: \(resultados)") }
    .store(in: &cancellables)

// flatMap vs switchToLatest:
// flatMap → mantiene TODOS los publishers internos activos simultáneamente
// switchToLatest → solo el ÚLTIMO está activo, los anteriores se cancelan


// MARK: - CONCEPTO 7: Operadores de error

// ── catch: recuperar de un error con un publisher alternativo ─────────────────
Fail<Int, Error>(error: NSError(domain: "test", code: 0))
    .catch { _ in Just(0) }  // si hay error, emite 0
    .sink { print($0) }       // imprime 0
    .store(in: &cancellables)

// ── replaceError: reemplazar error con un valor por defecto ──────────────────
Fail<String, Error>(error: NSError(domain: "test", code: 0))
    .replaceError(with: "Error por defecto")
    .sink { print($0) }
    .store(in: &cancellables)

// ── retry: reintentar N veces antes de propagar el error ─────────────────────
var intentos = 0
Deferred {
    Future<Int, Error> { promise in
        intentos += 1
        if intentos < 3 {
            promise(.failure(NSError(domain: "net", code: 0)))
        } else {
            promise(.success(42))
        }
    }
}
.retry(3)
.sink(receiveCompletion: { print($0) }, receiveValue: { print($0) })
.store(in: &cancellables)
// Reintenta hasta 3 veces → al tercer intento tiene éxito y emite 42


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum CombineOperators
// =============================================================================

enum CombineOperators {

    // MARK: EJ 1 — ⭐⭐ Cadena de operadores
    // Dado este array de strings, construye un pipeline que:
    // 1. Filtre los que empiezan por "S"
    // 2. Los convierta a mayúsculas
    // 3. Elimine duplicados consecutivos
    // 4. Imprima el resultado con sink

    static func ej1() {
        let palabras = ["Swift", "Scala", "Python", "Scala", "Swift", "Java", "Scala"]
        var cancellables = Set<AnyCancellable>()
        // TODO: implementa el pipeline
        _ = palabras
        _ = cancellables
    }


    // MARK: EJ 2 — ⭐⭐⭐ debounce en búsqueda
    // Implementa un "buscador" que:
    // - Reciba un PassthroughSubject<String, Never> como campo de búsqueda
    // - Espere 300ms sin cambios antes de buscar
    // - Ignore consultas vacías
    // - Ignore consultas duplicadas consecutivas
    // - Imprima "Buscando: X" con el término final

    static func ej2() -> PassthroughSubject<String, Never> {
        let campo = PassthroughSubject<String, Never>()
        var cancellables = Set<AnyCancellable>()
        // TODO: implementa el pipeline sobre `campo`
        _ = cancellables
        return campo
    }


    // MARK: EJ 3 — ⭐⭐⭐ combineLatest para validar formulario
    // Implementa la validación de un formulario con:
    // - campo1: nombre (mínimo 2 caracteres)
    // - campo2: email (contiene "@" y ".")
    // - Emite true cuando ambos son válidos simultáneamente
    // - Emite false si cualquiera deja de ser válido

    static func ej3() -> (
        nombre: PassthroughSubject<String, Never>,
        email: PassthroughSubject<String, Never>,
        publisher: AnyPublisher<Bool, Never>
    ) {
        let nombre = PassthroughSubject<String, Never>()
        let email = PassthroughSubject<String, Never>()
        // TODO: combina nombre y email con combineLatest
        let valido = nombre.map { _ in false }.eraseToAnyPublisher()  // placeholder
        return (nombre, email, valido)
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ flatMap vs switchToLatest
    // Tienes un campo de búsqueda. Por cada texto emitido,
    // se lanza un request simulado con delay de 500ms.
    // a) Implementa con flatMap — ¿qué problema tiene?
    // b) Implementa con switchToLatest — ¿qué soluciona?

    static func buscarSimulado(_ query: String) -> AnyPublisher<String, Never> {
        Just("Resultado: \(query)")
            .delay(for: .milliseconds(500), scheduler: RunLoop.main)
            .eraseToAnyPublisher()
    }

    static func ej4conFlatMap(campo: PassthroughSubject<String, Never>) {
        var cancellables = Set<AnyCancellable>()
        // TODO: implementa con flatMap
        _ = cancellables
    }

    static func ej4conSwitchToLatest(campo: PassthroughSubject<String, Never>) {
        var cancellables = Set<AnyCancellable>()
        // TODO: implementa con map + switchToLatest
        _ = cancellables
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: retry con backoff exponencial
    // Implementa un publisher que:
    // - Falle las primeras 2 veces
    // - Reintente con un delay creciente: 1s, 2s, 4s (backoff exponencial)
    // - Tenga un máximo de 3 reintentos
    // Pista: combina retry con delay o usa zip con un timer.

    // TODO: implementa el publisher con backoff exponencial
}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   palabras.publisher
//       .filter { $0.hasPrefix("S") }
//       .map { $0.uppercased() }
//       .removeDuplicates()
//       .sink { print($0) }
//       .store(in: &cancellables)
//   // Output: SWIFT, SCALA  (SCALA2 es duplicado consecutivo de SCALA1)
//
// EJ 2:
//   campo
//       .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
//       .filter { !$0.isEmpty }
//       .removeDuplicates()
//       .sink { print("Buscando: \($0)") }
//       .store(in: &cancellables)
//
// EJ 3:
//   let valido = nombre.combineLatest(email)
//       .map { n, e in n.count >= 2 && e.contains("@") && e.contains(".") }
//       .eraseToAnyPublisher()
//
// EJ 4:
//   flatMap: todos los requests anteriores siguen activos.
//   Si el usuario escribe "s", "sw", "swi", "swift" rápidamente,
//   los 4 requests corren en paralelo. El resultado de "s" puede llegar
//   después del de "swift" y sobreescribir la UI → resultados stale.
//
//   switchToLatest: cancela el request anterior al llegar uno nuevo.
//   Solo el último request está activo → siempre veremos resultados frescos.
//
//   Con flatMap:
//     campo.flatMap { buscarSimulado($0) }.sink { ... }
//
//   Con switchToLatest:
//     campo.map { buscarSimulado($0) }.switchToLatest().sink { ... }
//
// EJ 5: Backoff exponencial (concepto)
//   No existe operador nativo de backoff en Combine.
//   Estrategia habitual:
//     - Usar .retry(3) + tracearlo externamente con un contador
//     - O reemplazar con async/await + bucle con Task.sleep(nanoseconds:)
//     que es más legible para backoff:
//   for attempt in 1...3 {
//       do { return try await fetchData() }
//       catch {
//           let delay = pow(2.0, Double(attempt))
//           try await Task.sleep(for: .seconds(delay))
//       }
//   }
//   Éste es un buen ejemplo de dónde async/await gana a Combine en legibilidad.
