// =============================================================================
// MÓDULO 08 · Arquitectura — MVVM Moderno con @Observable
// =============================================================================
// Prerequisito: 03_ProtocolsGenerics, 04_SwiftUI/03_Observable.swift
// Nivel: Senior
// =============================================================================

import Foundation
import SwiftUI


// MARK: - ¿QUÉ ES MVVM Y POR QUÉ IMPORTA?
//
// MVVM (Model-View-ViewModel) separa:
//   · Model      → datos puros, reglas de negocio, sin imports de SwiftUI
//   · ViewModel  → estado de UI derivado del modelo, acciones del usuario
//   · View       → solo layout y bindings, cero lógica de negocio
//
// Por qué es la arquitectura dominante en SwiftUI:
//   · SwiftUI actualiza la View automáticamente cuando cambia el ViewModel
//   · El ViewModel es testeable sin instanciar ninguna View
//   · La View es un detalle de implementación — el ViewModel no sabe de ella
//
// Con @Observable (iOS 17+) el ViewModel es más simple:
//   · No necesitas @Published en cada propiedad
//   · SwiftUI solo re-renderiza las Views que leen propiedades que cambiaron
//   · Mejor rendimiento y menos boilerplate que ObservableObject


// MARK: - CONCEPTO 1: Las tres capas bien separadas

// ── LAYER 1: MODEL ────────────────────────────────────────────────────────────
// El modelo no sabe que existe una UI. Solo datos y reglas de negocio.
// Es un struct (valor) o una clase si necesitas identidad/referencia compartida.

struct Product: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var price: Double
    var stock: Int

    // Lógica de negocio en el modelo — no en el ViewModel
    var isAvailable: Bool { stock > 0 }
    var formattedPrice: String { price.formatted(.currency(code: "EUR")) }
}

// ── LAYER 2: VIEWMODEL ────────────────────────────────────────────────────────
// @Observable hace que SwiftUI observe los cambios automáticamente.
// @MainActor garantiza que todos los cambios ocurren en el main thread (seguro para UI).

@Observable
@MainActor
final class ProductListViewModel {
    // Estado observable — SwiftUI re-renderiza solo lo que cambia
    var products: [Product] = []
    var isLoading = false
    var errorMessage: String?
    var searchText = ""

