// =============================================================================
// MÓDULO 04 · SwiftUI Avanzado — Performance
// =============================================================================
// THEORY.md → sección "SwiftUI rendering" y "Equatable"
// Prerequisito: 01_ViewIdentity.swift · 03_Observable.swift
// Nivel: Senior
// =============================================================================

import SwiftUI


// MARK: - ¿CUÁNDO re-renderiza SwiftUI?
//
// SwiftUI re-evalúa `body` cuando:
//   1. Un @State que la View lee cambia
//   2. Un @Binding que la View lee cambia
//   3. Un @Environment que la View lee cambia
//   4. Un @Observable del que la View leyó propiedades tiene cambios en esas propiedades
//   5. El padre se re-renderiza Y los inputs del hijo cambian
//
// Re-evaluar body ≠ redibuja la UI.
// SwiftUI hace diff del resultado y solo aplica los cambios mínimos al render tree.
// Pero evaluar body tiene un coste — y si es frecuente, afecta al rendimiento.
//
// Objetivo: minimizar re-evaluaciones innecesarias de body.


// MARK: - CONCEPTO 1: Equatable Views — evitar re-renders cuando los inputs no cambian
//
// Por defecto, si el padre se re-renderiza, los hijos también se re-evalúan
// aunque sus inputs no hayan cambiado.
//
// Adoptando Equatable, SwiftUI puede SALTARSE la re-evaluación si los inputs son iguales.

// Sin Equatable — se re-evalúa aunque item no cambie:
struct ItemRowView: View {
    let item: String
    var body: some View {
        Text(item)
    }
}

// Con Equatable — se salta la re-evaluación si item es el mismo:
struct ItemRowEquatableView: View, Equatable {
    let item: String

    // SwiftUI usa == para saber si necesita re-evaluar body
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.item == rhs.item
    }

    var body: some View {
        Text(item)
    }
}

// Alternativa: .equatable() modifier (más flexible):
struct ItemRowWithModifier: View {
    let item: String
    var body: some View {
        Text(item)
    }
}

struct ParentListView: View {
    @State private var items = ["A", "B", "C"]
    @State private var unrelatedState = 0

    var body: some View {
        VStack {
            Button("Cambiar unrelated") { unrelatedState += 1 }
            ForEach(items, id: \.self) { item in
                // .equatable() → si item no cambió, SwiftUI no re-evalúa el body
                ItemRowWithModifier(item: item).equatable()
            }
        }
    }
}


// MARK: - CONCEPTO 2: Lists de gran tamaño — lazy rendering
//
// List y LazyVStack son LAZY: solo renderizan las celdas visibles.
// VStack renderiza TODOS los elementos aunque no sean visibles.
// En listas de miles de elementos, esto es crítico.

struct LargeListDemo: View {
    let items = Array(0..<10_000)

    var body: some View {
        // ✅ Lazy — solo crea Views para las filas visibles:
        List(items, id: \.self) { item in
            HeavyRowView(item: item)  // se crea y destruye según scrolling
        }

        // ❌ Para listas grandes — crea TODAS las Views inmediatamente:
        // ScrollView {
        //     VStack {
        //         ForEach(items, id: \.self) { item in
        //             HeavyRowView(item: item)  // 10.000 Views instanciadas
        //         }
        //     }
        // }

        // ✅ LazyVStack — si necesitas más control que List:
        // ScrollView {
        //     LazyVStack {
        //         ForEach(items, id: \.self) { HeavyRowView(item: $0) }
        //     }
        // }
    }
}

private struct HeavyRowView: View {
    let item: Int
    var body: some View { Text("Item \(item)") }
}


// MARK: - CONCEPTO 3: task() vs onAppear() para trabajo async
//
// onAppear es síncrono y corre en @MainActor.
// task() gestiona el ciclo de vida de una Task ligada a la View:
//   · Se cancela automáticamente cuando la View desaparece
//   · No bloquea el main thread
//   · El mejor lugar para cargar datos

struct DataLoadingView: View {
    @State private var items: [String] = []
    @State private var isLoading = false

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
            } else {
                List(items, id: \.self) { Text($0) }
            }
        }
        // ✅ task() — Task cancelada automáticamente si la View desaparece:
        .task {
            isLoading = true
            items = await loadItems()
            isLoading = false
        }
        // Vs. onAppear — no gestiona cancelación ni ciclo de vida:
        // .onAppear { Task { items = await loadItems() } }
    }

    func loadItems() async -> [String] {
        try? await Task.sleep(for: .seconds(1))
        return ["Item 1", "Item 2", "Item 3"]
    }
}


