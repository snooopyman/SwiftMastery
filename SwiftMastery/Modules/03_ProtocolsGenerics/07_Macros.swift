// =============================================================================
// MÓDULO 03 · Protocolos & Generics — Swift Macros
// =============================================================================
// THEORY.md → sección "Macros"
// Prerequisito: 06_ResultBuilders.swift
// Nivel: Senior
// =============================================================================

import Foundation
import Observation


// MARK: - ¿QUÉ SON LAS MACROS EN SWIFT?
//
// Las macros (Swift 5.9+) generan código en tiempo de compilación.
// Son la evolución de los property wrappers y result builders para casos
// donde necesitas generar más código del que estos pueden producir.
//
// Diferencia clave con property wrappers:
//   · Property wrapper → envuelve una propiedad con comportamiento
//   · Macro → GENERA código Swift nuevo (conformances, métodos, propiedades)
//
// Las macros son HIGIÉNICAS: el código generado es visible, no magia oculta.
// Puedes hacer "Expand Macro" en Xcode para ver exactamente qué genera.


// MARK: - CONCEPTO 1: Tipos de macros

// FREESTANDING — se invocan con # y pueden estar en cualquier expresión:
//   #stringify(1 + 2)  → genera ("1 + 2", 3) — el texto y el valor
//   #file, #line, #function — macros del compilador que ya conoces
//   #warning("mensaje") — genera un warning en compilación
//   #error("mensaje")   — genera un error en compilación

// ATTACHED — se invocan con @ y se adjuntan a una declaración:
//   @Observable — adjunta a una clase para generar observation
//   @Model (SwiftData) — adjunta a una clase para persistencia
//   @Test (Swift Testing) — adjunta a una función para marcarla como test


// MARK: - CONCEPTO 2: @Observable por dentro

// Antes de @Observable, necesitabas ObservableObject + @Published:
//
// class OldViewModel: ObservableObject {
//     @Published var name: String = ""
//     @Published var count: Int = 0
// }
//
// Con @Observable (Swift 5.9+ / iOS 17+):

@Observable
class ViewModel {
    var name: String = ""
    var count: Int = 0
    // nonisolated(unsafe) var _name: String = ""  ← generado por la macro
}

// Lo que @Observable genera (expansión de la macro):
//
// class ViewModel {
//     // Para cada var, genera observación automática:
//     @ObservationIgnored private var _name: String = ""
//     var name: String {
//         get {
//             access(keyPath: \.name)    // registra el acceso para tracking
//             return _name
//         }
//         set {
//             withMutation(keyPath: \.name) { _name = newValue }  // notifica cambio
//         }
//     }
//     // + conformance a Observable protocol
//     // + _$observationRegistrar privado
// }
//
// POR QUÉ es mejor que ObservableObject:
//   · Tracking granular: solo re-renderiza las vistas que usan la propiedad cambiada
//   · No necesitas @Published en cada propiedad
//   · Funciona con struct-like classes sin cambios adicionales
//   · Menos boilerplate


// MARK: - CONCEPTO 3: @Model (SwiftData) — macro más compleja

// @Model genera MUCHO más código:
//
// @Model
// class Book {
//     var title: String
//     var author: String
// }
//
// Lo que genera:
//   · Conformance a PersistentModel
//   · Schema automático (nombre de tabla, columnas)
//   · Getters/setters con tracking de cambios para SwiftData
//   · Soporte para relaciones (@Relationship)
//   · Metadata del modelo para migraciones
//
// Sin @Model necesitarías implementar todo esto manualmente — cientos de líneas.


// MARK: - CONCEPTO 4: Freestanding macros — #stringify ejemplo

// El ejemplo canónico de macro freestanding de Apple:
// (requiere declarar la macro en un Swift Package — no compilable standalone)

// @freestanding(expression)
// public macro stringify<T>(_ value: T) -> (T, String) = ...
//
// Uso:
// let (value, code) = #stringify(1 + 2)
// print(value)  // 3
// print(code)   // "1 + 2"
//
// Casos de uso reales:
//   · Logging con código fuente: "ejecutando: \(#stringify(miExpresion))"
//   · Testing: #expect(a == b) — si falla, muestra "a == b" como texto
//   · Validación en compilación: #URL("https://example.com") — error si URL inválida


// MARK: - CONCEPTO 5: Attached macros — roles

// Una macro attached puede tener uno o más roles:
//
// @attached(member) — añade miembros (propiedades, métodos) a la declaración
//   Ejemplo: @Observable añade _$observationRegistrar y los computed properties
//
// @attached(conformance) — añade conformances a protocolos
//   Ejemplo: @Observable añade conformance a Observable
//
// @attached(accessor) — añade getters/setters a propiedades
//   Ejemplo: @Observable modifica cada var para añadir tracking
//
// @attached(memberAttribute) — añade atributos a los miembros
//   Ejemplo: @Observable añade @ObservationIgnored a las stored properties
//
// @attached(peer) — añade declaraciones al mismo scope
//   Ejemplo: generar un tipo complementario junto al original


