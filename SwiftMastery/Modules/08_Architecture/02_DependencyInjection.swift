// =============================================================================
// MÓDULO 08 · Arquitectura — Dependency Injection
// =============================================================================
// Prerequisito: 01_MVVM.swift
// Nivel: Senior
// =============================================================================

import Foundation
import SwiftUI


// MARK: - ¿QUÉ ES DEPENDENCY INJECTION?
//
// DI = "no crees tus dependencias, recíbelas".
//
// Una dependencia es cualquier objeto que tu clase necesita para funcionar:
// URLSession, un Repository, un Logger, un servicio de analítica...
//
// Sin DI (anti-patrón):
//   class ViewModel {
//       let repo = ProductRepository()  // ViewModel crea su propia dependencia
//   }
//   → Imposible testear sin hacer llamadas de red reales
//   → Imposible cambiar la implementación sin modificar el ViewModel
//
// Con DI:
//   class ViewModel {
//       let repo: any ProductRepositoryProtocol  // recibe la dependencia
//       init(repo: any ProductRepositoryProtocol) { self.repo = repo }
//   }
//   → Tests inyectan MockRepository
//   → Producción inyecta ProductRepository
//   → El ViewModel no sabe (ni le importa) cuál de los dos es
//
// En Swift / SwiftUI hay tres mecanismos nativos para DI:
//   1. Init injection  → el más explícito y testeable
//   2. @Environment    → para dependencias que cruzan todo el árbol de vistas
//   3. EnvironmentKey  → para dependencias custom (no solo ViewModels)


// MARK: - CONCEPTO 1: Init Injection — la forma más simple y robusta

// Cada objeto declara sus dependencias en el init.
// El caller decide qué implementación inyectar.

protocol AnalyticsProtocol: Sendable {
    func track(event: String, params: [String: String])
}

struct FirebaseAnalytics: AnalyticsProtocol {
    func track(event: String, params: [String: String]) {
        // Enviar a Firebase...
        print("Firebase: \(event) \(params)")
    }
}

struct MockAnalytics: AnalyticsProtocol {
    func track(event: String, params: [String: String]) {
        // No hace nada — perfecto para tests
    }
}

@Observable
@MainActor
final class CheckoutViewModel {
    var isProcessing = false
    private let analytics: any AnalyticsProtocol

    // Init injection: la dependencia es explícita y obligatoria
    init(analytics: any AnalyticsProtocol) {
        self.analytics = analytics
    }

    func completePurchase() async {
        isProcessing = true
        analytics.track(event: "purchase_started", params: [:])
        try? await Task.sleep(for: .milliseconds(500))
        analytics.track(event: "purchase_completed", params: ["status": "success"])
        isProcessing = false
    }
}

// Producción:
// CheckoutViewModel(analytics: FirebaseAnalytics())
// Tests:
// CheckoutViewModel(analytics: MockAnalytics())


// MARK: - CONCEPTO 2: @Environment para dependencias en SwiftUI

// @Environment propaga una dependencia a través del árbol de Views
// sin pasarla explícitamente por cada nivel.
// Ideal para dependencias que muchas Views necesitan: sesión, carrito, router...

// Paso 1: Define la clave de entorno
struct AuthServiceKey: EnvironmentKey {
    static let defaultValue: any AuthServiceProtocol = AuthService()
}

extension EnvironmentValues {
    var authService: any AuthServiceProtocol {
        get { self[AuthServiceKey.self] }
        set { self[AuthServiceKey.self] = newValue }
    }
}

protocol AuthServiceProtocol: Sendable {
    var isAuthenticated: Bool { get }
    func signIn(email: String, password: String) async throws
    func signOut()
}

final class AuthService: AuthServiceProtocol, @unchecked Sendable {
    var isAuthenticated = false
    func signIn(email: String, password: String) async throws {
        try await Task.sleep(for: .milliseconds(300))
        isAuthenticated = true
    }
    func signOut() { isAuthenticated = false }
}

// Paso 2: Inyecta en la raíz
struct RootView: View {
    var body: some View {
        ContentView()
            .environment(\.authService, AuthService())
    }
}