// MARK: - CONCEPTO 4: drawingGroup() — rasterización de vistas complejas
//
// drawingGroup() flatteniza un árbol de vistas en una sola imagen rasterizada.
// Metal renderiza la imagen de golpe en lugar de por capas.
// Útil para vistas con muchas capas de efectos (sombras, blur, gradientes).

struct ComplexOverlayView: View {
    let items: [Int]

    var body: some View {
        ZStack {
            ForEach(items, id: \.self) { item in
                Circle()
                    .fill(Color(hue: Double(item) / Double(items.count), saturation: 0.7, brightness: 0.8))
                    .frame(width: 20, height: 20)
                    .offset(x: CGFloat(item * 5), y: CGFloat(item * 3))
                    .shadow(radius: 3)
            }
        }
        // drawingGroup() → renderiza todo como una imagen Metal, mucho más rápido
        // que renderizar cada Circle con su sombra por separado.
        .drawingGroup()
    }
}


// MARK: - CONCEPTO 5: TimelineView — animaciones eficientes basadas en tiempo
//
// Para animaciones que necesitan actualizarse continuamente (reloj, progreso),
// TimelineView es más eficiente que un Timer porque SwiftUI controla los frames.

struct ClockView: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            // Solo esta subview se actualiza en cada frame
            // El resto de la UI permanece estática
            AnalogClock(date: timeline.date)
        }
    }
}

private struct AnalogClock: View {
    let date: Date

    var body: some View {
        let calendar = Calendar.current
        let seconds = Double(calendar.component(.second, from: date))
        let minutes = Double(calendar.component(.minute, from: date)) + seconds / 60

        ZStack {
            Circle().stroke(.gray, lineWidth: 2).frame(width: 100, height: 100)
            // Manecilla de segundos:
            Rectangle()
                .fill(.red)
                .frame(width: 1, height: 40)
                .rotationEffect(.degrees(seconds / 60 * 360))
            // Manecilla de minutos:
            Rectangle()
                .fill(.black)
                .frame(width: 2, height: 30)
                .rotationEffect(.degrees(minutes / 60 * 360))
        }
    }
}


// MARK: - CONCEPTO 6: Evitar capturas innecesarias en closures de View

// ❌ MAL — captura `self` (la View completa) en la closure:
struct ProblematicView: View {
    @State private var items = ["A", "B", "C"]
    @State private var count = 0

    var body: some View {
        List(items, id: \.self) { item in
            // Esta closure captura `self` → re-evalúa toda la closure
            // aunque `count` no afecte a la visualización del item
            Text("\(item) — total: \(count)")
        }
    }
}

// ✅ BIEN — extraer el dato necesario antes del ForEach:
struct ImprovedView: View {
    @State private var items = ["A", "B", "C"]
    @State private var count = 0

