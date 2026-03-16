// =============================================================================
// MÓDULO 03 · Protocolos & Generics — Protocolos
// =============================================================================
// THEORY.md → sección "Protocolos"
// Prerequisito: 01_TypeSystem completo
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿POR QUÉ EXISTEN LOS PROTOCOLOS?
//
// En OOP clásico, el polimorfismo se consigue con herencia de clases.
// Problema: Swift tiene structs y enums que NO pueden heredar.
// Solución: protocolos — definen COMPORTAMIENTO sin imponer jerarquía.
//
// Un protocolo es un contrato: "cualquier tipo que lo conforme
// garantiza tener estos métodos y propiedades".
//
// Swift es un lenguaje "Protocol-Oriented" — Apple recomienda
// modelar con protocolos antes que con herencia de clases.


// MARK: - CONCEPTO 1: Declaración y conformance básica

protocol Drawable {
    var area: Double { get }          // propiedad — solo lectura mínima
    var perimeter: Double { get }
    func draw() -> String
}

// Struct conformando un protocolo:
struct Circle: Drawable {
    let radius: Double

    var area: Double { .pi * radius * radius }
    var perimeter: Double { 2 * .pi * radius }
    func draw() -> String { "⬤ radio: \(radius)" }
}

struct Rectangle: Drawable {
    let width: Double
    let height: Double

    var area: Double { width * height }
    var perimeter: Double { 2 * (width + height) }
    func draw() -> String { "▬ \(width)x\(height)" }
}

// Una función que acepta CUALQUIER Drawable — polimorfismo sin herencia:
func printInfo(_ shape: any Drawable) {
    print(shape.draw(), "área:", shape.area)
}


// MARK: - CONCEPTO 2: Default implementations — extensiones de protocolo

protocol Greetable {
    var name: String { get }
    func greet() -> String
}

// Implementación por defecto — el tipo puede sobreescribirla o no:
extension Greetable {
    func greet() -> String {
        "Hola, soy \(name)"  // implementación por defecto
    }
}

struct SpanishUser: Greetable {
    let name: String
    // No implementa greet() — usa la por defecto
}

struct FrenchUser: Greetable {
    let name: String
    func greet() -> String { "Bonjour, je suis \(name)" }  // sobreescribe
}

// POR QUÉ es poderoso: puedes añadir comportamiento a TODOS los conformantes
// sin tocar ninguno de ellos. Esto es el "Open/Closed Principle" en Swift.


// MARK: - CONCEPTO 3: Protocol composition — & combina protocolos

protocol Identifiable {
    var id: String { get }
}

protocol Persistable {
    func save() async throws
}

// Un tipo puede conformar múltiples protocolos:
struct User: Identifiable, Persistable, Greetable {
    let id: String
    let name: String

    func save() async throws {
        // persiste en base de datos
    }
}

// Una función puede requerir AMBOS protocolos con &:
func syncToCloud(_ item: some Identifiable & Persistable) async throws {
    print("Sincronizando \(item.id)")
    try await item.save()
}

// POR QUÉ: evita crear un protocolo "mega" que combine todo.
// Mantiene protocolos pequeños y componibles (Interface Segregation Principle).


// MARK: - CONCEPTO 4: Protocol witness table — cómo funciona el polimorfismo

// Cuando usas `any Drawable`, Swift crea una "existential container":
//   ┌──────────────────────────────────────┐
//   │  Existential Container (any Drawable) │
//   │  · valor (inline si ≤3 words, sino heap)│
//   │  · puntero a witness table           │
//   └──────────────────────────────────────┘
//
// Witness table: tabla de punteros a funciones — una por cada método del protocolo.
// Cuando llamas shape.draw(), Swift busca en la witness table cuál función llamar.
//
// Esto tiene un coste:
//   · Indirección adicional (puntero a tabla)
//   · El valor puede acabar en el heap (si > 3 words)
//   · El compilador NO puede hacer inline ni optimizaciones estáticas
//
// Con `some Drawable` (opaque type), el tipo es conocido en compilación —
// no hay witness table, el compilador puede optimizar. Ver 03_SomeVsAny.swift.


// MARK: - CONCEPTO 5: Retroactive conformance — extender tipos que no controlas

// Puedes hacer que tipos existentes conformen tus protocolos:
extension Int: Drawable {
    var area: Double { Double(self * self) }
    var perimeter: Double { Double(4 * self) }
    func draw() -> String { "■ lado: \(self)" }
}

