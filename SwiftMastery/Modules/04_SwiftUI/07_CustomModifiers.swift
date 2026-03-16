// =============================================================================
// MÓDULO 04 · SwiftUI Avanzado — Custom Modifiers & Containers
// =============================================================================
// THEORY.md → sección "ViewModifier" y "ResultBuilders"
// Prerequisito: 06_ResultBuilders.swift
// Nivel: Intermedio → Senior
// =============================================================================

import SwiftUI


// MARK: - ¿POR QUÉ crear modificadores custom?
//
// Los modificadores built-in de SwiftUI son potentes, pero cuando
// combinas los mismos 5-10 modificadores en 20 sitios distintos,
// el código se vuelve repetitivo y difícil de cambiar.
//
// ViewModifier extrae esa lógica reutilizable con nombre semántico.
// ButtonStyle y LabelStyle van más allá: interceptan el comportamiento.
// @ViewBuilder permite crear contenedores custom como lo hace SwiftUI.


// MARK: - CONCEPTO 1: ViewModifier básico

// ❌ Repetido en muchos sitios — difícil de mantener:
struct WithoutModifier: View {
    var body: some View {
        VStack {
            Text("Hola")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.blue)
                .clipShape(Capsule())

            Text("Mundo")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.blue)
                .clipShape(Capsule())
        }
    }
}

// ✅ ViewModifier reutilizable:
struct PillButtonStyle_VM: ViewModifier {
    var color: Color = .blue

    func body(content: Content) -> some View {
        content
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(color)
            .clipShape(Capsule())
    }
}

// Extensión en View para uso idiomático:
extension View {
    func pillStyle(color: Color = .blue) -> some View {
        modifier(PillButtonStyle_VM(color: color))
    }
}

struct WithModifier: View {
    var body: some View {
        VStack {
            Text("Hola").pillStyle()
            Text("Mundo").pillStyle(color: .green)
            Text("SwiftUI").pillStyle(color: .purple)
        }
    }
}


// MARK: - CONCEPTO 2: ViewModifier con @State propio
//
// Un ViewModifier puede tener su propio estado.
// Útil para animaciones o comportamientos que dependen de estado interno.

struct ShakeModifier: ViewModifier {
    let trigger: Bool
    @State private var offset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .onChange(of: trigger) {
                shake()
            }
    }

    private func shake() {
        withAnimation(.easeInOut(duration: 0.05).repeatCount(6, autoreverses: true)) {
            offset = 10
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            offset = 0
        }
    }
}

extension View {
    func shake(trigger: Bool) -> some View {
        modifier(ShakeModifier(trigger: trigger))
    }
}

struct ShakeDemo: View {
    @State private var isWrong = false

    var body: some View {
        TextField("Contraseña", text: .constant(""))
            .shake(trigger: isWrong)
        Button("Validar") {
            isWrong.toggle()
        }
    }
}


// MARK: - CONCEPTO 3: ButtonStyle — interceptar estado del botón
//
// ButtonStyle te da acceso al `configuration` que incluye:
//   · configuration.label — la View del botón
//   · configuration.isPressed — si el usuario está pulsando
//
// Esto permite crear estilos que respondan al press visualmente.

struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(configuration.isPressed ? Color.blue.opacity(0.7) : Color.blue)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// PrimitiveButtonStyle — control total sobre el gesto:
struct BouncyButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding()
            .background(.orange)
            .clipShape(Circle())
            .onTapGesture {
                configuration.trigger()  // llamamos manualmente al action
            }
    }
}

struct ButtonStyleDemo: View {
    var body: some View {
        VStack(spacing: 20) {
            Button("Pulsa aquí") { }
                .buttonStyle(ScaleButtonStyle())

            Button("Rebota") { }
                .buttonStyle(BouncyButtonStyle())
        }
    }
}


// MARK: - CONCEPTO 4: Custom containers con @ViewBuilder
//
// @ViewBuilder permite crear Views que aceptan contenido genérico como HStack o VStack.
// La clave es el parámetro `Content: View` con @ViewBuilder.

struct CardContainer<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content  // @ViewBuilder = acepta múltiples Views

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)

            content()  // el contenido que el usuario proporciona
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
    }
}

struct CardContainerDemo: View {
    var body: some View {
        VStack {
            // Uso idiomático — como si fuera un contenedor nativo de SwiftUI:
            CardContainer(title: "Información") {
                Text("Primera línea")
                Text("Segunda línea")
                HStack {
                    Image(systemName: "star.fill").foregroundStyle(.yellow)
                    Text("Favorito")
                }
            }

            CardContainer(title: "Acciones") {
                Button("Guardar") { }
                Button("Compartir") { }
            }
        }
        .padding()
    }
}


// MARK: - CONCEPTO 5: Environment en modificadores
//
// Los ViewModifiers pueden leer y escribir valores de @Environment.
// Útil para crear modificadores que se adaptan al entorno.

struct ConditionalPaddingModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, sizeClass == .compact ? 16 : 40)
    }
}

extension View {
    func adaptivePadding() -> some View {
        modifier(ConditionalPaddingModifier())
    }
}


// MARK: - CONCEPTO 6: LabelStyle — personalizar Label

struct IconOnlyLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.icon
    }
}

