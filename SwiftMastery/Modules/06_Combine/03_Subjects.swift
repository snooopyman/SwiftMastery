// =============================================================================
// MÓDULO 06 · Combine — Subjects: PassthroughSubject y CurrentValueSubject
// =============================================================================
// Prerequisito: 01_Publishers.swift · 02_Operators.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Combine
import Foundation


// MARK: - ¿QUÉ es un Subject?
//
// Un Subject es un publisher que también es subscriber.
// Te permite EMITIR valores imperativamente desde fuera del pipeline.
// Es el puente entre código imperativo y el mundo reactivo de Combine.
//
// Sin Subjects, no podrías emitir valores "cuando quieras" —
// los publishers normales (Just, Future) emiten solos según su lógica interna.
//
// Hay dos tipos:
// 1. PassthroughSubject<Output, Failure> — sin valor inicial, solo reenvía
// 2. CurrentValueSubject<Output, Failure> — guarda el último valor emitido
//
// Ambos conforman Publisher → se pueden usar en cualquier pipeline.


// MARK: - CONCEPTO 1: PassthroughSubject
//
// Emite valores cuando llamas send(_:).
// Los nuevos suscriptores NO reciben valores pasados — solo los futuros.
// Útil para: eventos discretos (tap de botón, notificaciones, acciones).

let tap = PassthroughSubject<Void, Never>()

var cancellables = Set<AnyCancellable>()

tap.sink { _ in print("Botón pulsado") }.store(in: &cancellables)

tap.send()  // imprime "Botón pulsado"
tap.send()  // imprime "Botón pulsado"

// El suscriptor que se une DESPUÉS no recibe los valores anteriores:
tap.send()  // solo el suscriptor anterior lo recibe
let _ = tap.sink { _ in print("Nuevo suscriptor") }  // solo recibe los futuros


// MARK: - CONCEPTO 2: CurrentValueSubject
//
// Tiene un valor inicial y siempre guarda el último valor emitido.
// Los nuevos suscriptores reciben el valor ACTUAL al suscribirse.
// Útil para: estado (no eventos). Equivale a un @Published pero manual.
//
// Proporciona .value para leer el valor actual de forma síncrona.

let estado = CurrentValueSubject<String, Never>("cargando")

estado.sink { print("Suscriptor 1: \($0)") }.store(in: &cancellables)
// Imprime inmediatamente: "Suscriptor 1: cargando"

estado.send("éxito")  // imprime "Suscriptor 1: éxito"

// Nuevo suscriptor recibe el valor actual ("éxito"):
estado.sink { print("Suscriptor 2: \($0)") }.store(in: &cancellables)
// Imprime: "Suscriptor 2: éxito"

// Lectura síncrona del valor actual:
print(estado.value)  // "éxito"

// Escritura directa (equivale a send):
estado.value = "actualizado"  // también emite a todos los suscriptores


// MARK: - CONCEPTO 3: Diferencias clave

// ┌────────────────────────┬───────────────────────┬───────────────────────┐
// │                        │ PassthroughSubject    │ CurrentValueSubject   │
// ├────────────────────────┼───────────────────────┼───────────────────────┤
// │ Valor inicial          │ No                    │ Sí (obligatorio)      │
// │ Nuevos suscriptores    │ Solo valores futuros  │ Reciben valor actual  │
// │ .value                 │ No disponible         │ Sí — lectura síncrona │
// │ Caso de uso            │ Eventos discretos     │ Estado continuo       │
// │ Equivale a             │ Evento de botón       │ @Published            │
// └────────────────────────┴───────────────────────┴───────────────────────┘


// MARK: - CONCEPTO 4: Completar y terminar un Subject
//
// Los Subjects pueden completarse enviando un Subscribers.Completion.
// Una vez completado, no acepta más valores ni suscriptores activos.
//
// send(completion:) acepta:
// - .finished → terminó sin error
// - .failure(error) → terminó con error

let fuente = PassthroughSubject<Int, Error>()

fuente.sink(
    receiveCompletion: { print("Completion: \($0)") },
    receiveValue: { print("Valor: \($0)") }
).store(in: &cancellables)

