// =============================================================================
// MÓDULO 08 · Arquitectura — Clean Architecture y Repository Pattern
// =============================================================================
// Prerequisito: 01_MVVM.swift, 02_DependencyInjection.swift
// Nivel: Senior
// =============================================================================

import Foundation
import SwiftUI


// MARK: - ¿QUÉ ES CLEAN ARCHITECTURE EN iOS?
//
// Clean Architecture (Robert C. Martin) organiza el código en capas
// con una regla fundamental: las dependencias solo pueden apuntar hacia adentro.
//
//   ┌─────────────────────────────────────────────┐
//   │  Frameworks & Drivers (UI, Network, DB)     │  ← capa más externa
//   │  ┌───────────────────────────────────────┐  │
//   │  │  Interface Adapters (ViewModel, Repo) │  │
//   │  │  ┌─────────────────────────────────┐ │  │
//   │  │  │  Use Cases / Interactors        │ │  │
//   │  │  │  ┌───────────────────────────┐  │ │  │
//   │  │  │  │  Entities (Models)        │  │ │  │
//   │  │  │  └───────────────────────────┘  │ │  │
//   │  │  └─────────────────────────────────┘ │  │
//   │  └───────────────────────────────────────┘  │
//   └─────────────────────────────────────────────┘
//
// En iOS con SwiftUI, la traducción práctica:
//   Entities        → structs/clases del dominio (sin imports de frameworks)
//   Use Cases       → lógica de negocio orquestada (FetchProductsUseCase)
//   Repository      → abstracción sobre la fuente de datos (protocolo)
//   ViewModel       → adaptador entre Use Cases y SwiftUI
//   View            → UI pura (SwiftUI)
//
// CUÁNDO NO usarlo:
//   · Apps de 1-2 pantallas → MVVM básico es suficiente
//   · Prototipos / MVPs → el overhead no vale la pena
//   · Apps sin lógica de negocio compleja
//
// CUÁNDO SÍ usarlo:
//   · Apps con múltiples fuentes de datos (API + caché + BD local)
//   · Lógica de negocio que necesita testarse de forma aislada
//   · Equipos grandes donde la separación de responsabilidades es crítica


// MARK: - CONCEPTO 1: Entities — el corazón del dominio

// Las entities no tienen imports de frameworks externos.
// Solo Swift puro + Foundation cuando sea imprescindible.
// Un senior puede copiar estos structs a cualquier proyecto sin cambios.

struct Order: Identifiable, Equatable {
    let id: UUID
    var items: [OrderItem]
    var status: Status
    var createdAt: Date

    enum Status: String, Codable {
        case pending, processing, shipped, delivered, cancelled
    }

    // Lógica de negocio pura — sin frameworks, sin efectos secundarios
    var totalAmount: Double {
        items.reduce(0) { $0 + $1.subtotal }
    }

    var canBeCancelled: Bool {
        status == .pending || status == .processing
    }

    var isEmpty: Bool { items.isEmpty }
}

struct OrderItem: Identifiable, Equatable {
    let id: UUID
    let productName: String
    let quantity: Int
    let unitPrice: Double

    var subtotal: Double { Double(quantity) * unitPrice }
}


// MARK: - CONCEPTO 2: Repository Pattern

// El Repository es una abstracción sobre la fuente de datos.
// El ViewModel/UseCase no sabe si los datos vienen de la red, de CoreData,
// de UserDefaults o de un mock en memoria.

protocol OrderRepositoryProtocol: Sendable {
    func fetchOrders(for userID: UUID) async throws -> [Order]
    func fetchOrder(id: UUID) async throws -> Order
    func createOrder(_ order: Order) async throws -> Order
    func updateOrder(_ order: Order) async throws -> Order
    func cancelOrder(id: UUID) async throws
}

// Implementación real: combina red + caché local
final class OrderRepository: OrderRepositoryProtocol, Sendable {
    private let apiClient: APIOrderClient
    private let localCache: OrderLocalCache

    init(apiClient: APIOrderClient, localCache: OrderLocalCache) {
        self.apiClient = apiClient
        self.localCache = localCache
    }

    func fetchOrders(for userID: UUID) async throws -> [Order] {
        // Estrategia: devuelve caché inmediatamente, actualiza en background
        if let cached = try? await localCache.loadOrders(for: userID) {
            Task {
                let fresh = try await apiClient.getOrders(userID: userID)
                try await localCache.saveOrders(fresh, for: userID)
            }
            return cached
        }
        // Sin caché: esperar a la red
        let orders = try await apiClient.getOrders(userID: userID)
        try? await localCache.saveOrders(orders, for: userID)
        return orders
    }

    func fetchOrder(id: UUID) async throws -> Order {
        try await apiClient.getOrder(id: id)
    }

    func createOrder(_ order: Order) async throws -> Order {
        let created = try await apiClient.createOrder(order)
        try? await localCache.invalidate()
        return created
    }

    func updateOrder(_ order: Order) async throws -> Order {
        let updated = try await apiClient.updateOrder(order)
        return updated
    }

