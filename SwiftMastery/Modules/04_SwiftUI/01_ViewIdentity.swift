// =============================================================================
// MÓDULO 04 · SwiftUI Avanzado — View Identity
// =============================================================================
// THEORY.md → sección "SwiftUI diff engine"
// Prerequisito: 03_PropertyWrappers.swift · conocer @State básico
// Nivel: Intermedio → Senior
// =============================================================================

import SwiftUI


// MARK: - ¿QUÉ es la identidad de una View?
//
// SwiftUI no recrea la UI desde cero en cada render.
// Mantiene un árbol virtual y DIFEREA el nuevo árbol con el anterior.
//
// Para hacer el diff, necesita saber qué View es "la misma" entre renders.
// A eso se llama IDENTIDAD.
//
// Si SwiftUI considera que una View tiene la misma identidad → la ACTUALIZA.
// Si considera que es distinta → DESTRUYE el estado anterior y CREA una nueva.
//
// Esto tiene consecuencias críticas para @State y animaciones.
// Un senior debe entender ambos tipos de identidad.


// MARK: - CONCEPTO 1: Identidad Estructural (por defecto)
//
// SwiftUI asigna identidad según la POSICIÓN en el árbol de vistas.
// Dos vistas del mismo tipo en la misma posición → misma identidad.
// Si cambias el tipo o la posición → SwiftUI destruye y recrea.

struct StructuralIdentityDemo: View {
    @State private var isLoggedIn = false

    var body: some View {
        // ❌ MAL — SwiftUI ve DIFERENTES tipos en cada rama:
        // if isLoggedIn {
        //     WelcomeView()  // SwiftUI destruye y recrea al hacer toggle
        // } else {
        //     LoginView()    // Se pierde todo el estado interno
        // }

        // ✅ BIEN — mismo tipo, misma posición → misma identidad:
        WelcomeOrLoginView(isLoggedIn: isLoggedIn)
            .onTapGesture { isLoggedIn.toggle() }

        // O usar el modificador `.opacity` en lugar de `if/else`:
        // LoginView()
        //   .opacity(isLoggedIn ? 0 : 1)  // misma View, solo cambia opacidad
    }
}

private struct WelcomeOrLoginView: View {
    let isLoggedIn: Bool
    var body: some View {
        Text(isLoggedIn ? "Bienvenido" : "Inicia sesión")
    }
}

private struct LoginView: View {
    var body: some View { Text("Login") }
}

private struct WelcomeView: View {
    var body: some View { Text("Welcome") }
}


// MARK: - CONCEPTO 2: Identidad Explícita con .id()
//
// Puedes FORZAR a SwiftUI a tratar una vista como nueva usando `.id(_:)`.
// Cuando el id cambia → SwiftUI destruye la vista y crea una nueva.
// Útil para: resetear animaciones, forzar reinicialización de @State.

struct ExplicitIdentityDemo: View {
    @State private var refreshToken = UUID()

    var body: some View {
        // Cuando refreshToken cambia, CounterView se reinicia desde cero
        // (su @State interno se destruye)
        CounterView()
            .id(refreshToken)  // identidad explícita

        Button("Resetear contador") {
            refreshToken = UUID()  // nuevo id → SwiftUI destruye y recrea CounterView
        }
    }
}

private struct CounterView: View {
    @State private var count = 0
    var body: some View {
        Text("Contador: \(count)")
            .onTapGesture { count += 1 }
    }
}


// MARK: - CONCEPTO 3: Identidad en ForEach — id: \.self vs Identifiable
//
// ForEach necesita identidad para cada elemento.
// Si los ids se estabilizan → SwiftUI puede ANIMAR inserción/eliminación.
// Si usas índices → SwiftUI no puede distinguir movimiento de eliminación.

struct ForEachIdentityDemo: View {
    @State private var items = ["Manzana", "Banana", "Cereza"]

    var body: some View {
        List {
            // ✅ BIEN — id estable por valor de String
            ForEach(items, id: \.self) { item in
                Text(item)
            }
            .onDelete { indices in
                items.remove(atOffsets: indices)
            }
        }
    }
}

// ✅ MEJOR — modelo propio con id estable
struct FruitItem: Identifiable {
    let id = UUID()
    var name: String
}

struct ForEachIdentifiableDemo: View {
    @State private var fruits = [
        FruitItem(name: "Manzana"),
        FruitItem(name: "Banana"),
    ]

    var body: some View {
        List(fruits) { fruit in
            Text(fruit.name)
        }
        // SwiftUI sabe exactamente qué elemento se movió, insertó o eliminó
    }
}


// MARK: - CONCEPTO 4: AnyView destruye la identidad
//
// AnyView borra el tipo → SwiftUI pierde la identidad estructural.
// No puede hacer diff eficiente → peor rendimiento y pérdida de animaciones.

struct AnyViewProblem: View {
    let isLoggedIn: Bool

    // ❌ MAL — AnyView borra información de tipo
    var bodyBad: some View {
        if isLoggedIn {
            return AnyView(Text("Bienvenido"))
        } else {
            return AnyView(Text("Inicia sesión"))
        }
    }

    // ✅ BIEN — @ViewBuilder mantiene la identidad estructural
    var body: some View {
        if isLoggedIn {
            Text("Bienvenido")
        } else {
            Text("Inicia sesión")
        }
    }
}