// Paso 3: Cualquier View descendiente puede leerla
struct ContentView: View {
    @Environment(\.authService) private var authService

    var body: some View {
        Text(authService.isAuthenticated ? "Bienvenido" : "Inicia sesión")
    }
}


// MARK: - CONCEPTO 3: @Observable como contenedor de dependencias

// Para ViewModels compartidos entre múltiples pantallas,
// usa @Observable + @Environment — el patrón más idiomático en SwiftUI moderno.

@Observable
@MainActor
final class AppSession {
    var currentUser: SessionUser?
    var isAuthenticated: Bool { currentUser != nil }

    func signIn(email: String, password: String) async throws {
        try await Task.sleep(for: .milliseconds(300))
        currentUser = SessionUser(id: UUID(), email: email)
    }

    func signOut() {
        currentUser = nil
    }
}

struct SessionUser: Sendable {
    let id: UUID
    let email: String
}

// En la raíz de la app:
struct AppRoot: View {
    @State private var session = AppSession()

    var body: some View {
        MainTabView()
            .environment(session)   // disponible en todo el árbol
    }
}

// En cualquier pantalla descendiente:
struct ProfileScreen: View {
    @Environment(AppSession.self) private var session

    var body: some View {
        if let user = session.currentUser {
            Text("Hola, \(user.email)")
        }
    }
}


// MARK: - CONCEPTO 4: Service Locator — el anti-patrón a conocer

// Service Locator es un patrón que centraliza el registro y resolución
// de dependencias en un objeto global (tipo "registry").
// Es tentador porque parece simple, pero oculta las dependencias.

// ❌ Service Locator — las dependencias son invisibles desde fuera
final class ServiceLocator {
    static let shared = ServiceLocator()
    private var services: [String: Any] = [:]

    func register<T>(_ service: T, for type: T.Type) {
        services[String(describing: type)] = service
    }

    func resolve<T>(_ type: T.Type) -> T {
        services[String(describing: type)] as! T
    }
}

// El problema: mirando el init de este ViewModel no sabes qué necesita
@Observable @MainActor final class HiddenDepsViewModel {
    func doWork() {
        // ¿Qué dependencias tiene? Imposible saberlo sin leer la implementación
        let analytics = ServiceLocator.shared.resolve(FirebaseAnalytics.self)
        analytics.track(event: "work", params: [:])
    }
}

// ✅ Prefiere siempre init injection — las dependencias son explícitas y visibles


// MARK: - CONCEPTO 5: DI en previews de SwiftUI

// Un beneficio inmediato de DI: las previews pueden usar implementaciones falsas
// sin configurar servidores, bases de datos ni autenticación.

struct MockAuthService: AuthServiceProtocol, Sendable {
    var isAuthenticated: Bool = true
    func signIn(email: String, password: String) async throws {}
    func signOut() {}
}

#Preview("Usuario autenticado") {
    ContentView()
        .environment(\.authService, MockAuthService(isAuthenticated: true))
}

#Preview("Sin autenticar") {
    ContentView()
        .environment(\.authService, MockAuthService(isAuthenticated: false))
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum DIExercises
// =============================================================================

enum DIExercises {

    // MARK: EJ 1 — ⭐⭐ Refactorizar para DI
    // Este código tiene las dependencias hardcodeadas. Refactorízalo
    // para usar init injection con un protocol testeable.

    final class BadNotificationService {
        // ❌ Crea sus propias dependencias
        private let session = URLSession.shared
        private let defaults = UserDefaults.standard

        func requestPermission() async {
            // lógica...
        }

        func sendLocalNotification(title: String) {
            // lógica...
        }
    }


    // MARK: EJ 2 — ⭐⭐⭐ Custom EnvironmentKey
    // Crea una clave de entorno para un ThemeService que defina colores de la app.
    // La View debe poder leer el tema actual con @Environment(\.appTheme).
    // Proporciona un tema por defecto y un tema "dark" para Preview.