    func cancelOrder(id: UUID) async throws {
        try await apiClient.cancelOrder(id: id)
        try? await localCache.invalidate()
    }
}

// Stubs para compilar (implementaciones reales estarían en sus propios archivos)
final class APIOrderClient: Sendable {
    func getOrders(userID: UUID) async throws -> [Order] { [] }
    func getOrder(id: UUID) async throws -> Order { fatalError() }
    func createOrder(_ order: Order) async throws -> Order { order }
    func updateOrder(_ order: Order) async throws -> Order { order }
    func cancelOrder(id: UUID) async throws {}
}

actor OrderLocalCache {
    func loadOrders(for userID: UUID) async throws -> [Order]? { nil }
    func saveOrders(_ orders: [Order], for userID: UUID) async throws {}
    func invalidate() async throws {}
}


// MARK: - CONCEPTO 3: Use Cases — orquestar lógica de negocio

// Los Use Cases (también llamados Interactors) encapsulan un único
// caso de uso del negocio. Orquestan múltiples repositorios y servicios.
//
// Ventajas:
//   · Cada use case tiene una sola responsabilidad
//   · Son fácilmente testeables (solo necesitan mocks de sus dependencias)
//   · Se pueden reutilizar desde múltiples ViewModels
//   · El ViewModel queda limpio: solo delega en use cases

// Un use case por responsabilidad de negocio
struct FetchOrdersUseCase: Sendable {
    private let repository: any OrderRepositoryProtocol

    init(repository: any OrderRepositoryProtocol) {
        self.repository = repository
    }

    // Un solo método que ejecuta el caso de uso
    func execute(userID: UUID) async throws -> [Order] {
        let orders = try await repository.fetchOrders(for: userID)
        // Lógica de negocio adicional: ordenar por fecha descendente
        return orders.sorted { $0.createdAt > $1.createdAt }
    }
}

struct CancelOrderUseCase: Sendable {
    private let repository: any OrderRepositoryProtocol
    private let analytics: any AnalyticsServiceProtocol

    init(
        repository: any OrderRepositoryProtocol,
        analytics: any AnalyticsServiceProtocol
    ) {
        self.repository = repository
        self.analytics = analytics
    }

    func execute(order: Order) async throws {
        // Regla de negocio: solo se pueden cancelar ciertos estados
        guard order.canBeCancelled else {
            throw OrderError.cannotBeCancelled(status: order.status)
        }
        try await repository.cancelOrder(id: order.id)
        await analytics.track("order_cancelled", params: ["order_id": order.id.uuidString])
    }
}

enum OrderError: Error, LocalizedError {
    case cannotBeCancelled(status: Order.Status)

    var errorDescription: String? {
        switch self {
        case .cannotBeCancelled(let status):
            return "No se puede cancelar un pedido en estado '\(status.rawValue)'."
        }
    }
}

protocol AnalyticsServiceProtocol: Sendable {
    func track(_ event: String, params: [String: String]) async
}


// MARK: - CONCEPTO 4: ViewModel limpio que delega en Use Cases

// Con Use Cases, el ViewModel es muy delgado:
// solo coordina estado de UI y llama a los use cases correctos.

@Observable
@MainActor
final class OrderListViewModel {
    var orders: [Order] = []
    var isLoading = false
    var errorMessage: String?

    // Depende de use cases, no de repositorios directamente
    private let fetchOrders: FetchOrdersUseCase
    private let cancelOrder: CancelOrderUseCase

    init(fetchOrders: FetchOrdersUseCase, cancelOrder: CancelOrderUseCase) {
        self.fetchOrders = fetchOrders
        self.cancelOrder = cancelOrder
    }