// MARK: - CONCEPTO 6: Cuándo usar macros vs alternativas

//  ┌─────────────────────────────────────────────────────────────────┐
//  │          Cuándo usar cada herramienta                           │
//  │                                                                 │
//  │  Property Wrapper  → comportamiento en lectura/escritura        │
//  │                       de una propiedad. @Clamped, @UserDefault  │
//  │                                                                 │
//  │  Result Builder    → DSL declarativo, sintaxis de bloque.       │
//  │                       ViewBuilder, ValidationBuilder            │
//  │                                                                 │
//  │  Macro attached    → generar múltiples miembros/conformances    │
//  │                       a partir de una clase/struct. @Observable  │
//  │                                                                 │
//  │  Macro freestanding → transformar expresiones en compilación.   │
//  │                        #stringify, #URL, #expect                │
//  └─────────────────────────────────────────────────────────────────┘


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum Macros
// =============================================================================

enum Macros {

    // MARK: EJ 1 — ⭐⭐ @Observable vs ObservableObject
    // ¿Cuál es la diferencia de rendimiento entre estas dos implementaciones?

    // class OldVM: ObservableObject {
    //     @Published var a: String = ""
    //     @Published var b: Int = 0
    // }
    //
    // @Observable
    // class NewVM {
    //     var a: String = ""
    //     var b: Int = 0
    // }
    //
    // Una vista usa solo `vm.a`. ¿Cuándo se re-renderiza con cada implementación?


    // MARK: EJ 2 — ⭐⭐⭐ Expansión de @Observable
    // Escribe (aproximadamente) qué genera @Observable para esta clase:

    @Observable
    class Counter {
        var value: Int = 0
    }

    // ¿Qué propiedades y métodos genera la macro?


    // MARK: EJ 3 — ⭐⭐⭐ Freestanding vs Attached
    // Clasifica estas macros como freestanding o attached:
    // @Model, #file, @Test, #warning, @Observable, #expect


    // MARK: EJ 4 — ⭐⭐⭐ ¿Por qué macros y no property wrappers?
    // @Observable no podría implementarse como property wrapper. ¿Por qué?
    // ¿Qué hace @Observable que un property wrapper no puede hacer?


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: @Observable y concurrencia
    // ¿Cómo se combina @Observable con @MainActor?
    // ¿Es necesario @MainActor en un @Observable ViewModel? ¿Por qué?

    @Observable
    @MainActor
    class SafeViewModel {
        var title: String = ""
        var items: [String] = []

        func load() async {
            // ¿En qué actor corre este código?
            items = ["a", "b", "c"]
        }
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: OldVM con ObservableObject/@Published:
//        Cualquier cambio en CUALQUIER @Published propiedad notifica a TODOS
//        los suscriptores. Si cambia `b`, una vista que solo usa `a` SE RE-RENDERIZA.
//        Esto es tracking de grano grueso — re-renders innecesarios.
//
//        NewVM con @Observable:
//        El tracking es por propiedad. Si la vista solo accede a `vm.a`,
//        SwiftUI solo la re-renderiza cuando `a` cambia. Cambiar `b` no la toca.
//        Tracking de grano fino — renders mínimos y eficientes.
//
// EJ 2: @Observable genera aproximadamente:
//   class Counter {
//       @ObservationIgnored private var _value: Int = 0
//       var value: Int {
//           get { access(keyPath: \.value); return _value }
//           set { withMutation(keyPath: \.value) { _value = newValue } }
//       }
//       private let _$observationRegistrar = ObservationRegistrar()
//       // + conformance a Observable
//   }
//
// EJ 3:
//   Attached: @Model, @Test, @Observable
//   Freestanding: #file, #warning, #expect
//
// EJ 4: Un property wrapper solo puede modificar UNA propiedad.
//        @Observable necesita:
//        · Modificar TODAS las propiedades (añadir tracking a cada una)
//        · Añadir NUEVAS propiedades (_$observationRegistrar)
//        · Añadir conformance a Observable (protocolo)
//        · Añadir métodos (access, withMutation)
//        Un property wrapper no puede generar conformances ni nuevos miembros.
//        Solo puede envolver el get/set de una propiedad específica.
//
// EJ 5: @Observable + @MainActor es el patrón recomendado para ViewModels en SwiftUI.
//        @MainActor garantiza que todas las propiedades y métodos corren en el main thread.
//        En SafeViewModel: load() corre en @MainActor — puedes mutar `items` directamente.
//        ¿Es necesario? No obligatorio, pero sí recomendado para ViewModels que
//        actualizan UI. Sin @MainActor tendrías que usar await MainActor.run { } manualmente.
//        Con @MainActor el compilador lo garantiza y el código es más limpio.