fuente.send(1)
fuente.send(2)
fuente.send(completion: .finished)
fuente.send(3)  // ignorado — ya está completado
// Output: Valor: 1 · Valor: 2 · Completion: finished


// MARK: - CONCEPTO 5: Subject como puente imperativo → reactivo
//
// Patrón más común: Subject como propiedad privada del VM,
// expuesto como AnyPublisher para que el exterior no pueda emitir.

class EventoBus {
    // Privado: solo el VM puede emitir
    private let _errores = PassthroughSubject<Error, Never>()

    // Público: cualquiera puede suscribirse, nadie puede emitir
    var errores: AnyPublisher<Error, Never> {
        _errores.eraseToAnyPublisher()
    }

    func procesarDatos() {
        // Solo internamente podemos enviar valores
        // _errores.send(MiError())
    }
}


// MARK: - CONCEPTO 6: Subject vs @Published
//
// @Published es básicamente un CurrentValueSubject integrado en un property wrapper.
// Genera automáticamente un Publisher cuando la propiedad cambia.
//
// @Published:
// - Solo en clases (structs no pueden usar property wrappers de referencia)
// - Más ergonómico en SwiftUI (@Published → $propiedad → Binding)
// - No puedes enviar completion (no puedes "terminar" un @Published)
//
// CurrentValueSubject:
// - Más flexible: puedes enviarlo como completion, error, o desde fuera de la clase
// - Acceso directo al valor con .value
// - Útil cuando necesitas más control que @Published

class VistaModeloConPublished {
    @Published var texto: String = ""
    // $texto es un Published<String>.Publisher
    // Se puede usar con .sink, .map, etc.
}

class VistaModeloConSubject {
    let texto = CurrentValueSubject<String, Never>("")
    // Equivalente, pero con más control:
    // texto.send("nuevo")
    // texto.value → lectura síncrona
    // texto.send(completion: .finished) → posible
}


// MARK: - CONCEPTO 7: Multicast — compartir una suscripción costosa
//
// Por defecto, cada subscriber tiene su propia suscripción independiente.
// Si el publisher es costoso (request de red), se ejecuta N veces para N subscribers.
//
// multicast + connect (o autoconnect) hace que TODOS los subscribers
// compartan una ÚNICA suscripción.

func fetchDatosCaros() -> AnyPublisher<Int, Never> {
    print("Iniciando request costoso")
    return Just(42).eraseToAnyPublisher()
}

// Sin multicast: el request se ejecuta 2 veces
let sin = fetchDatosCaros()
sin.sink { _ in }.store(in: &cancellables)
sin.sink { _ in }.store(in: &cancellables)  // segunda ejecución

// Con multicast: el request se ejecuta 1 vez
let shared = fetchDatosCaros().share()
shared.sink { _ in }.store(in: &cancellables)
shared.sink { _ in }.store(in: &cancellables)  // reutiliza la misma suscripción


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum CombineSubjects
// =============================================================================

enum CombineSubjects {

    // MARK: EJ 1 — ⭐⭐ PassthroughSubject básico
    // Crea un PassthroughSubject<Int, Never>.
    // Suscríbete ANTES y DESPUÉS de enviar valores.
    // ¿Qué recibe cada suscriptor?

    static func ej1() {
        var cancellables = Set<AnyCancellable>()
        // TODO: implementa y explica la diferencia entre suscriptores
        _ = cancellables
    }


    // MARK: EJ 2 — ⭐⭐⭐ Estado con CurrentValueSubject
    // Implementa un `DescargaVM` que modele el estado de una descarga:
    // - Estado: enum con .idle, .descargando(progreso: Double), .completado, .error(String)
    // - Propiedad `estado` como CurrentValueSubject
    // - Función `simularDescarga()` que emita los estados en orden con pequeños delays
    // El estado inicial debe ser .idle y cualquier suscriptor debe recibirlo al suscribirse.

    enum EstadoDescarga: CustomStringConvertible {
        case idle
        case descargando(progreso: Double)
        case completado
        case error(String)

        var description: String {
            switch self {
            case .idle: return "idle"
            case .descargando(let p): return "descargando \(Int(p * 100))%"
            case .completado: return "completado"
            case .error(let msg): return "error: \(msg)"
            }
        }
    }

    // TODO: implementa DescargaVM