    func loadOrders(userID: UUID) async {
        isLoading = true
        do {
            orders = try await fetchOrders.execute(userID: userID)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func cancelOrder(_ order: Order) async {
        do {
            try await cancelOrder.execute(order: order)
            orders.removeAll { $0.id == order.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}


// MARK: - CONCEPTO 5: Cuándo es overkill

// Clean Architecture añade capas de abstracción. Cada capa tiene un coste:
//   · Más archivos y protocolos
//   · Más indirección (difícil de trazar el flujo)
//   · Más boilerplate de inyección de dependencias
//
// Guía práctica:
//
//   1-2 pantallas, datos simples          → Struct + @State
//   App pequeña-media, lógica moderada    → MVVM (ViewModel + Repository)
//   App grande, lógica de negocio rica    → MVVM + Use Cases
//   App enterprise, múltiples equipos     → Clean Architecture completo
//
// La señal de que necesitas Use Cases:
//   · El ViewModel tiene más de ~150 líneas
//   · La misma lógica de negocio se repite en varios ViewModels
//   · Quieres testear la lógica sin instanciar ninguna View
//   · La lógica de negocio cambia independientemente de la UI


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum CleanArchExercises
// =============================================================================

enum CleanArchExercises {

    // MARK: EJ 1 — ⭐⭐ Identificar capas
    // Clasifica cada uno de estos elementos en su capa de Clean Architecture:
    //   a) struct User con propiedades id, name, email
    //   b) URLSession que hace peticiones a la API
    //   c) LoginViewModel con @Observable
    //   d) protocol UserRepositoryProtocol
    //   e) struct ValidateEmailUseCase
    //   f) LoginView con Form y botones
    //   g) struct UserRepository: UserRepositoryProtocol (implementación real)

    // Responde en comentario:
    //   a) ...
    //   b) ...
    //   c) ...
    //   d) ...
    //   e) ...
    //   f) ...
    //   g) ...


    // MARK: EJ 2 — ⭐⭐⭐ Extraer un Use Case
    // Este ViewModel hace demasiado. Extrae la lógica de validación y
    // cálculo de precio en un Use Case separado y testeable.

    @Observable @MainActor
    final class OverloadedCheckoutViewModel {
        var quantity = 1
        var couponCode = ""
        var finalPrice = 0.0
        private let basePrice = 99.99

        func applyDiscount() {
            // Lógica de negocio que debería estar en un Use Case:
            let discount: Double
            switch couponCode.uppercased() {
            case "SAVE10": discount = 0.10
            case "SAVE20": discount = 0.20
            case "VIP":    discount = 0.30
            default:       discount = 0.0
            }
            guard quantity >= 1, quantity <= 100 else {
                finalPrice = 0
                return
            }
            finalPrice = basePrice * Double(quantity) * (1 - discount)
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ Repository con múltiples fuentes
    // Implementa un FavoriteProductsRepository que:
    //   · Lee de UserDefaults (persistencia local, sin red)
    //   · Tiene método add(productID:), remove(productID:), isFavorite(productID:)
    //   · Es thread-safe (usa actor)

    protocol FavoriteProductsRepositoryProtocol: Sendable {
        func isFavorite(productID: UUID) async -> Bool
        func add(productID: UUID) async
        func remove(productID: UUID) async
    }

    // Tu implementación aquí


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: cuándo Clean Architecture mata la productividad
    // Tu equipo de 2 personas está construyendo una app de lista de tareas.
    // Un compañero propone: Entities + UseCases + Repositories + ViewModels + Views
    // para cada feature. ¿Estás de acuerdo? ¿Qué argumentarías?
    // ¿Qué arquitectura propondrías y por qué?

    // Responde en comentario

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   a) Entities   → struct User es un modelo de dominio puro
//   b) Frameworks → URLSession es infraestructura externa
//   c) Interface Adapters → ViewModel adapta Use Cases a SwiftUI
//   d) Interface Adapters → el protocol define la frontera entre capas
//   e) Use Cases  → ValidateEmailUseCase es lógica de negocio pura
//   f) Frameworks → LoginView es UI pura
//   g) Interface Adapters → implementación del repository (sabe de URLSession/BD)
//
// EJ 2:
//    struct ApplyDiscountUseCase {
//        func execute(basePrice: Double, quantity: Int, coupon: String) throws -> Double {
//            guard (1...100).contains(quantity) else { throw CheckoutError.invalidQuantity }
//            let discount: Double
//            switch coupon.uppercased() {
//            case "SAVE10": discount = 0.10
//            case "SAVE20": discount = 0.20
//            case "VIP":    discount = 0.30
//            default:       discount = 0.0
//            }
//            return basePrice * Double(quantity) * (1 - discount)
//        }
//    }
//    @Observable @MainActor final class CleanCheckoutViewModel {
//        var quantity = 1; var couponCode = ""; var finalPrice = 0.0
//        private let useCase = ApplyDiscountUseCase()
//        private let basePrice = 99.99
//        func applyDiscount() {
//            finalPrice = (try? useCase.execute(basePrice: basePrice,
//                                               quantity: quantity,
//                                               coupon: couponCode)) ?? 0
//        }
//    }
//
// EJ 3:
//    actor FavoriteProductsRepository: FavoriteProductsRepositoryProtocol {
//        private let key = "favorite_product_ids"
//        private var ids: Set<UUID>
//        init() {
//            let stored = UserDefaults.standard.stringArray(forKey: "favorite_product_ids") ?? []
//            ids = Set(stored.compactMap(UUID.init))
//        }
//        func isFavorite(productID: UUID) -> Bool { ids.contains(productID) }
//        func add(productID: UUID) {
//            ids.insert(productID)
//            persist()
//        }
//        func remove(productID: UUID) {
//            ids.remove(productID)
//            persist()
//        }
//        private func persist() {
//            UserDefaults.standard.set(ids.map(\.uuidString), forKey: key)
//        }
//    }
//
// EJ 4: Para una app de 2 personas con lógica simple, Clean Architecture completo
//    es overkill. El overhead burocrático supera los beneficios.
//    Propuesta: MVVM simple con Repository pattern.
//      · View → ViewModel → Repository (protocol)
//      · Repository tiene implementación real y mock para tests
//      · Sin Use Cases: el ViewModel puede tener la lógica directamente
//    Cuando crecer: si la lógica de un ViewModel supera ~150 líneas o
//    se repite en varios ViewModels, extraer Use Cases en ese momento.
//    Arquitectura evolutiva: empieza simple, añade capas cuando el dolor sea real.