// MARK: - CONCEPTO 5: Transiciones y por qué importa la identidad
//
// Las animaciones de transición (insertion/removal) solo funcionan
// cuando SwiftUI puede distinguir que una vista DESAPARECIÓ y otra APARECIÓ.
// Si la identidad no cambia → SwiftUI anima la transición in-place.

struct TransitionDemo: View {
    @State private var showDetail = false

    var body: some View {
        VStack {
            Button("Toggle") { withAnimation { showDetail.toggle() } }

            if showDetail {
                // SwiftUI ve que esta vista aparece/desaparece → aplica transition
                Text("Detalle")
                    .transition(.slide)  // animación de entrada/salida
            }
        }
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum ViewIdentity
// =============================================================================

enum ViewIdentity {

    // MARK: EJ 1 — ⭐⭐ Identidad estructural
    // ¿Cuándo se destruye el @State de CounterView en este código?
    // ¿Cuándo se mantiene?

    struct EJ1View: View {
        @State private var showCounter = false

        var body: some View {
            VStack {
                if showCounter {
                    EJ1Counter()
                }
                Button("Toggle") { showCounter.toggle() }
            }
        }
    }

    struct EJ1Counter: View {
        @State private var count = 0
        var body: some View {
            Text("Count: \(count)")
                .onTapGesture { count += 1 }
        }
    }


    // MARK: EJ 2 — ⭐⭐⭐ Identidad explícita
    // Tienes un formulario con @State interno. El usuario pulsa "Nuevo formulario"
    // y quieres resetear todos los campos. ¿Cómo lo harías con .id()?

    struct EJ2View: View {
        @State private var formKey = 0

        var body: some View {
            VStack {
                // TODO: usa .id(formKey) para resetear el formulario
                EJ2Form()
                Button("Nuevo formulario") {
                    // TODO: cambia formKey para que SwiftUI destruya el formulario
                }
            }
        }
    }

    struct EJ2Form: View {
        @State private var nombre = ""
        @State private var email = ""

        var body: some View {
            VStack {
                TextField("Nombre", text: $nombre)
                TextField("Email", text: $email)
            }
            .padding()
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ ForEach e identidad
    // ¿Qué problema tiene este ForEach? ¿Cómo lo corregirías?

    struct EJ3View: View {
        @State private var numbers = [1, 2, 3, 4, 5]

        var body: some View {
            List {
                ForEach(0..<numbers.count, id: \.self) { index in
                    Text("\(numbers[index])")
                }
                .onDelete { indices in
                    numbers.remove(atOffsets: indices)
                }
            }
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: evitar AnyView
    // Refactoriza este código para eliminar AnyView sin cambiar el comportamiento.

    enum ContentType {
        case text(String)
        case image(String)
        case button(String, () -> Void)
    }

    struct EJ4View: View {
        let content: ContentType

        // ❌ Versión con AnyView — refactoriza esto:
        var body: some View {
            switch content {
            case .text(let str):
                return AnyView(Text(str))
            case .image(let name):
                return AnyView(Image(systemName: name))
            case .button(let title, let action):
                return AnyView(Button(title, action: action))
            }
        }
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: diagnóstico
    // El siguiente código pierde animaciones. ¿Por qué? ¿Cómo lo arreglarías?

    struct EJ5View: View {
        @State private var items: [String] = ["A", "B", "C"]

        var body: some View {
            List {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    Text(item)
                }
                .onDelete { items.remove(atOffsets: $0) }
            }
        }
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   El @State de EJ1Counter se DESTRUYE cada vez que showCounter pasa a false.
//   Cuando showCounter vuelve a true, SwiftUI crea una nueva instancia de EJ1Counter
//   con count = 0.
//   Se MANTIENE mientras showCounter es true (aunque el padre se re-renderice).
//   Regla: if/else en SwiftUI destruye la rama inactiva.
//
// EJ 2: Solución:
//   EJ2Form()
//       .id(formKey)  // identidad explícita
//   Button("Nuevo formulario") {
//       formKey += 1  // cualquier cambio de valor destruye y recrea EJ2Form
//   }
//   Al cambiar formKey, SwiftUI destruye EJ2Form y crea una nueva instancia
//   con nombre = "" y email = "".
//
// EJ 3: Problema — usa índices (0..<count) como id.
//   Cuando eliminas el elemento en índice 0, todos los demás se desplazan.
//   SwiftUI ve que "el item con id 0" cambió de valor, no que desapareció.
//   → no puede animar correctamente la eliminación.
//   Corrección:
//     ForEach(numbers, id: \.self) { number in
//         Text("\(number)")
//     }
//   O mejor, usar un modelo Identifiable con UUID.
//
// EJ 4: Solución sin AnyView usando @ViewBuilder:
//   @ViewBuilder
//   var body: some View {
//       switch content {
//       case .text(let str):   Text(str)
//       case .image(let name): Image(systemName: name)
//       case .button(let title, let action): Button(title, action: action)
//       }
//   }
//   @ViewBuilder convierte el switch en un tipo concreto que SwiftUI puede optimizar.
//
// EJ 5: Problema — usa \.offset (índice) como id en lugar de \.element.
//   Al eliminar "A" (offset 0), "B" pasa a ser offset 0 y "C" offset 1.
//   SwiftUI cree que todos cambiaron de contenido → no puede animar eliminación.
//   Corrección:
//     ForEach(items, id: \.self) { item in Text(item) }
//   O si hay duplicados, usar un modelo Identifiable con UUID estable.