    // MARK: EJ 3 — ⭐⭐⭐ Encapsular Subject
    // Implementa `SensorTemperatura` que:
    // - Tenga un Subject privado que emita lecturas (Double)
    // - Exponga un AnyPublisher<Double, Never> llamado `temperatura`
    // - Tenga `func registrarLectura(_ celsius: Double)` que emita internamente
    // - Nadie fuera de la clase puede emitir valores directamente

    // TODO: implementa SensorTemperatura


    // MARK: EJ 4 — ⭐⭐⭐ @Published vs CurrentValueSubject
    // Implementa la misma clase de dos formas:
    // Un contador con valor inicial 0, que se puede incrementar/decrementar,
    // y que expone el valor actual y un publisher de cambios.
    // Versión A: usando @Published
    // Versión B: usando CurrentValueSubject
    // ¿En qué casos preferirías una sobre la otra?

    // TODO: implementa ContadorPublished y ContadorSubject


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: bus de eventos
    // Implementa un `EventBus` genérico que:
    // - Permita publicar eventos de cualquier tipo
    // - Permita suscribirse a eventos de un tipo específico
    // - Sea thread-safe (pista: usa @MainActor o un actor)
    // Interfaz esperada:
    //   bus.publish(MiEvento())
    //   bus.on(MiEvento.self).sink { evento in ... }

    // TODO: implementa EventBus
}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   let subject = PassthroughSubject<Int, Never>()
//   // Suscriptor antes:
//   subject.sink { print("Antes: \($0)") }.store(in: &c)
//   subject.send(1)  // imprime "Antes: 1"
//   subject.send(2)  // imprime "Antes: 2"
//   // Suscriptor después:
//   subject.sink { print("Después: \($0)") }.store(in: &c)
//   subject.send(3)  // imprime "Antes: 3" y "Después: 3"
//   // Conclusión: el segundo suscriptor NO recibe 1 ni 2 — solo valores futuros.
//
// EJ 2:
//   class DescargaVM {
//       let estado = CurrentValueSubject<EstadoDescarga, Never>(.idle)
//
//       func simularDescarga() {
//           Task {
//               estado.send(.descargando(progreso: 0.3))
//               try? await Task.sleep(for: .seconds(0.5))
//               estado.send(.descargando(progreso: 0.7))
//               try? await Task.sleep(for: .seconds(0.5))
//               estado.send(.completado)
//           }
//       }
//   }
//
// EJ 3:
//   class SensorTemperatura {
//       private let _temperatura = PassthroughSubject<Double, Never>()
//       var temperatura: AnyPublisher<Double, Never> {
//           _temperatura.eraseToAnyPublisher()
//       }
//       func registrarLectura(_ celsius: Double) {
//           _temperatura.send(celsius)
//       }
//   }
//
// EJ 4:
//   class ContadorPublished {
//       @Published var valor: Int = 0
//       func incrementar() { valor += 1 }
//       func decrementar() { valor -= 1 }
//   }
//   class ContadorSubject {
//       let valor = CurrentValueSubject<Int, Never>(0)
//       func incrementar() { valor.send(valor.value + 1) }
//       func decrementar() { valor.send(valor.value - 1) }
//   }
//   @Published: más ergonómico en SwiftUI, sintaxis más limpia con $valor.
//   CurrentValueSubject: cuando necesitas .send(completion:), acceso a .value
//   fuera de la clase, o cuando la clase no hereda de ObservableObject.
//
// EJ 5: EventBus genérico
//   @MainActor
//   class EventBus {
//       private var subjects: [ObjectIdentifier: Any] = [:]
//
//       func subject<T>(for type: T.Type) -> PassthroughSubject<T, Never> {
//           let key = ObjectIdentifier(type)
//           if let existing = subjects[key] as? PassthroughSubject<T, Never> {
//               return existing
//           }
//           let new = PassthroughSubject<T, Never>()
//           subjects[key] = new
//           return new
//       }
//
//       func publish<T>(_ event: T) {
//           subject(for: T.self).send(event)
//       }
//
//       func on<T>(_ type: T.Type) -> AnyPublisher<T, Never> {
//           subject(for: type).eraseToAnyPublisher()
//       }
//   }
