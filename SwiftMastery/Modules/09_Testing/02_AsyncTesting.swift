// =============================================================================
// MÓDULO 09 · Testing — Testear Código Async
// =============================================================================
// Prerequisito: 01_SwiftTesting.swift, 02_Concurrency/*
// Nivel: Senior
// =============================================================================

import Testing
import Foundation


// MARK: - ¿POR QUÉ EL TESTING ASYNC ES DIFERENTE?
//
// El código síncrono tiene un estado determinístico: A llama B, B retorna, A continúa.
// El código async puede:
//   · Suspenderse en puntos arbitrarios
//   · Recibir resultados en orden no determinístico
//   · Lanzar errores tras delays
//   · Emitir múltiples valores a lo largo del tiempo (AsyncSequence)
//
// Los retos de testear código async:
//   · ¿Cómo esperas a que un callback asíncrono se complete?
//   · ¿Cómo verificas que algo NO ocurre?
//   · ¿Cómo testeas código que emite valores durante tiempo?
//   · ¿Cómo evitas que un test cuelgue si el async nunca completa?


// MARK: - CONCEPTO 1: @Test async — lo básico ya funciona

// Swift Testing soporta async de forma nativa.
// Solo marca el test como async throws y usa await directamente.

// Código a testear:
actor Counter {
    private(set) var value = 0

    func increment() async {
        try? await Task.sleep(for: .milliseconds(10))
        value += 1
    }

    func reset() { value = 0 }
}

@Suite("Counter — async básico")
struct AsyncBasicTests {

    @Test("Incremento async actualiza el valor")
    func incrementUpdatesValue() async {
        let counter = Counter()
        await counter.increment()
        let value = await counter.value
        #expect(value == 1)
    }

    @Test("Múltiples incrementos en paralelo")
    func parallelIncrements() async {
        let counter = Counter()

        // Lanzar 5 incrementos en paralelo
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<5 {
                group.addTask { await counter.increment() }
            }
        }

        let value = await counter.value
        #expect(value == 5)
    }
}


// MARK: - CONCEPTO 2: Testear operaciones async que pueden fallar

// Mismo patrón que síncrono: throws + #expect(throws:)

enum FetchError: Error, Equatable {
    case notFound
    case unauthorized
}

actor DataStore {
    private var data: [String: String] = ["key1": "value1"]

    func fetch(key: String) async throws -> String {
        try await Task.sleep(for: .milliseconds(5))
        guard let value = data[key] else { throw FetchError.notFound }
        return value
    }

    func set(key: String, value: String) async {
        data[key] = value
    }
}

@Suite("DataStore — async con errores")
struct AsyncErrorTests {

    @Test("Fetch de clave existente retorna valor")
    func fetchExistingKey() async throws {
        let store = DataStore()
        let value = try await store.fetch(key: "key1")
        #expect(value == "value1")
    }

    @Test("Fetch de clave inexistente lanza notFound")
    func fetchMissingKeyThrows() async {
        let store = DataStore()
        await #expect(throws: FetchError.notFound) {
            try await store.fetch(key: "missing")
        }
    }

    @Test("Set y fetch inmediatamente después")
    func setThenFetch() async throws {
        let store = DataStore()
        await store.set(key: "newKey", value: "newValue")
        let value = try await store.fetch(key: "newKey")
        #expect(value == "newValue")
    }
}


// MARK: - CONCEPTO 3: Confirmation — testear callbacks y eventos

// A veces el código produce resultados vía closures o callbacks, no mediante retorno.
// withKnownIssue y confirmation() permiten verificar que algo ocurre (o no ocurre).

// Código a testear: un publisher de eventos
final class EventBus: @unchecked Sendable {
    private var handlers: [(String) -> Void] = []

    func subscribe(_ handler: @escaping (String) -> Void) {
        handlers.append(handler)
    }

    func publish(event: String) {
        handlers.forEach { $0(event) }
    }
}

@Suite("EventBus — confirmation")
struct ConfirmationTests {

