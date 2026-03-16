// =============================================================================
// MÓDULO 03 · Protocolos & Generics — Result Builders
// =============================================================================
// THEORY.md → sección "Result Builders"
// Prerequisito: 05_PropertyWrappers.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation
import SwiftUI


// MARK: - ¿QUÉ ES UN RESULT BUILDER?
//
// Un result builder permite crear un DSL (Domain Specific Language) en Swift.
// Es el mecanismo que hace que SwiftUI body funcione así:
//
//   var body: some View {
//       VStack {
//           Text("Hola")
//           Image("foto")
//           Button("OK") { }
//       }
//   }
//
// Sin result builder, tendrías que escribir:
//   VStack(content: [Text("Hola"), Image("foto"), Button("OK") { }])
//
// El compilador transforma el bloque de código en llamadas a métodos del builder.
// ViewBuilder es el result builder que usa SwiftUI.


// MARK: - CONCEPTO 1: Result builder mínimo

// Un result builder necesita al menos buildBlock():
@resultBuilder
struct StringBuilder {
    // buildBlock recibe N componentes y los combina en uno:
    static func buildBlock(_ components: String...) -> String {
        components.joined(separator: " ")
    }
}

// Ahora puedes usar @StringBuilder para transformar bloques:
@StringBuilder
func greeting() -> String {
    "Hola"
    "mundo"
    "desde Swift"
}
// greeting() → "Hola mundo desde Swift"
// El compilador transforma el bloque en:
// StringBuilder.buildBlock("Hola", "mundo", "desde Swift")


// MARK: - CONCEPTO 2: buildOptional y buildEither — soporte para if/else

@resultBuilder
struct HTMLBuilder {
    static func buildBlock(_ components: String...) -> String {
        components.joined(separator: "\n")
    }

    // Permite `if condition { ... }` sin else:
    static func buildOptional(_ component: String?) -> String {
        component ?? ""
    }

    // Permite `if condition { ... } else { ... }`:
    static func buildEither(first component: String) -> String { component }
    static func buildEither(second component: String) -> String { component }
}

@HTMLBuilder
func buildPage(isAdmin: Bool) -> String {
    "<html>"
    if isAdmin {
        "<admin-panel />"  // buildOptional o buildEither
    } else {
        "<user-panel />"
    }
    "</html>"
}


// MARK: - CONCEPTO 3: buildArray — soporte para for loops

@resultBuilder
struct ListBuilder {
    static func buildBlock(_ components: String...) -> String {
        components.joined(separator: "\n")
    }

    // Permite `for item in items { ... }`:
    static func buildArray(_ components: [String]) -> String {
        components.joined(separator: "\n")
    }

    static func buildExpression(_ expression: String) -> String { expression }
}

@ListBuilder
func buildList(items: [String]) -> String {
    "Lista:"
    for item in items {
        "  · \(item)"  // buildArray transforma el for loop
    }
}


// MARK: - CONCEPTO 4: ViewBuilder por dentro

// ViewBuilder es el result builder de SwiftUI. Su firma simplificada:
//
// @resultBuilder
// public struct ViewBuilder {
//     public static func buildBlock() -> EmptyView
//     public static func buildBlock<C: View>(_ c: C) -> C
//     public static func buildBlock<C0: View, C1: View>(_ c0: C0, _ c1: C1) -> TupleView<(C0, C1)>
//     // ... hasta 10 vistas
//     public static func buildOptional<C: View>(_ c: C?) -> C?
//     public static func buildEither<T: View, F: View>(first: T) -> _ConditionalContent<T, F>
//     public static func buildEither<T: View, F: View>(second: F) -> _ConditionalContent<T, F>
// }
//
// Por eso los VStack, HStack, etc. tienen @ViewBuilder en su content closure:
// struct VStack<Content: View>: View {
//     init(@ViewBuilder content: () -> Content)
// }


// MARK: - CONCEPTO 5: Crear tu propio ViewBuilder-like

// Un result builder para construir una lista de validaciones:

struct ValidationResult {
    let isValid: Bool
    let message: String
}

@resultBuilder
struct ValidationBuilder {
    static func buildBlock(_ results: ValidationResult...) -> [ValidationResult] {
        results
    }

    static func buildOptional(_ result: [ValidationResult]?) -> [ValidationResult] {
        result ?? []
    }
}

func validate(
    @ValidationBuilder rules: () -> [ValidationResult]
) -> Bool {
    let results = rules()
    results.forEach {
        if !$0.isValid { print("❌ \($0.message)") }
    }
    return results.allSatisfy { $0.isValid }
}

