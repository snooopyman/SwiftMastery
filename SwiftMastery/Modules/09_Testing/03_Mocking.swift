// =============================================================================
// MÓDULO 09 · Testing — Mocking sin Frameworks
// =============================================================================
// Prerequisito: 01_SwiftTesting.swift, 08_Architecture/02_DependencyInjection.swift
// Nivel: Senior
// =============================================================================

import Testing
import Foundation


// MARK: - ¿QUÉ ES UN MOCK Y POR QUÉ SIN FRAMEWORKS?
//
// Un mock es una implementación falsa de una dependencia que:
//   · Controla qué valores devuelve (stub)
//   · Registra si fue llamado y con qué parámetros (spy)
//   · Verifica que se llamó correctamente (mock estricto)
//
// ¿Por qué sin frameworks (Mockito, OCMock, etc.)?
//   · Swift tiene generics y protocolos — los mocks son triviales de escribir
//   · No necesitas magia de runtime ni reflection
//   · El código es explícito y type-safe — el compilador te protege
//   · Cero dependencias externas en el target de tests
//
// Tres técnicas nativas de Swift:
//   1. Protocol mock  → implementación alternativa del protocol
//   2. Closure mock   → inyectar comportamiento como closure
//   3. Spy            → registrar llamadas para verificarlas después


// MARK: - CONCEPTO 1: Protocol Mock — la técnica más común

// El patrón fundamental: defines un protocolo para la dependencia,
// implementas la versión real y una versión mock para tests.

protocol EmailServiceProtocol: Sendable {
    func send(to: String, subject: String, body: String) async throws
}

// Implementación real (producción)
struct EmailService: EmailServiceProtocol {
    func send(to: String, subject: String, body: String) async throws {
        // Llamaría a SendGrid, SES, etc.
    }
}

// Mock configurable — controla el comportamiento en tests
final class MockEmailService: EmailServiceProtocol, @unchecked Sendable {
    // Configura si debe fallar
    var shouldThrow: Error?

    // Spy: registra todas las llamadas
    var sentEmails: [(to: String, subject: String, body: String)] = []
    var sendCallCount = 0

    func send(to: String, subject: String, body: String) async throws {
        sendCallCount += 1
        sentEmails.append((to: to, subject: subject, body: body))

        if let error = shouldThrow { throw error }
    }

    // Helper para tests — ¿se envió un email a esta dirección?
    func wasSentTo(_ address: String) -> Bool {
        sentEmails.contains { $0.to == address }
    }
}

// ViewModel que usa EmailService
@Observable @MainActor
final class RegistrationViewModel {
    var email = ""
    var didSendConfirmation = false
    var errorMessage: String?

    private let emailService: any EmailServiceProtocol

    init(emailService: any EmailServiceProtocol) {
        self.emailService = emailService
    }