    @Test("El subscriber recibe el evento publicado")
    func subscriberReceivesEvent() async {
        let bus = EventBus()
        var received: String?

        bus.subscribe { received = $0 }
        bus.publish(event: "user_logged_in")

        #expect(received == "user_logged_in")
    }

    @Test("Múltiples subscribers reciben el evento")
    func multipleSubscribersReceiveEvent() async {
        let bus = EventBus()
        var count = 0

        bus.subscribe { _ in count += 1 }
        bus.subscribe { _ in count += 1 }
        bus.subscribe { _ in count += 1 }

        bus.publish(event: "test")
        #expect(count == 3)
    }

    // confirmation() — para código REALMENTE asíncrono con callbacks
    // Permite especificar cuántas veces debe ser confirmado
    @Test("Notificación asíncrona llega exactamente una vez")
    func asyncNotificationArrivesOnce() async {
        let bus = EventBus()

        await confirmation("evento recibido", expectedCount: 1) { confirm in
            bus.subscribe { _ in confirm() }
            bus.publish(event: "ping")
        }
    }
}


// MARK: - CONCEPTO 4: Timeout en tests async

// Un test async que nunca completa cuelga toda la suite.
// Swift Testing tiene el trait .timeLimit para forzar un timeout.

@Suite("Tests con timeout")
struct TimeoutTests {

    // Este test falla si tarda más de 1 segundo
    @Test("Operación rápida completa en tiempo", .timeLimit(.minutes(1)))
    func fastOperationCompletesInTime() async {
        let counter = Counter()
        await counter.increment()
        let value = await counter.value
        #expect(value == 1)
    }

    // Para testear que un timeout real ocurre, testea la lógica de tu código
    // en lugar de hacer que el test mismo sea lento
}


// MARK: - CONCEPTO 5: Testear @Observable ViewModels

// Los ViewModels con @Observable son actores de facto por @MainActor.
// Para testearlos, ejecuta el test en @MainActor.

@Observable
@MainActor
final class LoginViewModel2 {
    var email = ""
    var password = ""
    var isLoading = false
    var loginSucceeded = false
    var errorMessage: String?

    var isLoginEnabled: Bool { !email.isEmpty && !password.isEmpty }

    private let authService: any AuthService2Protocol

    init(authService: any AuthService2Protocol) {
        self.authService = authService
    }