func demoValidation(username: String, password: String) -> Bool {
    validate {
        ValidationResult(
            isValid: username.count >= 3,
            message: "Username debe tener al menos 3 caracteres"
        )
        ValidationResult(
            isValid: password.count >= 8,
            message: "Password debe tener al menos 8 caracteres"
        )
        ValidationResult(
            isValid: password.contains(where: { $0.isNumber }),
            message: "Password debe contener al menos un número"
        )
    }
}


// MARK: - CONCEPTO 6: ¿Cuándo crear un result builder?

// ✅ Cuando tienes un DSL donde el orden importa y los elementos son homogéneos
// ✅ Cuando quieres sintaxis declarativa que sea más legible que arrays/closures
// ✅ Para APIs de configuración (routing, validación, pipelines)
//
// ❌ No para lógica de negocio normal — es azúcar sintáctico, no lógica
// ❌ No cuando un array o variadic parameter es suficiente
// ❌ No cuando complica más de lo que simplifica


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum ResultBuilders
// =============================================================================

enum ResultBuilders {

    // MARK: EJ 1 — ⭐⭐ Transformación del compilador
    // ¿Cómo transforma el compilador este bloque @StringBuilder?
    // Escribe el código equivalente sin el result builder.

    @StringBuilder
    static func ej1() -> String {
        "Uno"
        "Dos"
        "Tres"
    }


    // MARK: EJ 2 — ⭐⭐⭐ ¿Por qué TupleView?
    // En SwiftUI, ¿por qué VStack<TupleView<(Text, Image)>> y no VStack<[any View]>?
    // ¿Qué ventaja tiene TupleView?


    // MARK: EJ 3 — ⭐⭐⭐ Implementa @MarkdownBuilder
    // Crea un result builder que convierta strings en una lista Markdown.
    // Uso: cada string en el bloque se convierte en "- string".

    @resultBuilder
    struct MarkdownBuilder {
        static func buildBlock(_ items: String...) -> String {
            items.map { "- \($0)" }.joined(separator: "\n")
        }
    }

    @MarkdownBuilder
    static func ej3() -> String {
        "Primer punto"
        "Segundo punto"
        "Tercer punto"
    }


    // MARK: EJ 4 — ⭐⭐⭐ if en result builder
    // ¿Por qué este código NO compila con el StringBuilder básico del concepto 1?
    // ¿Qué método del builder necesita implementarse?

    // @StringBuilder
    // func ej4(showExtra: Bool) -> String {
    //     "Siempre"
    //     if showExtra { "Extra" }  // ❌
    // }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: Router con result builder
    // Diseña un result builder para un sistema de rutas HTTP simple.
    // Debe permitir:
    //   Router {
    //       Route("/home") { HomeHandler() }
    //       Route("/profile") { ProfileHandler() }
    //   }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Transformación del compilador:
//   static func ej1() -> String {
//       return StringBuilder.buildBlock("Uno", "Dos", "Tres")
//   }
//   → "Uno Dos Tres"
//
// EJ 2: TupleView preserva el tipo exacto de cada vista.
//        Con [any View], SwiftUI pierde la información de tipo → no puede hacer
//        diff eficiente → destruye y recrea vistas innecesariamente.
//        Con TupleView<(Text, Image)>, SwiftUI sabe exactamente qué hay en cada
//        posición → diff O(n) → actualizaciones mínimas → mejor rendimiento.
//        Además, [any View] causaría heap allocation para cada elemento.
//
// EJ 3: ej3() → "- Primer punto\n- Segundo punto\n- Tercer punto"
//
// EJ 4: Necesita buildOptional(_ component: String?) -> String.
//        Sin buildOptional, el compilador no sabe qué hacer con la rama opcional
//        del if (cuando showExtra es false, no hay valor).
//        Con buildOptional, el compilador transforma:
//        if showExtra { "Extra" }
//        en:
//        StringBuilder.buildOptional(showExtra ? "Extra" : nil)
//
// EJ 5: Diseño del Router:
//   struct Route {
//       let path: String
//       let handler: any Handler
//   }
//   @resultBuilder
//   struct RouterBuilder {
//       static func buildBlock(_ routes: Route...) -> [Route] { Array(routes) }
//   }
//   struct Router {
//       let routes: [Route]
//       init(@RouterBuilder content: () -> [Route]) {
//           self.routes = content()
//       }
//   }
