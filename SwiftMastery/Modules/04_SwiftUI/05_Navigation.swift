// =============================================================================
// MÓDULO 04 · SwiftUI Avanzado — Navigation
// =============================================================================
// THEORY.md → sección "NavigationStack y deep links"
// Prerequisito: 02_StateAndBinding.swift · 03_Observable.swift
// Nivel: Intermedio → Senior
// =============================================================================

import SwiftUI


// MARK: - ¿POR QUÉ NavigationStack reemplaza a NavigationView?
//
// NavigationView (deprecated iOS 16) tenía problemas graves:
//   · El estado de navegación vivía dentro de SwiftUI, inaccesible para ti
//   · Deep links requerían hacks complejos
//   · No podías navegar programáticamente de forma fiable
//   · Stack y split view tenían APIs inconsistentes
//
// NavigationStack (iOS 16+) expone el estado como un array:
//   · El array = la pila de navegación (stack)
//   · Puedes manipularlo directamente → navegación programática trivial
//   · Deep links = añadir elementos al array desde fuera
//   · Testeable porque el estado es un simple array


// MARK: - CONCEPTO 1: NavigationStack básico

struct BasicNavigationDemo: View {
    var body: some View {
        NavigationStack {
            List {
                // NavigationLink con valor tipado:
                NavigationLink("Ver detalle 1", value: 1)
                NavigationLink("Ver detalle 2", value: 2)
                NavigationLink("Ver detalle 3", value: 3)
            }
            .navigationTitle("Inicio")
            // Mapeamos valores Int a Views de destino:
            .navigationDestination(for: Int.self) { number in
                Text("Detalle: \(number)")
                    .navigationTitle("Detalle \(number)")
            }
        }
    }
}


// MARK: - CONCEPTO 2: NavigationPath — pila de tipos heterogéneos
//
// NavigationPath puede contener valores de DISTINTOS tipos.
// Ideal cuando tienes un stack con pantallas de diferentes tipos.

enum AppRoute: Hashable {
    case profile(userId: String)
    case settings
    case post(postId: Int)
}

struct NavigationPathDemo: View {
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 16) {
                Button("Ver perfil de Ana") {
                    path.append(AppRoute.profile(userId: "ana-123"))
                }
                Button("Abrir configuración") {
                    path.append(AppRoute.settings)
                }
                Button("Ver post #42") {
                    path.append(AppRoute.post(postId: 42))
                }
                Button("Ir a perfil y luego a post") {
                    // Añadir múltiples pantallas al stack de una vez:
                    path.append(AppRoute.profile(userId: "ana-123"))
                    path.append(AppRoute.post(postId: 42))
                }
            }
            .navigationTitle("Home")
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .profile(let userId):
                    ProfileView(userId: userId)
                case .settings:
                    SettingsView()
                case .post(let postId):
                    PostView(postId: postId)
                }
            }
        }
    }
}

private struct ProfileView: View {
    let userId: String
    var body: some View {
        Text("Perfil: \(userId)").navigationTitle("Perfil")
    }
}

private struct SettingsView: View {
    var body: some View {
        Text("Configuración").navigationTitle("Ajustes")
    }
}

private struct PostView: View {
    let postId: Int
    var body: some View {
        Text("Post #\(postId)").navigationTitle("Post")
    }
}


// MARK: - CONCEPTO 3: Navegación programática — ir a raíz, navegar desde código

struct ProgrammaticNavigationDemo: View {
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            List {
                NavigationLink("Artículo 1", value: 1)
                NavigationLink("Artículo 2", value: 2)
            }
            .navigationTitle("Artículos")
            .navigationDestination(for: Int.self) { id in
                ArticleDetailView(id: id, path: $path)
            }
        }
    }
}

struct ArticleDetailView: View {
    let id: Int
    @Binding var path: NavigationPath

    var body: some View {
        VStack(spacing: 16) {
            Text("Artículo \(id)")

            // Ir a la raíz del stack:
            Button("Volver al inicio") {
                path = NavigationPath()  // vaciar el stack = ir a raíz
            }

            // Navegar hacia adelante desde el detalle:
            Button("Ver artículo relacionado") {
                path.append(id + 10)
            }

            // Retroceder 2 pantallas:
            Button("Retroceder 2") {
                // removeLast con count:
                if path.count >= 2 {
                    path.removeLast(2)
                }
            }
        }
        .navigationTitle("Artículo \(id)")
    }
}