    func login() async {
        isLoading = true
        errorMessage = nil
        do {
            try await authService.signIn(email: email, password: password)
            loginSucceeded = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

protocol AuthService2Protocol: Sendable {
    func signIn(email: String, password: String) async throws
}

// Mock para tests — sin red real
struct MockAuthService: AuthService2Protocol {
    var shouldSucceed: Bool

    func signIn(email: String, password: String) async throws {
        try await Task.sleep(for: .milliseconds(10))
        if !shouldSucceed { throw URLError(.userAuthenticationRequired) }
    }
}

@Suite("LoginViewModel — async con @MainActor")
@MainActor   // toda la suite corre en @MainActor
struct LoginViewModelTests {

    @Test("isLoginEnabled cuando ambos campos tienen valor")
    func loginEnabledWithBothFields() {
        let vm = LoginViewModel2(authService: MockAuthService(shouldSucceed: true))
        #expect(!vm.isLoginEnabled)

        vm.email = "test@example.com"
        #expect(!vm.isLoginEnabled)  // password aún vacío

        vm.password = "123456"
        #expect(vm.isLoginEnabled)
    }

    @Test("Login exitoso actualiza loginSucceeded")
    func successfulLoginSetsFlag() async {
        let vm = LoginViewModel2(authService: MockAuthService(shouldSucceed: true))
        vm.email = "user@example.com"
        vm.password = "password"

        await vm.login()

        #expect(vm.loginSucceeded)
        #expect(vm.errorMessage == nil)
        #expect(!vm.isLoading)
    }

    @Test("Login fallido muestra errorMessage")
    func failedLoginSetsErrorMessage() async {
        let vm = LoginViewModel2(authService: MockAuthService(shouldSucceed: false))
        vm.email = "user@example.com"
        vm.password = "wrong"

        await vm.login()

        #expect(!vm.loginSucceeded)
        #expect(vm.errorMessage != nil)
        #expect(!vm.isLoading)
    }
}


// MARK: - CONCEPTO 6: Testear AsyncSequence

// AsyncSequence es complicada de testear porque emite valores a lo largo del tiempo.
// Estrategia: colectar todos los valores en un array y verificar el resultado.

struct NumberSequence: AsyncSequence {
    typealias Element = Int
    let numbers: [Int]

    struct AsyncIterator: AsyncIteratorProtocol {
        var iterator: IndexingIterator<[Int]>
        mutating func next() async -> Int? {
            try? await Task.sleep(for: .milliseconds(1))
            return iterator.next()
        }
    }

    func makeAsyncIterator() -> AsyncIterator {
        AsyncIterator(iterator: numbers.makeIterator())
    }
}

@Suite("AsyncSequence testing")
struct AsyncSequenceTests {

    @Test("Recolectar todos los valores de AsyncSequence")
    func collectAllValues() async throws {
        let sequence = NumberSequence(numbers: [1, 2, 3, 4, 5])

        var collected: [Int] = []
        for await number in sequence {
            collected.append(number)
        }

        #expect(collected == [1, 2, 3, 4, 5])
    }

    @Test("Cancelar iteración a mitad")
    func cancelMidIteration() async {
        let sequence = NumberSequence(numbers: Array(1...100))
        var collected: [Int] = []

        for await number in sequence {
            collected.append(number)
            if number >= 3 { break }
        }

        #expect(collected == [1, 2, 3])
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// =============================================================================

// MARK: EJ 1 — ⭐⭐ Test async básico
// Implementa un test para este actor. Verifica los tres métodos.

actor MessageQueue {
    private var messages: [String] = []

    func enqueue(_ message: String) async {
        try? await Task.sleep(for: .milliseconds(5))
        messages.append(message)
    }

    func dequeue() async -> String? {
        try? await Task.sleep(for: .milliseconds(5))
        return messages.isEmpty ? nil : messages.removeFirst()
    }

    var count: Int { messages.count }
}

// Escribe @Suite("MessageQueue") con tests para:
//   · Queue vacía tiene count 0
//   · Enqueue incrementa count
//   · Dequeue devuelve el primer mensaje (FIFO)
//   · Dequeue en queue vacía devuelve nil


// MARK: EJ 2 — ⭐⭐⭐ Mock que simula delay y fallo
// Dado este protocolo, escribe un MockWeatherService y tests para WeatherViewModel.

protocol WeatherServiceProtocol: Sendable {
    func fetchTemperature(city: String) async throws -> Double
}

@Observable @MainActor
final class WeatherViewModel {
    var temperature: Double?
    var isLoading = false
    var errorMessage: String?
    private let service: any WeatherServiceProtocol

    init(service: any WeatherServiceProtocol) { self.service = service }

    func load(city: String) async {
        isLoading = true
        do {
            temperature = try await service.fetchTemperature(city: city)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

// Escribe MockWeatherService y @Suite con al menos 3 tests.


// MARK: EJ 3 — ⭐⭐⭐ ¿isLoading es true durante la operación?
// Una de las preguntas más comunes: ¿cómo verificas que isLoading es true
// DURANTE la llamada async y false DESPUÉS?
// Pista: necesitas un mock que suspenda hasta que le digas que continúe.
// Implementa ControlledMockService que puedas "pausar" y "reanudar" en el test.

// Tu implementación aquí


// MARK: EJ 4 — ⭐⭐⭐⭐ Senior: test de race condition
// Tienes este código que parece thread-safe pero tiene un bug de concurrencia:

final class UnsafeCounter: @unchecked Sendable {
    private var value = 0
    func increment() { value += 1 }
    var current: Int { value }
}

// ¿Cómo escribirías un test que demuestre el problema?
// ¿Cómo lo corregirías?


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//    @Suite("MessageQueue") struct MessageQueueTests {
//        @Test func emptyQueueHasZeroCount() async {
//            let q = MessageQueue()
//            #expect(await q.count == 0)
//        }
//        @Test func enqueueIncreasesCount() async {
//            let q = MessageQueue()
//            await q.enqueue("hello")
//            #expect(await q.count == 1)
//        }
//        @Test func dequeueReturnsFIFO() async {
//            let q = MessageQueue()
//            await q.enqueue("first"); await q.enqueue("second")
//            let msg = await q.dequeue()
//            #expect(msg == "first")
//        }
//        @Test func dequeueEmptyReturnsNil() async {
//            let q = MessageQueue()
//            let msg = await q.dequeue()
//            #expect(msg == nil)
//        }
//    }
//
// EJ 2:
//    struct MockWeatherService: WeatherServiceProtocol {
//        var result: Result<Double, Error>
//        func fetchTemperature(city: String) async throws -> Double {
//            try await Task.sleep(for: .milliseconds(10))
//            return try result.get()
//        }
//    }
//    @Suite("WeatherViewModel") @MainActor struct WeatherViewModelTests {
//        @Test func loadSetsTemperature() async {
//            let vm = WeatherViewModel(service: MockWeatherService(result: .success(22.5)))
//            await vm.load(city: "Madrid")
//            #expect(vm.temperature == 22.5)
//            #expect(vm.errorMessage == nil)
//        }
//        @Test func loadFailureSetsErrorMessage() async {
//            let vm = WeatherViewModel(service: MockWeatherService(result: .failure(URLError(.notConnectedToInternet))))
//            await vm.load(city: "Madrid")
//            #expect(vm.temperature == nil)
//            #expect(vm.errorMessage != nil)
//        }
//        @Test func isLoadingFalseAfterCompletion() async {
//            let vm = WeatherViewModel(service: MockWeatherService(result: .success(20.0)))
//            await vm.load(city: "Madrid")
//            #expect(!vm.isLoading)
//        }
//    }
//
// EJ 3: Patrón "controllable mock" con AsyncStream o CheckedContinuation:
//    actor ControlledService: WeatherServiceProtocol {
//        private var continuation: CheckedContinuation<Double, Error>?
//        func fetchTemperature(city: String) async throws -> Double {
//            try await withCheckedThrowingContinuation { cont in
//                continuation = cont  // guarda la continuación
//            }
//        }
//        func resume(with result: Result<Double, Error>) {
//            switch result {
//            case .success(let v): continuation?.resume(returning: v)
//            case .failure(let e): continuation?.resume(throwing: e)
//            }
//            continuation = nil
//        }
//    }
//    // En el test:
//    let mock = ControlledService()
//    let vm = WeatherViewModel(service: mock)
//    let loadTask = Task { @MainActor in await vm.load(city: "Madrid") }
//    // Aquí vm.isLoading debería ser true — pero necesitas un punto de observación
//    await mock.resume(with: .success(25.0))
//    await loadTask.value
//    // Ahora vm.isLoading es false
//
// EJ 4: UnsafeCounter.increment() hace read-modify-write de value sin sincronización.
//    Con 1000 tasks concurrentes, el valor final puede ser < 1000 (lost updates).
//    Test que demuestra el bug:
//    @Test func raceConditionDetected() async {
//        let counter = UnsafeCounter()
//        await withTaskGroup(of: Void.self) { group in
//            for _ in 0..<1000 { group.addTask { counter.increment() } }
//        }
//        // En modo debug puede dar 1000, en release con optimizaciones puede fallar
//        // Swift 6 detectaría esto como error de concurrencia en compile time
//        print(counter.current)  // probablemente < 1000
//    }
//    Corrección: usar actor o Atomic<Int> del framework Synchronization.
