// =============================================================================
// MÓDULO 04 · SwiftUI Avanzado — @Observable
// =============================================================================
// THEORY.md → sección "Observation framework" y "@Observable"
// Prerequisito: 02_StateAndBinding.swift · 07_Macros.swift (opcional)
// Nivel: Intermedio → Senior
// =============================================================================

import SwiftUI
import Observation


// MARK: - ¿POR QUÉ existe @Observable?
//
// Antes de iOS 17: ObservableObject + @Published + @StateObject/@ObservedObject
// Problema: SwiftUI se re-renderizaba en CUALQUIER cambio de @Published,
// aunque la View no usara esa propiedad.
//
// @Observable (iOS 17+) usa observation tracking POR PROPIEDAD.
// SwiftUI solo re-renderiza la View si cambió UNA PROPIEDAD QUE ESA VIEW LEE.
// Resultado: renders más eficientes y menos código boilerplate.


// MARK: - CONCEPTO 1: ObservableObject (pre-iOS 17) vs @Observable
//
// ObservableObject — el sistema antiguo:

import Combine

class OldUserModel: ObservableObject {
    @Published var name: String = ""     // cualquier cambio aquí...
    @Published var email: String = ""    // ...o aquí...
    @Published var score: Int = 0        // ...o aquí → TODAS las views se re-renderizan

    // En una view que solo muestra `name`, cambiar `score` también la actualiza.
    // Ineficiente en modelos con muchas propiedades.
}

// @Observable — el sistema moderno:

@Observable
final class UserModel {
    var name: String = ""    // Solo re-renderiza Views que lean `name`
    var email: String = ""   // Solo re-renderiza Views que lean `email`
    var score: Int = 0       // Solo re-renderiza Views que lean `score`

    // @Observable es una MACRO que añade tracking automático por propiedad.
    // No necesitas @Published en cada propiedad.
}


// MARK: - CONCEPTO 2: Cómo funciona el observation tracking por dentro
//
// @Observable expande la macro a algo similar a:
//
// final class UserModel: Observable {
//     private var _name: String = ""
//     var name: String {
//         get {
//             access(keyPath: \.name)  // registra que alguien está leyendo `name`
//             return _name
//         }
//         set {
//             withMutation(keyPath: \.name) {  // notifica a los observadores de `name`
//                 _name = newValue
//             }
//         }
//     }
//     // ... igual para cada propiedad
// }
//
// SwiftUI intercepta `access()` durante la evaluación de `body`.
// Si una View lee `name` → SwiftUI la suscribe a cambios de `name`.
// Si esa View no lee `score` → cambios en `score` no la re-renderizan.
//
// Este es el "fine-grained observation" o tracking de grano fino.


// MARK: - CONCEPTO 3: Uso en Views

@Observable
final class CounterModel {
    var count: Int = 0
    var title: String = "Contador"

    func increment() { count += 1 }
    func reset() { count = 0; title = "Reseteado" }
}

struct CounterView: View {
    // @State para poseer el modelo en esta View (raíz del árbol)
    @State private var model = CounterModel()

    var body: some View {
        VStack {
            TitleView(model: model)   // solo se actualiza si `title` cambia
            ValueView(model: model)   // solo se actualiza si `count` cambia
            Button("Incrementar") { model.increment() }
            Button("Resetear") { model.reset() }
        }
    }
}

struct TitleView: View {
    let model: CounterModel

    var body: some View {
        Text(model.title)  // suscrito a cambios de `title` — no a `count`
    }
}

struct ValueView: View {
    let model: CounterModel

    var body: some View {
        Text("\(model.count)")  // suscrito a cambios de `count` — no a `title`
    }
}


// MARK: - CONCEPTO 4: Property wrappers con @Observable

// Con @Observable el modelo se recibe como let (no necesita wrappers)
// en vistas hijas. Pero en la raíz sí necesitas @State para poseer el objeto.

struct RootView: View {
    @State private var model = UserModel()  // @State: posee el ciclo de vida

    var body: some View {
        ChildView(model: model)  // pasa como `let` — sin @ObservedObject
    }
}

struct ChildView: View {
    let model: UserModel  // simplemente `let` — SwiftUI rastrea automáticamente

    var body: some View {
        Text(model.name)  // SwiftUI se suscribe a `name`
    }
}

// Para bindings, necesitamos @Bindable:
struct EditView: View {
    @Bindable var model: UserModel  // @Bindable habilita $model.name

    var body: some View {
        TextField("Nombre", text: $model.name)
    }
}


// MARK: - CONCEPTO 5: @Observable con @Environment (patrón recomendado)
//
// Para modelos compartidos en toda la app:

@Observable
final class AppState {
    var isAuthenticated = false
    var theme: String = "system"
    var notifications: [String] = []
}

struct App: View {
    @State private var appState = AppState()

    var body: some View {
        MainView()
            .environment(appState)
    }
}

struct MainView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack {
            Text("Tema: \(appState.theme)")
            // Cambio en `notifications` no re-renderiza esto
        }
    }
}

struct NotificationsView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        List(appState.notifications, id: \.self) { Text($0) }
        // Solo se actualiza cuando `notifications` cambia
    }
}


// MARK: - CONCEPTO 6: Propiedades ignoradas con @ObservationIgnored
//
// Si una propiedad NO debe disparar actualizaciones, usa @ObservationIgnored.

@Observable
final class NetworkManager {
    var lastResponse: String = ""

    @ObservationIgnored
    private var urlSession = URLSession.shared  // no necesita tracking

    @ObservationIgnored
    var debugLog: [String] = []  // solo para debug, no queremos renders por esto
}