// MARK: - CONCEPTO 4: Deep Links con NavigationPath
//
// Un deep link es una URL que abre la app directamente en una pantalla específica.
// Con NavigationStack, es simplemente añadir elementos al path desde onOpenURL.

struct DeepLinkApp: View {
    @State private var path = NavigationPath()
    @State private var router = AppRouter()

    var body: some View {
        NavigationStack(path: $path) {
            HomeView()
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .profile(let id): ProfileView(userId: id)
                    case .settings:        SettingsView()
                    case .post(let id):    PostView(postId: id)
                    }
                }
        }
        .onOpenURL { url in
            // myapp://post/42 → navegar al post 42
            if let route = router.route(for: url) {
                path.append(route)
            }
        }
    }
}

// El router convierte URLs en rutas tipadas:
@Observable
final class AppRouter {
    func route(for url: URL) -> AppRoute? {
        guard url.scheme == "myapp" else { return nil }

        switch url.host {
        case "post":
            if let idStr = url.pathComponents.last, let id = Int(idStr) {
                return .post(postId: id)
            }
        case "profile":
            if let userId = url.pathComponents.last {
                return .profile(userId: userId)
            }
        case "settings":
            return .settings
        default:
            break
        }
        return nil
    }
}

private struct HomeView: View {
    var body: some View { Text("Home").navigationTitle("Home") }
}


// MARK: - CONCEPTO 5: NavigationSplitView para iPad/Mac
//
// En iPad y Mac, el patrón típico es sidebar + detalle.
// NavigationSplitView gestiona esto automáticamente.

struct SplitViewDemo: View {
    @State private var selectedCategory: String?
    @State private var selectedItem: String?

    let categories = ["Swift", "SwiftUI", "Concurrencia"]

    var body: some View {
        NavigationSplitView {
            // Sidebar
            List(categories, id: \.self, selection: $selectedCategory) {
                Text($0)
            }
            .navigationTitle("Categorías")
        } content: {
            // Columna central (iPad 3-col o sidebar-detail)
            if let category = selectedCategory {
                List(["Item A", "Item B", "Item C"], id: \.self, selection: $selectedItem) {
                    Text("\(category): \($0)")
                }
                .navigationTitle(category)
            } else {
                Text("Selecciona una categoría")
            }
        } detail: {
            // Detalle
            if let item = selectedItem {
                Text("Detalle: \(item)").navigationTitle(item)
            } else {
                Text("Selecciona un elemento")
            }
        }
    }
}


// MARK: - CONCEPTO 6: sheet, fullScreenCover y popover
//
// Presentación modal — completamente separada del stack de navegación.

struct ModalNavigationDemo: View {
    @State private var showSheet = false
    @State private var showFullScreen = false
    @State private var showPopover = false

    var body: some View {
        VStack(spacing: 16) {
            Button("Sheet") { showSheet = true }
            Button("Full Screen") { showFullScreen = true }
            Button("Popover") { showPopover = true }
        }
        .sheet(isPresented: $showSheet) {
            SheetContent()
        }
        .fullScreenCover(isPresented: $showFullScreen) {
            FullScreenContent()
        }
        .popover(isPresented: $showPopover) {
            Text("Popover").padding()
        }
    }
}

private struct SheetContent: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Button("Cerrar") { dismiss() }.navigationTitle("Sheet")
    }
}

private struct FullScreenContent: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Button("Cerrar") { dismiss() }
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum NavigationModule
// =============================================================================

enum NavigationModule {

    // MARK: EJ 1 — ⭐⭐ NavigationStack básico
    // Crea un NavigationStack con una lista de frutas.
    // Al pulsar en una fruta, navega a una pantalla de detalle con su nombre y emoji.

    struct Fruit: Hashable {
        let name: String
        let emoji: String
    }

    struct EJ1FruitList: View {
        let fruits = [
            Fruit(name: "Manzana", emoji: "🍎"),
            Fruit(name: "Banana", emoji: "🍌"),
            Fruit(name: "Cereza", emoji: "🍒"),
        ]

        var body: some View {
            // TODO: NavigationStack + List + NavigationLink + navigationDestination
            EmptyView()
        }
    }


