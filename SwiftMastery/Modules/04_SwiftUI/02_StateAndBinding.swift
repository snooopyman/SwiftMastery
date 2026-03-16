// =============================================================================
// MÓDULO 04 · SwiftUI Avanzado — State & Binding
// =============================================================================
// THEORY.md → sección "Property Wrappers" y "SwiftUI State"
// Prerequisito: 01_ViewIdentity.swift · 05_PropertyWrappers.swift
// Nivel: Intermedio → Senior
// =============================================================================

import SwiftUI


// MARK: - ¿QUÉ es el estado en SwiftUI?
//
// SwiftUI es declarativo: describes CÓMO se ve la UI dado un estado.
// Cuando el estado cambia, SwiftUI re-evalúa `body` y aplica el diff.
//
// Hay 4 property wrappers de estado principales, cada uno con su propósito:
//   @State         → estado LOCAL y PRIVADO de una View
//   @Binding       → referencia de escritura al @State de otro
//   @Environment   → valores inyectados por SwiftUI o el árbol de vistas
//   @Bindable      → bindings a propiedades de un @Observable


// MARK: - CONCEPTO 1: @State — ownership de estado local
//
// @State almacena el estado en SwiftUI (no en la View struct).
// Esto es clave: la View es un struct que se recrea constantemente,
// pero el @State persiste en el "storage" de SwiftUI, no en el struct.
//
// Reglas de uso:
//   · Solo en Views, siempre privado
//   · Para estado que pertenece A esta View y solo a ella
//   · Para tipos de valor (String, Int, Bool, structs)

struct StateDemo: View {
    // SwiftUI gestiona este almacenamiento, no el struct.
    // Cada vez que counter cambia → SwiftUI re-evalúa body.
    @State private var counter = 0
    @State private var name = ""
    @State private var isExpanded = false

    var body: some View {
        VStack {
            // $ → acceso al Binding<Int> (lectura + escritura)
            Stepper("Valor: \(counter)", value: $counter)

            TextField("Nombre", text: $name)

            DisclosureGroup("Detalle", isExpanded: $isExpanded) {
                Text("Contenido oculto")
            }
        }
        .padding()
    }
}


// MARK: - CONCEPTO 2: @Binding — compartir estado hacia abajo
//
// @Binding es una REFERENCIA a un @State que vive en otro lugar.
// No posee el estado, solo lo puede leer y modificar.
//
// Flujo: padre tiene @State → hijo recibe @Binding
//         cambio en hijo → se propaga al padre → padre re-renderiza

struct ParentView: View {
    @State private var isOn = false  // el padre POSEE el estado

    var body: some View {
        VStack {
            Text(isOn ? "Encendido" : "Apagado")
            ChildToggleView(isOn: $isOn)  // pasa un Binding<Bool>
        }
    }
}

struct ChildToggleView: View {
    @Binding var isOn: Bool  // NO posee el estado, tiene una referencia

    var body: some View {
        Toggle("Estado", isOn: $isOn)
        // Cuando el usuario cambia el toggle:
        // 1. isOn (binding) se actualiza
        // 2. El @State del padre cambia
        // 3. El padre re-evalúa body → ParentView y ChildToggleView se actualizan
    }
}


// MARK: - CONCEPTO 3: @Environment — estado inyectado por el árbol
//
// @Environment accede a valores propagados por el árbol de vistas.
// SwiftUI provee muchos valores built-in: colorScheme, locale, dismiss, etc.
// También puedes crear tus propios EnvironmentValues.

struct EnvironmentDemo: View {
    // Valores del sistema:
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack {
            Text(colorScheme == .dark ? "Modo oscuro" : "Modo claro")
            Text("Locale: \(locale.identifier)")
            Button("Cerrar") { dismiss() }
        }
    }
}

// Crear un EnvironmentKey personalizado:
struct ThemeKey: EnvironmentKey {
    static let defaultValue: String = "default"
}