    struct AppTheme {
        let primaryColor: Color
        let backgroundColor: Color
        static let light = AppTheme(primaryColor: .blue, backgroundColor: .white)
        static let dark  = AppTheme(primaryColor: .purple, backgroundColor: .black)
    }

    // Tu implementación de EnvironmentKey y extensión de EnvironmentValues aquí


    // MARK: EJ 3 — ⭐⭐⭐ ¿Init injection o @Environment?
    // Para cada caso, decide qué mecanismo de DI es más adecuado y por qué:
    //   a) Un Logger que solo usa el ViewModel de una pantalla concreta
    //   b) La sesión del usuario (autenticación) — la necesitan 15 pantallas
    //   c) Un servicio de compras in-app — solo lo usa la pantalla de suscripción
    //   d) El router/coordinador de navegación — lo usan casi todas las pantallas

    // Responde en comentario


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: ciclo de vida de dependencias
    // ¿Qué diferencia hay entre estos dos patrones? ¿Cuándo usarías cada uno?
    //
    //   Patrón A:
    //   struct MyView: View {
    //       @State private var vm = MyViewModel(repo: ProductRepository())
    //   }
    //
    //   Patrón B:
    //   struct MyView: View {
    //       @Environment(MyViewModel.self) private var vm
    //   }
    //
    // ¿Qué pasa con el ViewModel cuando la View desaparece en cada caso?
    // ¿Cuándo el patrón B puede causar un bug?

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//    protocol URLSessionProtocol: Sendable {
//        func data(for request: URLRequest) async throws -> (Data, URLResponse)
//    }
//    extension URLSession: URLSessionProtocol {}  // conformance gratuita
//
//    protocol UserDefaultsProtocol: Sendable {
//        func bool(forKey: String) -> Bool
//        func set(_ value: Bool, forKey: String)
//    }
//    extension UserDefaults: UserDefaultsProtocol {}
//
//    final class GoodNotificationService {
//        private let session: any URLSessionProtocol
//        private let defaults: any UserDefaultsProtocol
//        init(session: any URLSessionProtocol = URLSession.shared,
//             defaults: any UserDefaultsProtocol = UserDefaults.standard) {
//            self.session = session; self.defaults = defaults
//        }
//    }
//    Nota: parámetros con valor por defecto → producción no necesita inyectar nada,
//    pero los tests pueden pasar mocks. El mejor de los dos mundos.
//
// EJ 2:
//    struct AppThemeKey: EnvironmentKey {
//        static let defaultValue = AppTheme.light
//    }
//    extension EnvironmentValues {
//        var appTheme: AppTheme {
//            get { self[AppThemeKey.self] }
//            set { self[AppThemeKey.self] = newValue }
//        }
//    }
//    // Uso: Text("Hola").foregroundStyle(Color(environment.appTheme.primaryColor))
//    // Preview: .environment(\.appTheme, .dark)
//
// EJ 3:
//   a) Init injection → es local, solo una pantalla. Explícito y testeable.
//   b) @Environment con @Observable → 15 pantallas no pueden pasarla por init en cadena.
//   c) Init injection → es local. @Environment para algo tan específico es overkill.
//   d) @Environment → el router es cross-cutting, como la sesión.
//      Pasarlo por init 15 niveles de profundidad sería prop drilling.
//
// EJ 4:
//   Patrón A (@State): el ViewModel tiene el ciclo de vida de la View.
//     Cuando la View desaparece (pop), el ViewModel se destruye → limpia recursos.
//     Es el patrón correcto para ViewModels locales a una pantalla.
//
//   Patrón B (@Environment): el ViewModel vive en el padre que lo inyectó.
//     La View solo lee una referencia — no posee el ViewModel.
//     Cuando la View desaparece, el ViewModel SIGUE VIVO (lo mantiene vivo el padre).
//     Correcto para estado compartido (carrito, sesión).
//     Bug potencial: si el ViewModel tiene tasks en vuelo que actualizan
//     propiedades de una View que ya desapareció, puedes ver actualizaciones
//     fantasma en pantallas que ya no existen → asegúrate de cancelar tasks
//     cuando la View desaparece (.task {} lo hace automáticamente).