    // Estado derivado — calculado, no almacenado
    var filteredProducts: [Product] {
        guard !searchText.isEmpty else { return products }
        return products.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    // Dependencia inyectada — nunca URLSession directamente en el ViewModel
    private let repository: any ProductRepositoryProtocol

    init(repository: any ProductRepositoryProtocol) {
        self.repository = repository
    }

    // Acción del usuario → ViewModel → Repository → actualiza estado
    func loadProducts() async {
        isLoading = true
        errorMessage = nil

        do {
            products = try await repository.fetchAll()
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    func deleteProduct(_ product: Product) async {
        do {
            try await repository.delete(id: product.id)
            products.removeAll { $0.id == product.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// ── LAYER 3: VIEW ─────────────────────────────────────────────────────────────
// La View solo hace layout y lee del ViewModel. Cero lógica aquí.

struct ProductListView: View {
    @State private var viewModel = ProductListViewModel(
        repository: ProductRepository()
    )

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading {
                    ProgressView()
                } else {
                    List(viewModel.filteredProducts) { product in
                        ProductRow(product: product)
                    }
                    .searchable(text: $viewModel.searchText)
                }
            }
            .navigationTitle("Productos")
            .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
                Button("OK") { viewModel.errorMessage = nil }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
        .task {
            await viewModel.loadProducts()
        }
    }
}

struct ProductRow: View {
    let product: Product

    var body: some View {
        VStack(alignment: .leading) {
            Text(product.name)
            Text(product.formattedPrice).foregroundStyle(.secondary)
        }
    }
}


// MARK: - CONCEPTO 2: Protocol para el Repository (testeable)

// El ViewModel depende de un protocolo, no de una implementación concreta.
// Esto permite sustituir la implementación real por un mock en tests.

protocol ProductRepositoryProtocol: Sendable {
    func fetchAll() async throws -> [Product]
    func delete(id: UUID) async throws
}

// Implementación real — conoce URLSession, SwiftData, etc.
struct ProductRepository: ProductRepositoryProtocol {
    func fetchAll() async throws -> [Product] {
        // Llamada real a la API o base de datos
        try await Task.sleep(for: .milliseconds(300))  // simulación
        return [
            Product(id: UUID(), name: "iPhone 16", price: 999, stock: 5),
            Product(id: UUID(), name: "iPad Pro", price: 1299, stock: 0)
        ]
    }

    func delete(id: UUID) async throws {
        try await Task.sleep(for: .milliseconds(100))
    }
}


// MARK: - CONCEPTO 3: ViewModel por pantalla, no global

// Anti-patrón frecuente: un único ViewModel gigante para toda la app.
// Cada pantalla tiene su ViewModel propio, ligado al ciclo de vida de la View.
//
// @State private var viewModel = SomeViewModel()
// → El ViewModel vive mientras la View está en la navegación.
// → Al hacer pop, el ViewModel se destruye y libera recursos.
//
// Cuándo usar un ViewModel compartido (@Environment):
// → Datos que múltiples pantallas necesitan: carrito, sesión de usuario, etc.

@Observable
@MainActor
final class CartViewModel {
    var items: [Product] = []

    var totalPrice: Double {
        items.reduce(0) { $0 + $1.price }
    }

    func add(_ product: Product) {
        items.append(product)
    }
}

// Inyectado via @Environment para que cualquier View descendiente lo lea:
struct ShopApp: App {
    @State private var cart = CartViewModel()

    var body: some Scene {
        WindowGroup {
            ProductListView()
                .environment(cart)
        }
    }
}


// MARK: - CONCEPTO 4: Separar estado de UI de estado de negocio

// Error común: mezclar estado de UI (isLoading, showingSheet) con
// estado de negocio (usuario autenticado, carrito) en el mismo objeto.

// ❌ Mezclado — difícil de testear y razonar
@Observable
@MainActor
final class BadViewModel {
    var user: User?
    var isLoading = false        // estado de UI
    var showingProfile = false   // estado de UI
    var cart: [Product] = []     // estado de negocio
}

struct User: Sendable { let id: UUID; let name: String }

// ✅ Separado — el estado de negocio es testeable, el de UI es local
@Observable
@MainActor
final class GoodViewModel {
    // Solo estado de negocio
    var user: User?
    var cart: [Product] = []
}

struct ProfileView: View {
    var viewModel: GoodViewModel
    @State private var showingSheet = false   // estado de UI — local a la View

    var body: some View {
        Button("Perfil") { showingSheet = true }
            .sheet(isPresented: $showingSheet) {
                Text(viewModel.user?.name ?? "")
            }
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum MVVMExercises
// =============================================================================

enum MVVMExercises {

    // MARK: EJ 1 — ⭐⭐ Identificar capas
    // En el siguiente código, ¿qué está mal desde el punto de vista MVVM?
    // Lista todos los problemas que encuentres.

    @Observable @MainActor
    final class BrokenViewModel {
        var titleColor: Color = .black           // problema?
        var products: [Product] = []
        var urlSession = URLSession.shared        // problema?

        func formatPrice(_ p: Double) -> String {
            p.formatted(.currency(code: "EUR"))  // problema?
        }

        func onTapDelete(_ id: UUID) async {
            // Accede directamente a URLSession sin Repository
            let url = URL(string: "https://api.example.com/products/\(id)")!
            var req = URLRequest(url: url)
            req.httpMethod = "DELETE"
            _ = try? await urlSession.data(for: req)
            products.removeAll { $0.id == id }
        }
    }


    // MARK: EJ 2 — ⭐⭐⭐ Implementar ViewModel completo
    // Implementa LoginViewModel con:
    //   · email: String, password: String (inputs del formulario)
    //   · isLoading: Bool, errorMessage: String?
    //   · isLoginEnabled: Bool (calculado: ambos campos no vacíos)
    //   · func login() async — llama al repository, lanza errores correctamente

    protocol AuthRepositoryProtocol: Sendable {
        func login(email: String, password: String) async throws -> User
    }

    // Tu implementación aquí:
    // @Observable @MainActor final class LoginViewModel { ... }


    // MARK: EJ 3 — ⭐⭐⭐ ¿Dónde va esta lógica?
    // Para cada pieza de lógica, decide si va en Model, ViewModel o View:
    //   a) Formatear un precio a String con símbolo de moneda
    //   b) Decidir si mostrar un banner de "Oferta" (descuento > 20%)
    //   c) Animar la aparición de una tarjeta de producto
    //   d) Validar que el email tiene formato correcto antes de enviar
    //   e) Calcular el precio total del carrito
    //   f) Decidir qué color tiene el texto del precio (rojo si hay descuento)

    // Responde en comentario:
    //   a) Model — formattedPrice es lógica del dominio
    //   b) ...
    //   c) ...
    //   d) ...
    //   e) ...
    //   f) ...


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: ViewModel testeable
    // Escribe un test (usando Swift Testing) para LoginViewModel.
    // ¿Cómo inyectas un mock de AuthRepositoryProtocol?
    // ¿Cómo verificas que isLoading es true durante la llamada y false al terminar?

    // Pista: necesitas una implementación mock de AuthRepositoryProtocol

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Problemas en BrokenViewModel:
//   · titleColor: Color → esto es estado de UI/presentación, no de negocio.
//     El ViewModel no debería saber nada de Color (framework SwiftUI).
//   · urlSession = URLSession.shared → el ViewModel no debe conocer URLSession.
//     La red es un detalle de implementación del Repository.
//     Además, no es inyectable → imposible de testear.
//   · formatPrice() → pertenece al Model (Product.formattedPrice) o a un
//     helper de presentación. El ViewModel no debería formatear strings de UI.
//   · onTapDelete hace llamada HTTP directa → viola la separación ViewModel/Repository.
//
// EJ 2:
//    @Observable @MainActor final class LoginViewModel {
//        var email = ""
//        var password = ""
//        var isLoading = false
//        var errorMessage: String?
//        var isLoginEnabled: Bool { !email.isEmpty && !password.isEmpty }
//        private let repository: any AuthRepositoryProtocol
//        init(repository: any AuthRepositoryProtocol) { self.repository = repository }
//        func login() async {
//            isLoading = true; errorMessage = nil
//            do {
//                let user = try await repository.login(email: email, password: password)
//                // navegar / guardar sesión...
//                _ = user
//            } catch { errorMessage = error.localizedDescription }
//            isLoading = false
//        }
//    }
//
// EJ 3:
//   a) Model     → formatear precio es lógica del dominio (Product.formattedPrice)
//   b) Model     → isOnSale: Bool { discount > 0.20 } es una regla de negocio
//   c) View      → las animaciones son siempre presentación pura
//   d) ViewModel → la validación de inputs de formulario vive en el ViewModel
//                  (está entre el input del usuario y la llamada al repository)
//   e) Model     → totalPrice es lógica del dominio (Cart.totalPrice)
//   f) View      → elegir colores es presentación, aunque la condición venga del Model
//
// EJ 4:
//    struct MockAuthRepository: AuthRepositoryProtocol {
//        var shouldFail = false
//        func login(email: String, password: String) async throws -> User {
//            try await Task.sleep(for: .milliseconds(100))
//            if shouldFail { throw URLError(.badServerResponse) }
//            return User(id: UUID(), name: "Test User")
//        }
//    }
//    @Test @MainActor func testLoginSetsLoadingState() async throws {
//        let vm = LoginViewModel(repository: MockAuthRepository())
//        vm.email = "test@example.com"; vm.password = "password"
//        async let _ = vm.login()
//        // En el mundo real necesitarías una forma de observar isLoading
//        // durante la ejecución — ver 09_Testing/02_AsyncTesting.swift
//    }
