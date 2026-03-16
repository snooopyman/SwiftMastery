// =============================================================================
// MÓDULO 02 · Concurrencia — AsyncSequence y AsyncStream
// =============================================================================
// THEORY.md → sección "AsyncSequence"
// Prerequisito: 01_AsyncAwait.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿QUÉ ES ASYNCSEQUENCE?
//
// AsyncSequence es la versión asíncrona de Sequence.
// En lugar de devolver valores de golpe (como un Array),
// entrega valores UNO A UNO conforme están disponibles.
//
// Casos de uso:
//   · Bytes de una descarga de red (conforme llegan)
//   · Notificaciones del sistema (evento a evento)
//   · Resultados de búsqueda en tiempo real
//   · Datos de un sensor (GPS, acelerómetro)
//   · Líneas de un fichero grande (sin cargar todo en memoria)
//
// Es la alternativa moderna a Combine Publishers para streams simples.


// MARK: - CONCEPTO 1: for await — consumir un AsyncSequence

func demoForAwait() async throws {
    // URLSession tiene APIs AsyncSequence nativas:
    let url = URL(string: "https://example.com/data")!
    let (bytes, _) = try await URLSession.shared.bytes(from: url)

    // for await consume el stream byte a byte:
    var totalBytes = 0
    for try await byte in bytes {
        totalBytes += 1
        _ = byte
    }
    print("Total: \(totalBytes) bytes")

    // También funciona con líneas de texto:
    for try await line in bytes.lines {
        print(line)  // cada línea llega conforme se descarga
    }
}

// Beneficio clave: no necesitas cargar TODO en memoria antes de procesar.
// Con URLSession.data() esperas a que LLEGUE TODO, luego procesas.
// Con bytes(from:) procesas MIENTRAS llega — mejor para ficheros grandes.


// MARK: - CONCEPTO 2: AsyncStream — crear tu propio AsyncSequence

// AsyncStream es la forma más sencilla de crear un AsyncSequence custom.
// Lo usas cuando PRODUCES valores de forma asíncrona desde alguna fuente
// (timer, sensor, WebSocket, delegate de red, etc.)

func makeTimerStream(interval: Duration, count: Int) -> AsyncStream<Int> {
    AsyncStream { continuation in
        // continuation es el puente entre el mundo callback y async/await

        Task {
            for i in 0..<count {
                try? await Task.sleep(for: interval)
                continuation.yield(i)  // entrega el siguiente valor al consumer
            }
            continuation.finish()  // señala el final del stream
        }
    }
}

func demoAsyncStream() async {
    let timer = makeTimerStream(interval: .milliseconds(100), count: 5)

    for await tick in timer {
        print("Tick: \(tick)")
    }
    print("Timer terminado")
}


// MARK: - CONCEPTO 3: AsyncThrowingStream — con errores

func makeNetworkStream(url: URL) -> AsyncThrowingStream<Data, Error> {
    AsyncThrowingStream { continuation in
        Task {
            do {
                for i in 0..<10 {
                    try await Task.sleep(for: .milliseconds(50))

                    if i == 7 {
                        // Simula un error de red
                        continuation.finish(throwing: URLError(.networkConnectionLost))
                        return
                    }

                    let chunk = Data("chunk-\(i)".utf8)
                    continuation.yield(chunk)
                }
                continuation.finish()  // sin error
            } catch {
                continuation.finish(throwing: error)
            }
        }
    }
}

func consumeNetworkStream(url: URL) async {
    let stream = makeNetworkStream(url: url)

    do {
        for try await chunk in stream {
            print("Recibido: \(chunk.count) bytes")
        }
    } catch {
        print("Error de red: \(error)")
    }
}


// MARK: - CONCEPTO 4: Cancelación en AsyncStream

func makeCancellableStream() -> AsyncStream<Int> {
    AsyncStream { continuation in
        // onTermination se llama cuando:
        //   · El consumer cancela (task cancelada)
        //   · El producer llama continuation.finish()
        continuation.onTermination = { reason in
            switch reason {
            case .cancelled:
                print("Stream cancelado — libera recursos aquí")
                // Aquí cerrarías WebSocket, detendrías sensor, etc.
            case .finished:
                print("Stream terminado normalmente")
            @unknown default:
                break
            }
        }

        Task {
            var count = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                continuation.yield(count)
                count += 1
            }
            continuation.finish()
        }
    }
}


// MARK: - CONCEPTO 5: Operadores sobre AsyncSequence

func demoOperators() async {
    let stream = makeTimerStream(interval: .milliseconds(50), count: 20)

    // AsyncSequence tiene versiones async de los operadores comunes:

    // map:
    let doubled = stream.map { $0 * 2 }
    for await value in doubled {
        print(value)
    }

    // filter:
    let evens = makeTimerStream(interval: .milliseconds(50), count: 20)
        .filter { $0 % 2 == 0 }
    for await value in evens { print(value) }

    // prefix (equivalente a take):
    let firstThree = makeTimerStream(interval: .milliseconds(50), count: 20)
        .prefix(3)
    for await value in firstThree { print(value) }
    // El stream se cancela automáticamente después del tercer valor
}


// MARK: - CONCEPTO 6: NotificationCenter como AsyncSequence

func demoNotifications() async {
    // NotificationCenter tiene soporte nativo para AsyncSequence:
    let notifications = NotificationCenter.default
        .notifications(named: UIApplication.didBecomeActiveNotification)

    for await notification in notifications {
        print("App activa: \(notification)")
        // Este loop corre para siempre hasta que se cancele la task
    }
}


