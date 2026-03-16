// =============================================================================
// MÓDULO 03 · Protocolos & Generics — some vs any
// =============================================================================
// THEORY.md → sección "some vs any"
// Prerequisito: 02_AssociatedTypes.swift
// Nivel: Intermedio → Senior (pregunta GARANTIZADA en entrevistas Swift modernas)
// =============================================================================

import Foundation


// MARK: - ¿POR QUÉ EXISTEN `some` Y `any`?
//
// Antes de Swift 5.7, usar un protocolo como tipo era ambiguo:
//   var shape: Drawable   ← ¿tipo existencial o tipo opaco?
//
// Swift 5.7 obligó a ser explícito:
//   var shape: any Drawable   ← existencial (cualquier tipo en runtime)
//   var shape: some Drawable  ← opaco (un tipo fijo, conocido en compilación)
//
// Son dos mecanismos completamente distintos con trade-offs opuestos.


// MARK: - CONCEPTO 1: `any` — Existential type (tipo existencial)

// `any` significa: "puede ser CUALQUIER tipo que conforme el protocolo, en runtime".
// Swift crea un "existential container" — una caja que envuelve el valor real.
//
// Existential container internamente:
//   ┌────────────────────────────────────┐
//   │  value buffer (3 words inline)     │  ← el valor (o puntero si > 3 words)
//   │  type metadata pointer             │  ← qué tipo concreto hay dentro
//   │  witness table pointer(s)          │  ← dónde están los métodos
//   └────────────────────────────────────┘
//
// Overhead:
//   · Allocación en heap si el valor > 3 words
//   · Dispatch indirecto (witness table lookup en cada llamada)
//   · El compilador NO puede optimizar — el tipo es desconocido hasta runtime

protocol Drawable {
    func draw() -> String
}

struct Circle: Drawable {
    let radius: Double
    func draw() -> String { "⬤ r=\(radius)" }
}

struct Square: Drawable {
    let side: Double
    func draw() -> String { "■ l=\(side)" }
}

// `any Drawable` — el tipo puede cambiar, puede mezclar Circle y Square:
var shapes: [any Drawable] = [Circle(radius: 5), Square(side: 3)]
// ✅ Heterogeneidad — distintos tipos en el mismo array


// MARK: - CONCEPTO 2: `some` — Opaque type (tipo opaco)

// `some` significa: "hay UN tipo concreto fijo, pero no lo revelo al exterior".
// El compilador sabe exactamente qué tipo es — solo está "oculto" al caller.
//
// Sin overhead de existential:
//   · El tipo real se resuelve en compilación
//   · Dispatch estático — el compilador puede hacer inline
//   · Sin allocación en heap extra
//   · El compilador puede optimizar agresivamente

// En retorno de función — el tipo concreto no cambia entre llamadas:
func makeShape(isCircle: Bool) -> some Drawable {
    // ❌ ERROR: el tipo de retorno debe ser SIEMPRE el mismo
    // if isCircle { return Circle(radius: 1) } else { return Square(side: 1) }

    // ✅ Siempre devuelve Circle — el tipo opaco es Circle, aunque no lo veas:
    return Circle(radius: 1)
}

// En parámetros — equivalente a un generic implícito:
func render(_ shape: some Drawable) -> String {
    // Dentro, el compilador sabe el tipo exacto — optimización posible
    shape.draw()
}
// render(Circle(radius: 3))  ← el compilador genera una versión especializada para Circle
// render(Square(side: 2))    ← genera otra versión para Square


// MARK: - CONCEPTO 3: Tabla comparativa

//  ┌──────────────────────────────────────────────────────────────────────┐
//  │                    some vs any                                        │
//  │                                                                       │
//  │  some (opaque)                    any (existential)                   │
//  │  · Tipo fijo en compilación       · Tipo variable en runtime          │
//  │  · Dispatch estático              · Dispatch dinámico (witness table) │
//  │  · Sin heap extra                 · Posible allocación en heap        │
//  │  · Compilador puede optimizar     · Sin optimización posible          │
//  │  · Un solo tipo concreto          · Tipos heterogéneos                │
//  │  · Más rápido                     · Más flexible                      │
//  │                                                                       │
//  │  Usa some cuando:                 Usa any cuando:                     │
//  │  · Siempre el mismo tipo          · Mezclas tipos distintos           │
//  │  · Rendimiento importa            · Necesitas array/colección mixta   │
//  │  · Código nuevo Swift 5.7+        · El tipo puede cambiar en runtime  │
//  └──────────────────────────────────────────────────────────────────────┘


// MARK: - CONCEPTO 4: `some` en SwiftUI — por qué body es `some View`

// En SwiftUI, el body de una View es `some View`:
//   var body: some View { Text("Hola") }
//
// ¿Por qué some y no any?
//   · El diff engine de SwiftUI necesita conocer el tipo EXACTO para comparar
//   · Con `any View`, SwiftUI no puede saber si cambió el tipo entre renders
//   · Con `some View`, el tipo es fijo — SwiftUI puede hacer el diff eficientemente
//
// ¿Por qué no escribimos el tipo concreto (Text, VStack, etc.)?
//   · El tipo real de un body complejo sería inmenso:
//     VStack<TupleView<(Text, Divider, HStack<TupleView<(Image, Text)>>)>>
//   · `some View` oculta esa complejidad sin perder type safety