// MARK: - CONCEPTO 7: Computed properties en @Observable
//
// Las computed properties se derivan de stored properties.
// Si lees una computed property, SwiftUI rastrea las stored properties
// que esa computed usa internamente.

@Observable
final class ShoppingCart {
    var items: [String] = []
    var discountPercent: Double = 0

    // computed — SwiftUI rastrea `items` y `discountPercent`
    var itemCount: Int { items.count }
    var isEmpty: Bool { items.isEmpty }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum ObservableModule
// =============================================================================

enum ObservableModule {

    // MARK: EJ 1 — ⭐⭐ Migración de ObservableObject a @Observable
    // Migra este modelo al sistema @Observable moderno.

    class OldTimerModel: ObservableObject {
        @Published var seconds: Int = 0
        @Published var isRunning: Bool = false
        @Published var label: String = "Detenido"

        func start() {
            isRunning = true
            label = "Corriendo"
        }

        func stop() {
            isRunning = false
            label = "Detenido"
        }
    }

    // TODO: Migra a @Observable


    // MARK: EJ 2 — ⭐⭐⭐ Tracking de grano fino
    // ¿Qué Views se re-renderizan cuando cambia `score`?
    // ¿Cuándo se re-renderiza HeaderView?

    @Observable
    final class GameModel {
        var playerName: String = "Jugador 1"
        var score: Int = 0
        var level: Int = 1
    }

    struct EJ2GameView: View {
        @State private var game = GameModel()

        var body: some View {
            VStack {
                EJ2HeaderView(game: game)  // muestra playerName y level
                EJ2ScoreView(game: game)   // muestra score
                Button("+10") { game.score += 10 }
                Button("Subir nivel") { game.level += 1 }
            }
        }
    }

    struct EJ2HeaderView: View {
        let game: GameModel
        var body: some View {
            Text("\(game.playerName) — Nivel \(game.level)")
        }
    }

    struct EJ2ScoreView: View {
        let game: GameModel
        var body: some View {
            Text("Puntos: \(game.score)")
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ @Bindable + @Observable
    // Crea un editor para este modelo con TextFields enlazados.

    @Observable
    final class ProductModel {
        var name: String = ""
        var price: Double = 0.0
        var inStock: Bool = true
    }

    // TODO: struct ProductEditorView: View { ... }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: @ObservationIgnored
    // Tienes un modelo que cachea resultados pesados.
    // El caché no debe disparar re-renders. ¿Cómo lo implementas?

    // TODO: @Observable final class DataRepository { ... }
    // - var items: [String] — sí debe disparar renders
    // - var cache: [String: Data] — NO debe disparar renders
    // - func fetch(key: String) async -> Data — usa el caché


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: comparativa de renders
    // En el siguiente código con ObservableObject (antiguo),
    // ¿cuántas veces se re-renderiza DisplayView cuando cambia `email`?
    // ¿Cuántas con @Observable? ¿Por qué?

    class OldProfileModel: ObservableObject {
        @Published var name: String = "Ana"
        @Published var email: String = "ana@example.com"
        @Published var bio: String = "Desarrolladora iOS"
    }

    struct EJ5DisplayView_Old: View {
        @ObservedObject var profile: OldProfileModel
        var body: some View {
            Text(profile.name)  // solo usa `name`, no `email`
        }
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Migración a @Observable:
//   @Observable
//   final class TimerModel {
//       var seconds: Int = 0
//       var isRunning: Bool = false
//       var label: String = "Detenido"
//
//       func start() { isRunning = true; label = "Corriendo" }
//       func stop()  { isRunning = false; label = "Detenido"  }
//   }
//   Diferencias: no hereda de ObservableObject, no hay @Published en cada prop,
//   se marca la clase con @Observable (macro).
//
// EJ 2: Análisis de renders:
//   game.score += 10:
//     → EJ2ScoreView SE re-renderiza (lee `score`)
//     → EJ2HeaderView NO se re-renderiza (solo lee `playerName` y `level`)
//   game.level += 1:
//     → EJ2HeaderView SE re-renderiza (lee `level`)
//     → EJ2ScoreView NO se re-renderiza (no lee `level`)
//   Con ObservableObject antiguo: AMBAS Views se re-renderizarían en cada cambio.
//
// EJ 3:
//   struct ProductEditorView: View {
//       @Bindable var product: ProductModel
//       var body: some View {
//           Form {
//               TextField("Nombre", text: $product.name)
//               TextField("Precio", value: $product.price, format: .currency(code: "EUR"))
//               Toggle("En stock", isOn: $product.inStock)
//           }
//       }
//   }
//
// EJ 4:
//   @Observable
//   final class DataRepository {
//       var items: [String] = []          // sí dispara renders
//
//       @ObservationIgnored
//       var cache: [String: Data] = [:]   // NO dispara renders
//
//       func fetch(key: String) async -> Data {
//           if let cached = cache[key] { return cached }
//           let data = Data(key.utf8)  // simula fetch
//           cache[key] = data
//           return data
//       }
//   }
//
// EJ 5:
//   Con ObservableObject: EJ5DisplayView_Old SE re-renderiza cuando `email` cambia.
//   ObservableObject emite willChange para CUALQUIER @Published → SwiftUI invalida
//   TODAS las views suscritas al objeto, aunque no lean la propiedad que cambió.
//
//   Con @Observable: DisplayView NO se re-renderiza cuando `email` cambia.
//   @Observable rastreo a nivel de propiedad → solo las views que leyeron `email`
//   durante su último render se re-renderizan. DisplayView solo leyó `name`.
//
//   Esta es la mejora fundamental de rendimiento de @Observable.