extension EnvironmentValues {
    var theme: String {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

struct CustomEnvironmentDemo: View {
    var body: some View {
        ThemedView()
            .environment(\.theme, "dark")  // inyectar en el árbol
    }
}

struct ThemedView: View {
    @Environment(\.theme) private var theme  // recibir del árbol

    var body: some View {
        Text("Tema: \(theme)")
    }
}


// MARK: - CONCEPTO 4: @Bindable — bindings con @Observable
//
// Con el framework Observation (iOS 17+, @Observable),
// ya no usamos ObservableObject. Pero necesitamos @Bindable
// para crear bindings a propiedades de un objeto @Observable.
//
// @Observable + @Bindable = el patrón moderno.

@Observable
final class UserSettings {
    var username: String = ""
    var notificationsEnabled: Bool = true
    var fontSize: Double = 16.0
}

struct BindableDemo: View {
    // @State para poseer el objeto @Observable
    @State private var settings = UserSettings()

    var body: some View {
        SettingsForm(settings: settings)
    }
}

struct SettingsForm: View {
    // @Bindable para crear bindings a propiedades de un @Observable
    @Bindable var settings: UserSettings

    var body: some View {
        Form {
            TextField("Usuario", text: $settings.username)  // Binding<String>
            Toggle("Notificaciones", isOn: $settings.notificationsEnabled)
            Slider(value: $settings.fontSize, in: 12...24)
        }
    }
}


// MARK: - CONCEPTO 5: @Environment con @Observable (inyección de dependencias)
//
// El patrón moderno para inyectar modelos en el árbol:
// @State en la raíz + .environment() para propagar + @Environment para recibir.

@Observable
final class AppModel {
    var isLoggedIn = false
    var currentUser: String = ""
}

struct AppRootView: View {
    @State private var appModel = AppModel()

    var body: some View {
        ContentView()
            .environment(appModel)  // propaga por todo el árbol
    }
}

struct ContentView: View {
    @Environment(AppModel.self) private var appModel  // recibe del árbol

    var body: some View {
        Text(appModel.isLoggedIn ? "Hola, \(appModel.currentUser)" : "No autenticado")
    }
}

struct DeepChildView: View {
    @Environment(AppModel.self) private var appModel  // cualquier nivel del árbol

    var body: some View {
        @Bindable var appModel = appModel  // necesario para crear bindings
        TextField("Usuario", text: $appModel.currentUser)
    }
}


// MARK: - CONCEPTO 6: Binding.constant() y binding personalizado
//
// Para previews o testing, puedes crear bindings estáticos.
// También puedes crear bindings con lógica personalizada.

struct BindingConstantDemo: View {
    var body: some View {
        // Binding.constant: solo lectura, útil en previews
        Toggle("Estado", isOn: .constant(true))
    }
}

// Binding personalizado con get/set:
struct CustomBindingDemo: View {
    @State private var text = ""

    var uppercaseBinding: Binding<String> {
        Binding(
            get: { text.uppercased() },
            set: { text = $0.lowercased() }  // normalizar al escribir
        )
    }

    var body: some View {
        TextField("Escribe en minúscula", text: uppercaseBinding)
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum StateBinding
// =============================================================================

enum StateBinding {

    // MARK: EJ 1 — ⭐⭐ ¿@State o @Binding?
    // Indica para cada property si debe ser @State o @Binding y por qué.

    struct EJ1FormView: View {
        // ¿@State o @Binding?
        // var email: String = ""    → ___
        // var isValid: Bool = false → ___

        var body: some View { EmptyView() }
    }

    struct EJ1ParentView: View {
        @State private var showModal = false

        var body: some View {
            Button("Abrir") { showModal.toggle() }
                .sheet(isPresented: $showModal) {
                    EJ1ModalView(isPresented: $showModal)
                }
        }
    }

    struct EJ1ModalView: View {
        // ¿@State o @Binding?
        // var isPresented: Bool → ___
        var isPresented: Binding<Bool>

        var body: some View {
            Button("Cerrar") { isPresented.wrappedValue = false }
        }
    }


    // MARK: EJ 2 — ⭐⭐⭐ @Environment personalizado
    // Crea un EnvironmentKey para "accentColor: Color" con valor por defecto .blue.
    // Úsalo en una View para mostrar un rectángulo con ese color.


    // MARK: EJ 3 — ⭐⭐⭐ @Observable + @Bindable
    // Tienes este modelo. Crea una View con un TextField enlazado a `title`.

    @Observable
    final class NoteModel {
        var title: String = ""
        var body: String = ""
        var isPinned: Bool = false
    }

    // TODO: struct NoteEditorView: View { ... }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: Binding personalizado
    // Crea un Binding<Int> que solo acepte valores entre 0 y 100 (clampado).
    // Si el usuario intenta asignar 150, se guarda 100.

    struct EJ4View: View {
        @State private var progress = 50

        // TODO: var clampedProgress: Binding<Int> { ... }

        var body: some View {
            Text("Progreso: \(progress)")
        }
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: inyección con @Environment
    // Tenemos un AppModel que se crea en la raíz.
    // ¿Cómo pasarlo a una View anidada 5 niveles más abajo sin prop drilling?
    // Escribe el código de la raíz y de la View profunda.

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   EJ1FormView:
//     email: @State — es estado local del formulario, lo posee esta View.
//     isValid: @State — estado derivado/local, lo calcula y posee esta View.
//   EJ1ModalView:
//     isPresented: @Binding — el modal no posee este estado, lo controla el padre.
//     Sin @Binding no podría cerrarse a sí mismo.
//
// EJ 2:
//   struct AccentColorKey: EnvironmentKey {
//       static let defaultValue: Color = .blue
//   }
//   extension EnvironmentValues {
//       var accentColor: Color {
//           get { self[AccentColorKey.self] }
//           set { self[AccentColorKey.self] = newValue }
//       }
//   }
//   struct AccentRectangle: View {
//       @Environment(\.accentColor) private var color
//       var body: some View {
//           Rectangle().fill(color).frame(width: 100, height: 50)
//       }
//   }
//
// EJ 3:
//   struct NoteEditorView: View {
//       @Bindable var note: NoteModel
//       var body: some View {
//           Form {
//               TextField("Título", text: $note.title)
//               TextField("Cuerpo", text: $note.body, axis: .vertical)
//               Toggle("Fijada", isOn: $note.isPinned)
//           }
//       }
//   }
//   Nota: se necesita @Bindable para obtener bindings ($note.title) de un @Observable.
//
// EJ 4:
//   var clampedProgress: Binding<Int> {
//       Binding(
//           get: { progress },
//           set: { progress = max(0, min(100, $0)) }
//       )
//   }
//   Stepper("Progreso: \(progress)", value: clampedProgress, in: 0...200)
//
// EJ 5: Inyección con @Environment — evita prop drilling:
//   // En la raíz:
//   @State private var appModel = AppModel()
//   var body: some View {
//       Level1View().environment(appModel)
//   }
//   // En Level5View (5 niveles abajo), sin recibir nada de padres intermedios:
//   struct Level5View: View {
//       @Environment(AppModel.self) private var appModel
//       var body: some View { Text(appModel.currentUser) }
//   }
//   Los niveles intermedios (1-4) no necesitan conocer AppModel.