// MARK: - CONCEPTO 5: Limitaciones de `some`

// some en parámetro NO puede almacenarse con tipo diferente:
func demoSomeLimitation() {
    var shape: some Drawable = Circle(radius: 1)
    shape = Circle(radius: 2)   // ✅ mismo tipo concreto
    // shape = Square(side: 1)  // ❌ ERROR: Square no es el tipo opaco (Circle)
}

// some en retorno debe devolver SIEMPRE el mismo tipo:
// func badReturn(_ flag: Bool) -> some Drawable {
//     if flag { return Circle(radius: 1) }  // ❌
//     else    { return Square(side: 1) }    // ❌ — tipos distintos
// }

// Para retornos heterogéneos, usa any:
func goodReturn(_ flag: Bool) -> any Drawable {
    if flag { return Circle(radius: 1) }
    else    { return Square(side: 1) }  // ✅
}


// MARK: - CONCEPTO 6: `any` con PAT — limitaciones

protocol Container<Item> {
    associatedtype Item
    func get() -> Item?
}

// any Container sin constrainar el associated type — muy limitado:
// func process(_ c: any Container) { }  // no sabes qué devuelve get()

// Con primary associated type (Swift 5.7+) puedes constrainar:
func processIntContainer(_ c: any Container<Int>) {
    let value: Int? = c.get()  // ✅ el compilador sabe que Item es Int
    _ = value
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum SomeVsAny
// =============================================================================

enum SomeVsAny {

    // MARK: EJ 1 — ⭐⭐ ¿some o any?
    // ¿Cuál es el error en cada línea?

    // var a: some Drawable = Circle(radius: 1)
    // a = Square(side: 2)  // ❌ — ¿por qué?

    // var shapes: [some Drawable] = []  // ❌ — ¿por qué?


    // MARK: EJ 2 — ⭐⭐⭐ ¿Qué devuelve esta función?
    // ¿Compila? ¿Cuál es el tipo opaco real?

    static func makeDrawable() -> some Drawable {
        Circle(radius: 42)
    }

    // ¿Puedes llamar makeDrawable() dos veces y comparar los resultados?
    // ¿Por qué sí o por qué no?


    // MARK: EJ 3 — ⭐⭐⭐ Rendimiento
    // ¿Cuál de estas dos funciones es más eficiente? ¿Por qué?

    static func renderA(_ shape: some Drawable) -> String { shape.draw() }
    static func renderB(_ shape: any Drawable) -> String { shape.draw() }


    // MARK: EJ 4 — ⭐⭐⭐ SwiftUI
    // ¿Por qué SwiftUI usa `some View` en lugar de `any View` para body?
    // ¿Qué problema causaría usar `any View`?


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: elige el tipo correcto
    // Para cada caso, elige some, any, o un generic. Justifica.
    //
    // A) Una función que acepta una lista de figuras de tipos mixtos
    // B) El tipo de retorno de una factory que siempre devuelve Circle
    // C) Una función que serializa cualquier Codable
    // D) Una propiedad que puede cambiar entre Rectangle y Circle en runtime

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   `some Drawable` fija el tipo a Circle en la declaración.
//   Intentar asignar Square es un error — el tipo opaco ya está resuelto.
//   [some Drawable] es inválido — un array necesita que todos los elementos
//   sean del mismo tipo opaco, pero no hay forma de expresar eso con some.
//   Usa [any Drawable] para arrays heterogéneos.
//
// EJ 2: Compila. El tipo opaco real es Circle (el compilador lo sabe).
//        Al caller, makeDrawable() devuelve "algo que es Drawable" — no Circle.
//        No puedes comparar dos resultados con == a menos que Drawable: Equatable,
//        pero el compilador sí sabe que son ambos Circle internamente.
//
// EJ 3: renderA es más eficiente.
//        some Drawable → dispatch estático, el compilador puede especializar.
//        any Drawable → witness table lookup, posible heap allocation.
//        Para valores pequeños (Circle: 8 bytes), la diferencia es mínima.
//        Para tipos grandes o llamadas en hot path, some es claramente mejor.
//
// EJ 4: SwiftUI usa `some View` porque el diff engine necesita el tipo exacto.
//        Con `any View`, dos renders distintos podrían tener tipos completamente
//        distintos y SwiftUI no podría hacer diff eficiente — destruiría y recrearía
//        vistas innecesariamente. `some View` garantiza que el tipo no cambia
//        entre renders, permitiendo diff O(n) en lugar de destruir todo.
//
// EJ 5:
//   A) func render(_ shapes: [any Drawable]) — any porque son tipos mixtos
//   B) func makeCircle() -> some Drawable — some porque siempre es Circle
//   C) func serialize<T: Codable>(_ value: T) — generic, más eficiente que any
//   D) var shape: any Drawable — any porque el tipo cambia en runtime