struct TitleFirstLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.title.fontWeight(.bold)
            configuration.icon.foregroundStyle(.blue)
        }
    }
}

struct LabelStyleDemo: View {
    var body: some View {
        VStack {
            Label("Favoritos", systemImage: "star")
                .labelStyle(IconOnlyLabel())

            Label("Compartir", systemImage: "square.and.arrow.up")
                .labelStyle(TitleFirstLabel())
        }
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum CustomModifiers
// =============================================================================

enum CustomModifiers {

    // MARK: EJ 1 — ⭐⭐ ViewModifier básico
    // Crea un modifier "cardStyle" que aplique:
    // background(.white), cornerRadius(12), shadow(radius:4), padding(16)

    // TODO: struct CardStyleModifier: ViewModifier { ... }
    // TODO: extension View { func cardStyle() -> some View { ... } }


    // MARK: EJ 2 — ⭐⭐⭐ ButtonStyle con animación de press
    // Crea un ButtonStyle "GradientButtonStyle" que:
    // - Tenga un gradiente azul→púrpura de fondo
    // - Se oscurezca al pulsar (opacity 0.7)
    // - Tenga una animación de scale al pulsar (0.97)

    struct GradientButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            // TODO
            configuration.label
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ Container con @ViewBuilder
    // Crea un "AlertBanner" container que:
    // - Tenga un parámetro `type: BannerType` (success, warning, error)
    // - Cambie el color de fondo según el tipo
    // - Acepte contenido con @ViewBuilder

    enum BannerType {
        case success, warning, error

        var color: Color {
            switch self {
            case .success: .green
            case .warning: .yellow
            case .error:   .red
            }
        }
    }

    struct AlertBanner<Content: View>: View {
        let type: BannerType
        @ViewBuilder let content: () -> Content

        var body: some View {
            // TODO
            EmptyView()
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ ViewModifier con @State y animación
    // Crea un modifier "typewriterText" que revele el texto caracter a caracter.
    // El texto empieza vacío y se va completando en animación al aparecer la View.

    // TODO: struct TypewriterModifier: ViewModifier { ... }
    // Pista: usa .task para lanzar la animación y @State para la porción visible


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: Modifier que lee y escribe Environment
    // Crea un modifier "debugBorder" que:
    // - En DEBUG builds, añade un borde de color aleatorio
    // - En RELEASE, no hace nada (zero-cost)
    // - Lee @Environment(\.colorScheme) para adaptar el color

    // TODO: struct DebugBorderModifier: ViewModifier { ... }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   struct CardStyleModifier: ViewModifier {
//       func body(content: Content) -> some View {
//           content
//               .padding(16)
//               .background(.white)
//               .clipShape(RoundedRectangle(cornerRadius: 12))
//               .shadow(radius: 4)
//       }
//   }
//   extension View {
//       func cardStyle() -> some View { modifier(CardStyleModifier()) }
//   }
//
// EJ 2:
//   struct GradientButtonStyle: ButtonStyle {
//       func makeBody(configuration: Configuration) -> some View {
//           configuration.label
//               .foregroundStyle(.white)
//               .padding(.horizontal, 20).padding(.vertical, 12)
//               .background(
//                   LinearGradient(colors: [.blue, .purple], startPoint: .leading, endPoint: .trailing)
//                       .opacity(configuration.isPressed ? 0.7 : 1.0)
//               )
//               .clipShape(Capsule())
//               .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
//               .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
//       }
//   }
//
// EJ 3:
//   struct AlertBanner<Content: View>: View {
//       let type: BannerType
//       @ViewBuilder let content: () -> Content
//       var body: some View {
//           HStack(spacing: 8) {
//               content()
//           }
//           .padding()
//           .background(type.color.opacity(0.15))
//           .overlay(RoundedRectangle(cornerRadius: 8).stroke(type.color, lineWidth: 1))
//           .clipShape(RoundedRectangle(cornerRadius: 8))
//       }
//   }
//   // Uso:
//   AlertBanner(type: .success) {
//       Image(systemName: "checkmark.circle").foregroundStyle(.green)
//       Text("Guardado correctamente")
//   }
//
// EJ 4:
//   struct TypewriterModifier: ViewModifier {
//       let text: String
//       @State private var displayed = ""
//
//       func body(content: Content) -> some View {
//           Text(displayed)
//               .task {
//                   displayed = ""
//                   for char in text {
//                       displayed.append(char)
//                       try? await Task.sleep(for: .milliseconds(50))
//                   }
//               }
//       }
//   }
//   extension View {
//       func typewriter(text: String) -> some View { modifier(TypewriterModifier(text: text)) }
//   }
//
// EJ 5:
//   struct DebugBorderModifier: ViewModifier {
//       @Environment(\.colorScheme) private var colorScheme
//
//       func body(content: Content) -> some View {
//           #if DEBUG
//           let borderColor = colorScheme == .dark
//               ? Color(hue: .random(in: 0...1), saturation: 0.8, brightness: 1.0)
//               : Color(hue: .random(in: 0...1), saturation: 0.8, brightness: 0.6)
//           content.border(borderColor, width: 1)
//           #else
//           content  // en release: sin overhead, el compilador elimina el bloque DEBUG
//           #endif
//       }
//   }
//   extension View {
//       func debugBorder() -> some View { modifier(DebugBorderModifier()) }
//   }