// MARK: - CONCEPTO 7: AsyncSequence vs Combine

//  ┌──────────────────────────────────────────────────────────────────┐
//  │            AsyncSequence vs Combine Publishers                   │
//  │                                                                  │
//  │  AsyncSequence                  Combine                          │
//  │  · Parte del lenguaje           · Framework adicional            │
//  │  · for await — simple           · sink/receive — más verboso     │
//  │  · Un solo consumer             · Múltiples subscribers          │
//  │  · Backpressure automático      · Backpressure manual            │
//  │  · Cancelación con Task         · AnyCancellable                 │
//  │  · Sin operadores complejos     · merge, combineLatest, etc.     │
//  │                                                                  │
//  │  Usa AsyncSequence cuando:      Usa Combine cuando:             │
//  │  · Stream lineal simple         · Múltiples subscribers          │
//  │  · Un consumer                  · merge/combineLatest necesario  │
//  │  · Código nuevo Swift 6         · Código existente con Combine   │
//  └──────────────────────────────────────────────────────────────────┘


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum AsyncSeq
// =============================================================================

enum AsyncSeq {

    // MARK: EJ 1 — ⭐⭐ ¿Qué imprime?
    // Razona el output sin ejecutar el código.

    static func makeCounter() -> AsyncStream<Int> {
        AsyncStream { continuation in
            Task {
                for i in 1...3 {
                    continuation.yield(i)
                }
                continuation.finish()
            }
        }
    }

    static func ej1() async {
        var total = 0
        for await value in makeCounter() {
            total += value
        }
        print(total)
    }


    // MARK: EJ 2 — ⭐⭐⭐ Diferencia entre bytes y data
    // Explica cuándo usarías URLSession.shared.bytes(from:)
    // vs URLSession.shared.data(from:).
    // ¿Cuál es más eficiente para un fichero de 1GB?


    // MARK: EJ 3 — ⭐⭐⭐ Implementa un stream de búsqueda
    // Crea una función que reciba una AsyncSequence de strings (términos de búsqueda)
    // y devuelva una AsyncSequence de resultados, con debounce de 300ms.
    // (Conceptual — describe el approach sin implementar el debounce completo)


    // MARK: EJ 4 — ⭐⭐⭐ Cancelación y onTermination
    // ¿Qué pasa cuando cancelas la task que consume un AsyncStream?
    // ¿Cómo te aseguras de limpiar los recursos del producer?

    static func ej4() async {
        let stream = makeCancellableStream()

        let task = Task {
            for await value in stream {
                print(value)
            }
        }

        try? await Task.sleep(for: .milliseconds(350))
        task.cancel()
        // ¿Qué ocurre exactamente aquí?
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: implementa tu propio AsyncSequence
    // Implementa un AsyncSequence que emita los números de Fibonacci
    // uno a uno con un delay, y que respete la cancelación.

    struct FibonacciSequence: AsyncSequence {
        typealias Element = Int

        let delay: Duration
        let maxCount: Int

        struct AsyncIterator: AsyncIteratorProtocol {
            let delay: Duration
            let maxCount: Int
            var a = 0, b = 1, count = 0

            mutating func next() async -> Int? {
                guard count < maxCount, !Task.isCancelled else { return nil }
                try? await Task.sleep(for: delay)
                let result = a
                (a, b) = (b, a + b)
                count += 1
                return result
            }
        }

        func makeAsyncIterator() -> AsyncIterator {
            AsyncIterator(delay: delay, maxCount: maxCount)
        }
    }

    static func ej5() async {
        let fibs = FibonacciSequence(delay: .milliseconds(100), maxCount: 10)
        for await n in fibs {
            print(n)
        }
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Imprime 6 (1 + 2 + 3).
//        El stream emite 1, 2, 3 y termina. total acumula todos.
//
// EJ 2: data(from:) → carga TODO en memoria antes de devolver. OK para respuestas
//        pequeñas/medianas. Con 1GB: consume 1GB de RAM antes de poder procesar.
//        bytes(from:) → entrega bytes conforme llegan. Procesas mientras descargas.
//        Con 1GB: constante de memoria baja (solo el chunk actual en RAM).
//        Usa bytes para: ficheros grandes, streams en tiempo real, procesamiento incremental.
//        Usa data para: APIs JSON, respuestas pequeñas donde necesitas todo el dato.
//
// EJ 3: Approach con AsyncStream:
//        · Crear un AsyncStream<[SearchResult]>
//        · En el producer: for await term in searchTerms
//        · Guardar la última task de búsqueda, cancelarla si llega nuevo término (debounce)
//        · Task.sleep(300ms) antes de buscar — si se cancela, no busca
//        · continuation.yield(results) cuando la búsqueda termina
//
// EJ 4: Al cancelar la task consumidora:
//        · El for await termina (la task está cancelada → el bucle sale)
//        · AsyncStream detecta que no hay consumer → llama onTermination(.cancelled)
//        · onTermination puede limpiar recursos (cerrar conexión, detener sensor)
//        El recurso se limpia automáticamente gracias a onTermination — no necesitas
//        código extra en el consumer.
//
// EJ 5: FibonacciSequence ya está implementada arriba como ejemplo.
//        Puntos clave de la implementación:
//        · AsyncSequence requiere: typealias Element y makeAsyncIterator()
//        · AsyncIteratorProtocol requiere: func next() async -> Element?
//        · Devuelve nil para señalar el final del sequence
//        · Task.isCancelled respeta la cancelación de la task consumidora