    var body: some View {
        let countCopy = count  // solo lo que necesitamos
        List(items, id: \.self) { item in
            Text("\(item) — total: \(countCopy)")
        }
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum PerformanceModule
// =============================================================================

enum PerformanceModule {

    // MARK: EJ 1 — ⭐⭐ Identificar re-renders innecesarios
    // ¿Qué Views se re-renderizan cuando cambia `counter`?
    // ¿Cómo reducirías los renders innecesarios?

    struct EJ1ParentView: View {
        @State private var counter = 0
        @State private var username = "Ana"

        var body: some View {
            VStack {
                EJ1CounterView(counter: counter)
                EJ1UsernameView(username: username)  // ← ¿se re-renderiza?
                Button("+1") { counter += 1 }
            }
        }
    }

    struct EJ1CounterView: View {
        let counter: Int
        var body: some View { Text("Count: \(counter)") }
    }

    struct EJ1UsernameView: View {
        let username: String
        var body: some View { Text("Usuario: \(username)") }
    }


    // MARK: EJ 2 — ⭐⭐⭐ Equatable View
    // Crea una versión Equatable de EJ1UsernameView para evitar re-renders.

    // TODO: struct EJ2UsernameView: View, Equatable { ... }


    // MARK: EJ 3 — ⭐⭐⭐ List vs VStack para 1000 elementos
    // ¿Qué View usar para renderizar 1000 items? ¿Por qué?
    // Escribe ambas versiones y explica la diferencia de rendimiento.

    struct EJ3View: View {
        let items = Array(0..<1000)

        // Versión A — List (lazy):
        var listVersion: some View {
            // TODO
            EmptyView()
        }

        // Versión B — VStack en ScrollView (eager):
        var vstackVersion: some View {
            // TODO
            EmptyView()
        }

        var body: some View { listVersion }
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: task() y cancelación
    // Tienes una búsqueda que hace llamadas al servidor en cada keystroke.
    // Con onAppear + Task, las tasks anteriores no se cancelan.
    // ¿Cómo usar .task(id:) para cancelar automáticamente al cambiar el query?

    struct EJ4SearchView: View {
        @State private var query = ""
        @State private var results: [String] = []

        var body: some View {
            VStack {
                TextField("Buscar", text: $query)
                List(results, id: \.self) { Text($0) }
            }
            // TODO: usar .task(id: query) para cancelar tareas anteriores
        }

        func search(query: String) async -> [String] {
            try? await Task.sleep(for: .milliseconds(300))  // simula red
            return query.isEmpty ? [] : ["Resultado 1 para \(query)", "Resultado 2 para \(query)"]
        }
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: diagnóstico de rendimiento
    // Describe 3 razones por las que esta lista de 500 elementos puede ser lenta.
    // ¿Cómo lo diagnosticarías con Instruments? ¿Cómo lo corregirías?

    struct EJ5SlowList: View {
        let items = Array(0..<500).map { "Item \($0): \(UUID().uuidString)" }

        var body: some View {
            ScrollView {
                VStack {
                    ForEach(items, id: \.self) { item in
                        HStack {
                            Image(systemName: "star.fill")
                                .foregroundStyle(.yellow)
                                .shadow(radius: 5)
                            Text(item)
                                .shadow(radius: 2)
                        }
                        .padding()
                        .background(.white)
                        .cornerRadius(8)
                        .shadow(color: .gray, radius: 4, x: 0, y: 2)
                    }
                }
            }
        }
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   Cuando counter cambia → EJ1ParentView re-evalúa body.
//   SwiftUI compara los inputs de cada hijo:
//     EJ1CounterView: counter cambió → SE re-renderiza.
//     EJ1UsernameView: username NO cambió → SwiftUI PUEDE saltarse el re-render.
//   PERO sin Equatable, SwiftUI re-evalúa body de EJ1UsernameView de todas formas
//   (la re-evaluación es barata, el redibujado es lo caro).
//   Para eliminar incluso la re-evaluación: adoptar Equatable o usar .equatable().
//
// EJ 2:
//   struct EJ2UsernameView: View, Equatable {
//       let username: String
//       static func == (lhs: Self, rhs: Self) -> Bool { lhs.username == rhs.username }
//       var body: some View { Text("Usuario: \(username)") }
//   }
//   // O con .equatable() modifier:
//   EJ1UsernameView(username: username).equatable()
//
// EJ 3:
//   listVersion: List(items, id: \.self) { Text("Item \($0)") }
//   vstackVersion: ScrollView { VStack { ForEach(items, id: \.self) { Text("Item \($0)") } } }
//   Diferencia: List crea Views bajo demanda (lazy) → solo ~20-30 Views en memoria.
//   VStack crea las 1000 Views inmediatamente al renderizar → más memoria y CPU al inicio.
//   Para >100 elementos siempre usar List o LazyVStack.
//
// EJ 4: .task(id:) cancela la tarea anterior cuando id cambia:
//   .task(id: query) {
//       // Esta tarea se cancela si `query` cambia antes de que termine
//       results = await search(query: query)
//   }
//   // Equivale a: cada vez que query cambia, cancela la Task anterior y lanza una nueva.
//   // Es el patrón correcto para búsquedas debounced en SwiftUI.
//
// EJ 5: Razones de lentitud:
//   1. VStack en ScrollView en lugar de List/LazyVStack → crea 500 Views inmediatamente.
//      Fix: usar LazyVStack o List.
//   2. Sombras en cada celda (.shadow en Image, Text y HStack) → muy costoso en CPU/GPU.
//      Fix: reducir sombras o usar drawingGroup() para agrupar renders.
//   3. UUID().uuidString en la definición del array como `let` en body →
//      si items fuera computed, se recalcularía en cada render.
//      Fix: mover items fuera del body o usar @State.
//   Diagnóstico con Instruments: Time Profiler para ver qué función consume CPU,
//   SwiftUI instrument para ver qué Views se re-renderizan y con qué frecuencia.