// CUIDADO: retroactive conformance de tipos de otros módulos puede causar
// conflictos si otro módulo hace lo mismo. Swift 5.7 añadió warnings para esto.
// Solución: usar un wrapper type en lugar de retroactive conformance.


// MARK: - CONCEPTO 6: Protocolos con herencia

protocol Shape: Drawable {
    var numberOfSides: Int { get }
}

// Shape hereda Drawable — cualquier Shape también es Drawable.
// El conformante debe implementar AMBOS.
struct Triangle: Shape {
    let side: Double
    var numberOfSides: Int { 3 }
    var area: Double { (sqrt(3) / 4) * side * side }
    var perimeter: Double { 3 * side }
    func draw() -> String { "▲ lado: \(side)" }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum Protocols
// =============================================================================

enum Protocols {

    // MARK: EJ 1 — ⭐⭐ Protocol vs herencia
    // ¿Por qué este código falla? ¿Cómo lo arreglarías con un protocolo?

    // class Animal {
    //     func sound() -> String { "" }
    // }
    // struct Dog: Animal { ... }  // ❌ struct no puede heredar de clase


    // MARK: EJ 2 — ⭐⭐ Default implementation
    // ¿Qué imprime cada llamada? ¿Por qué B no usa la implementación por defecto?

    protocol Describable {
        var title: String { get }
        func describe() -> String
    }

    // extension Describable {
    //     func describe() -> String { "Soy \(title)" }
    // }

    struct A: Describable {
        let title = "A"
    }

    struct B: Describable {
        let title = "B"
        func describe() -> String { "B personalizado" }
    }

    // print(A().describe())  // ¿qué imprime?
    // print(B().describe())  // ¿qué imprime?


    // MARK: EJ 3 — ⭐⭐⭐ Protocol composition
    // Implementa una función `registerAndSave` que acepte
    // solo tipos que sean a la vez Identifiable y Persistable.

    static func registerAndSave(_ item: some Identifiable & Persistable) async throws {
        // Tu implementación aquí
    }


    // MARK: EJ 4 — ⭐⭐⭐ Extender protocolo con restricción
    // ¿Qué hace esta extensión? ¿A quién aplica y a quién no?

    // extension Collection where Element: Comparable {
    //     func minAndMax() -> (Element, Element)? {
    //         guard !isEmpty else { return nil }
    //         return (self.min()!, self.max()!)
    //     }
    // }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: diseña con protocolos
    // Tienes una app con múltiples tipos de notificaciones:
    // PushNotification, EmailNotification, SMSNotification.
    // Diseña un sistema con protocolos que permita:
    // · Enviar cualquier notificación con una sola función
    // · Algunas notificaciones pueden ser programadas (scheduled)
    // · Algunas pueden ser canceladas
    // Sin usar herencia de clases.

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: En Swift, los structs no pueden heredar de clases.
//        La herencia es solo para clases. Solución con protocolo:
//        protocol Animal { func sound() -> String }
//        struct Dog: Animal { func sound() -> String { "Woof" } }
//        Ahora Dog puede ser struct Y conformar el contrato de Animal.
//
// EJ 2: A().describe() → "Soy A" (usa la default implementation)
//        B().describe() → "B personalizado" (sobreescribe la default)
//        La default implementation se usa cuando el tipo NO define el método.
//        Si lo define, su versión tiene prioridad.
//
// EJ 3:
//   static func registerAndSave(_ item: some Identifiable & Persistable) async throws {
//       print("Registrando: \(item.id)")
//       try await item.save()
//   }
//   `some` garantiza un tipo concreto en compilación (más eficiente que `any`).
//
// EJ 4: La extensión añade `minAndMax()` SOLO a Collections cuyo Element
//        es Comparable. [Int], [String] la tienen. [UIView] no.
//        Esto es "conditional conformance" — comportamiento condicional según el tipo.
//        Es una de las herramientas más poderosas de Swift.
//
// EJ 5: Diseño:
//   protocol Notifiable {
//       var recipient: String { get }
//       func send() async throws
//   }
//   protocol Schedulable {
//       func schedule(at date: Date) async throws
//   }
//   protocol Cancellable {
//       func cancel() async throws
//   }
//   struct PushNotification: Notifiable { ... }
//   struct EmailNotification: Notifiable, Schedulable, Cancellable { ... }
//   struct SMSNotification: Notifiable, Schedulable { ... }
//
//   func deliver(_ notification: some Notifiable) async throws {
//       try await notification.send()
//   }
//   Protocolos pequeños y componibles — cada tipo adopta solo lo que necesita.