    // MARK: EJ 2 — ⭐⭐⭐ Navegación programática
    // Dado este stack, implementa botones para:
    // a) Navegar al número 99 sin tocar la lista
    // b) Volver a la raíz desde cualquier nivel

    struct EJ2View: View {
        @State private var path = NavigationPath()

        var body: some View {
            NavigationStack(path: $path) {
                VStack {
                    // TODO: botón que navega al 99
                    // TODO: lista de números 1-10 con NavigationLink
                }
                .navigationDestination(for: Int.self) { n in
                    EJ2Detail(number: n, path: $path)
                }
            }
        }
    }

    struct EJ2Detail: View {
        let number: Int
        @Binding var path: NavigationPath

        var body: some View {
            VStack {
                Text("Número: \(number)")
                // TODO: botón para ir a la raíz
            }
            .navigationTitle("\(number)")
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ Deep link parsing
    // Implementa un router que parsee estas URLs:
    //   myapp://user/42
    //   myapp://settings/notifications
    //   myapp://home

    enum Route: Hashable {
        case user(id: Int)
        case settingsSection(String)
        case home
    }

    struct EJ3Router {
        func route(for url: URL) -> Route? {
            // TODO: implementar
            return nil
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: router centralizado con @Observable
    // Diseña un AppRouter @Observable que:
    // - Almacena el NavigationPath
    // - Expone métodos: navigate(to:), goBack(), goToRoot()
    // - Se inyecta por @Environment en toda la app

    // TODO:
    // @Observable final class AppRouter { ... }
    // Las Views obtienen el router con @Environment(AppRouter.self)


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: NavigationPath y serialización
    // NavigationPath es Codable si todos sus elementos son Codable.
    // ¿Cómo persistirías el estado de navegación entre sesiones de app?
    // (UserDefaults, SceneStorage)
    // Escribe el código de guardado y restauración.

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   NavigationStack {
//       List(fruits, id: \.self) { fruit in
//           NavigationLink(value: fruit) { Text("\(fruit.emoji) \(fruit.name)") }
//       }
//       .navigationTitle("Frutas")
//       .navigationDestination(for: Fruit.self) { fruit in
//           VStack { Text(fruit.emoji).font(.largeTitle); Text(fruit.name) }
//               .navigationTitle(fruit.name)
//       }
//   }
//
// EJ 2:
//   // Navegar al 99:
//   Button("Ir al 99") { path.append(99) }
//   // Lista:
//   ForEach(1...10, id: \.self) { n in NavigationLink("\(n)", value: n) }
//   // En EJ2Detail, volver a raíz:
//   Button("Inicio") { path = NavigationPath() }
//
// EJ 3:
//   func route(for url: URL) -> Route? {
//       guard url.scheme == "myapp" else { return nil }
//       switch url.host {
//       case "user":
//           guard let id = url.pathComponents.last.flatMap(Int.init) else { return nil }
//           return .user(id: id)
//       case "settings":
//           let section = url.pathComponents.last ?? "general"
//           return .settingsSection(section)
//       case "home":
//           return .home
//       default: return nil
//       }
//   }
//
// EJ 4: Router centralizado:
//   @Observable final class AppRouter {
//       var path = NavigationPath()
//
//       func navigate(to route: AppRoute) { path.append(route) }
//       func goBack() { if !path.isEmpty { path.removeLast() } }
//       func goToRoot() { path = NavigationPath() }
//   }
//   // En la raíz:
//   @State private var router = AppRouter()
//   NavigationStack(path: $router.path) { ... }
//       .environment(router)
//   // En cualquier View:
//   @Environment(AppRouter.self) private var router
//   Button("Inicio") { router.goToRoot() }
//
// EJ 5: Persistencia de NavigationPath:
//   // Guardar (solo si todos los tipos son Codable):
//   if let encoded = try? JSONEncoder().encode(path.codable) {
//       UserDefaults.standard.set(encoded, forKey: "navPath")
//   }
//   // Restaurar:
//   if let data = UserDefaults.standard.data(forKey: "navPath"),
//      let representation = try? JSONDecoder().decode(
//          NavigationPath.CodableRepresentation.self, from: data) {
//       path = NavigationPath(representation)
//   }
//   // Alternativa más idiomática: @SceneStorage para persistencia por escena