    func register() async {
        do {
            try await emailService.send(
                to: email,
                subject: "Confirma tu cuenta",
                body: "Bienvenido a la app"
            )
            didSendConfirmation = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

@Suite("RegistrationViewModel — protocol mock")
@MainActor
struct RegistrationTests {

    @Test("Registro exitoso envía email de confirmación")
    func successfulRegistrationSendsEmail() async {
        let mockEmail = MockEmailService()
        let vm = RegistrationViewModel(emailService: mockEmail)
        vm.email = "user@example.com"

        await vm.register()

        // Verificar comportamiento (mock como spy)
        #expect(mockEmail.sendCallCount == 1)
        #expect(mockEmail.wasSentTo("user@example.com"))
        #expect(vm.didSendConfirmation)
        #expect(vm.errorMessage == nil)
    }

    @Test("Error al enviar email muestra mensaje de error")
    func emailFailureShowsError() async {
        let mockEmail = MockEmailService()
        mockEmail.shouldThrow = URLError(.notConnectedToInternet)

        let vm = RegistrationViewModel(emailService: mockEmail)
        vm.email = "user@example.com"

        await vm.register()

        #expect(!vm.didSendConfirmation)
        #expect(vm.errorMessage != nil)
    }

    @Test("No se envían emails duplicados en registro")
    func noDuplicateEmails() async {
        let mockEmail = MockEmailService()
        let vm = RegistrationViewModel(emailService: mockEmail)
        vm.email = "user@example.com"

        await vm.register()

        // Solo debe enviarse una vez
        #expect(mockEmail.sendCallCount == 1)
    }
}


// MARK: - CONCEPTO 2: Closure Mock — más flexible para casos simples

// En lugar de un protocolo, la dependencia es una closure.
// Ventaja: no necesitas definir un protocolo para dependencias simples.
// Desventaja: pierdes type safety completo y es más verboso para múltiples métodos.

struct NotificationSender {
    // La dependencia es una closure — más fácil de mockear en tests
    var send: (String, String) async throws -> Void

    static let production: Self = .init { title, body in
        // Enviar notificación real...
        print("Sending: \(title) - \(body)")
    }
}

@Observable @MainActor
final class AlertViewModel {
    var alertSent = false
    private let sender: NotificationSender

    init(sender: NotificationSender) { self.sender = sender }

    func sendAlert(title: String) async {
        try? await sender.send(title, "Alerta del sistema")
        alertSent = true
    }
}

@Suite("AlertViewModel — closure mock")
@MainActor
struct AlertTests {

    @Test("sendAlert marca alertSent como true")
    func sendAlertSetsFlagTrue() async {
        var capturedTitle: String?

        // El mock es una closure inline — sin clase extra
        let sender = NotificationSender { title, _ in
            capturedTitle = title
        }

        let vm = AlertViewModel(sender: sender)
        await vm.sendAlert(title: "Peligro")

        #expect(vm.alertSent)
        #expect(capturedTitle == "Peligro")
    }
}


// MARK: - CONCEPTO 3: Spy — verificar llamadas sin alterar comportamiento

// Un spy es un wrapper sobre la implementación real que registra las llamadas.
// Útil cuando quieres el comportamiento real pero también verificar que se llamó.

final class SpyAnalytics: AnalyticsProtocol2, @unchecked Sendable {
    // Delegamos en la implementación real (si la tenemos) o hacemos nada
    private let real: (any AnalyticsProtocol2)?

    // Registro de todas las llamadas
    private(set) var trackedEvents: [(name: String, params: [String: String])] = []

    init(real: (any AnalyticsProtocol2)? = nil) {
        self.real = real
    }

    func track(event: String, params: [String: String]) {
        trackedEvents.append((name: event, params: params))
        real?.track(event: event, params: params)
    }

    // Helpers de verificación
    func wasTracked(_ event: String) -> Bool {
        trackedEvents.contains { $0.name == event }
    }

    func params(for event: String) -> [String: String]? {
        trackedEvents.first { $0.name == event }?.params
    }
}

protocol AnalyticsProtocol2: Sendable {
    func track(event: String, params: [String: String])
}

@Suite("Analytics spy")
struct SpyTests {

    @Test("Checkout trackea evento de compra con precio correcto")
    func checkoutTracksEvent() async {
        let spy = SpyAnalytics()
        // Usar spy en lugar de mock real
        spy.track(event: "purchase", params: ["amount": "99.99", "currency": "EUR"])

        #expect(spy.wasTracked("purchase"))
        #expect(spy.params(for: "purchase")?["amount"] == "99.99")
    }
}


// MARK: - CONCEPTO 4: Stub vs Mock vs Spy — diferencias conceptuales

// Terminología que preguntan en entrevistas:
//
// STUB:  devuelve valores fijos. Solo controla el output.
//        "Si preguntas la temperatura, siempre respondo 22 grados."
//        Ejemplo: MockWeatherService { return 22.0 }
//
// MOCK:  verifica que fue llamado correctamente. Controla output Y verifica input.
//        "Quiero verificar que se llamó send() exactamente una vez con este email."
//        Ejemplo: MockEmailService con sendCallCount y wasSentTo()
//
// SPY:   wrapper sobre la implementación real que registra llamadas.
//        "Deja que el código real haga su trabajo, pero dime si fue llamado."
//        Ejemplo: SpyAnalytics que delega en la implementación real
//
// FAKE:  implementación real pero simplificada para tests.
//        "En lugar de Redis, usa un Dictionary en memoria."
//        Ejemplo: InMemoryCache en lugar de URLCache

// Fake — implementación real simplificada
actor InMemoryCache {
    private var storage: [String: Data] = [:]

    func get(key: String) -> Data? { storage[key] }
    func set(key: String, value: Data) { storage[key] = value }
    func clear() { storage.removeAll() }
}


// MARK: - CONCEPTO 5: Result-based mock — controlar flujos complejos

// Para mocks que necesitan comportamientos distintos en llamadas sucesivas:

final class SequencedMock: EmailServiceProtocol, @unchecked Sendable {
    // Cola de resultados — cada llamada consume el siguiente
    private var results: [Result<Void, Error>]

    init(results: [Result<Void, Error>]) {
        self.results = results
    }

    func send(to: String, subject: String, body: String) async throws {
        guard !results.isEmpty else {
            throw URLError(.unknown)  // sin más resultados configurados
        }
        let result = results.removeFirst()
        switch result {
        case .success: return
        case .failure(let error): throw error
        }
    }
}

@Suite("SequencedMock — flujos complejos")
@MainActor
struct SequencedMockTests {

    @Test("Primer intento falla, segundo tiene éxito (retry)")
    func retrySucceedsOnSecondAttempt() async {
        let mock = SequencedMock(results: [
            .failure(URLError(.notConnectedToInternet)),  // primer intento falla
            .success(())                                   // segundo tiene éxito
        ])

        let vm = RegistrationViewModel(emailService: mock)
        vm.email = "user@example.com"

        // Primer intento
        await vm.register()
        #expect(!vm.didSendConfirmation)

        // Segundo intento (simulando retry del usuario)
        await vm.register()
        #expect(vm.didSendConfirmation)
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// =============================================================================

// MARK: EJ 1 — ⭐⭐ Protocol mock básico
// Implementa un mock para este servicio de pagos y escribe tests para PaymentViewModel.

protocol PaymentServiceProtocol: Sendable {
    func charge(amount: Double, cardToken: String) async throws -> String  // → transactionID
}

@Observable @MainActor
final class PaymentViewModel {
    var transactionID: String?
    var isProcessing = false
    var errorMessage: String?
    private let paymentService: any PaymentServiceProtocol

    init(paymentService: any PaymentServiceProtocol) { self.paymentService = paymentService }

    func pay(amount: Double, cardToken: String) async {
        isProcessing = true
        do {
            transactionID = try await paymentService.charge(amount: amount, cardToken: cardToken)
        } catch {
            errorMessage = error.localizedDescription
        }
        isProcessing = false
    }
}

// Tu MockPaymentService y @Suite aquí


// MARK: EJ 2 — ⭐⭐⭐ Spy para verificar parámetros
// Implementa un spy para AnalyticsProtocol2 que verifique:
//   · El evento "payment_completed" se trackea con amount correcto
//   · El evento "payment_failed" se trackea cuando hay error
// Escribe los tests usando el PaymentViewModel de EJ1.


// MARK: EJ 3 — ⭐⭐⭐ Stub vs Mock: cuándo usar cuál
// Para cada escenario, decide si usarías stub, mock, spy o fake:
//   a) Verificar que el ViewModel llama al repository cuando el usuario pulsa "Guardar"
//   b) Controlar la temperatura que devuelve el WeatherService (para no depender de red)
//   c) Verificar que analytics recibe los parámetros correctos, sin alterar el flujo
//   d) Testear un ViewModel que usa URLCache (caché real en disco)
//   e) Testear código de retry que necesita fallar las dos primeras veces y luego tener éxito

// Responde en comentario


// MARK: EJ 4 — ⭐⭐⭐⭐ Senior: mock de actor
// Este actor tiene un método async. Implementa un mock que sea también un actor
// para evitar data races en los tests concurrentes.

protocol UserCacheProtocol: Sendable {
    func cachedUser(id: UUID) async -> UserData?
    func store(user: UserData) async
}

struct UserData: Equatable { let id: UUID; let name: String }

// Tu MockUserCache (actor) aquí


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//    final class MockPaymentService: PaymentServiceProtocol, @unchecked Sendable {
//        var result: Result<String, Error> = .success("txn_123")
//        var chargeCallCount = 0
//        var lastChargedAmount: Double?
//        func charge(amount: Double, cardToken: String) async throws -> String {
//            chargeCallCount += 1; lastChargedAmount = amount
//            return try result.get()
//        }
//    }
//    @Suite("PaymentViewModel") @MainActor struct PaymentViewModelTests {
//        @Test func successfulPaymentSetsTransactionID() async {
//            let mock = MockPaymentService()
//            let vm = PaymentViewModel(paymentService: mock)
//            await vm.pay(amount: 99.99, cardToken: "tok_test")
//            #expect(vm.transactionID == "txn_123")
//            #expect(vm.errorMessage == nil)
//            #expect(!vm.isProcessing)
//        }
//        @Test func failedPaymentSetsErrorMessage() async {
//            let mock = MockPaymentService()
//            mock.result = .failure(URLError(.badServerResponse))
//            let vm = PaymentViewModel(paymentService: mock)
//            await vm.pay(amount: 99.99, cardToken: "tok_bad")
//            #expect(vm.transactionID == nil)
//            #expect(vm.errorMessage != nil)
//        }
//    }
//
// EJ 3:
//   a) Mock → quieres verificar que el método fue llamado (comportamiento)
//   b) Stub → solo controlas el valor de retorno, no te importa si fue llamado
//   c) Spy → verificar parámetros sin alterar el comportamiento real
//   d) Fake → usar InMemoryURLCache en lugar del sistema de disco real
//   e) Sequenced mock (variante de mock) → resultados predefinidos por llamada
//
// EJ 4:
//    actor MockUserCache: UserCacheProtocol {
//        private var storage: [UUID: UserData] = [:]
//        private(set) var storeCallCount = 0
//        func cachedUser(id: UUID) async -> UserData? { storage[id] }
//        func store(user: UserData) async {
//            storeCallCount += 1
//            storage[user.id] = user
//        }
//    }
//    // Usar actor garantiza que el mock es thread-safe si múltiples tasks
//    // acceden a él concurrentemente durante el test.
//    // @unchecked Sendable en una clase normal NO es seguro para tests concurrentes.
