// =============================================================================
// MÓDULO 10 · Performance & Debug — SwiftUI Performance
// =============================================================================
// Prerequisito: 04_SwiftUI/*, 01_Instruments.swift
// Nivel: Senior
// =============================================================================

import SwiftUI
import Foundation


// MARK: - ¿CÓMO FUNCIONA EL RENDERING DE SWIFTUI?
//
// SwiftUI actualiza la UI en tres fases:
//   1. Diff:    compara el View tree anterior con el nuevo
//   2. Layout:  calcula posiciones y tamaños
//   3. Render:  dibuja los píxeles en pantalla
//
// El problema de performance en SwiftUI casi siempre está en la fase 1 (diff):
//   · Si demasiadas Views se re-evalúan en cada cambio de estado
//   · Si Views complejas recalculan body sin necesidad
//
// SwiftUI re-evalúa body de una View cuando:
//   · Cambia una propiedad @State, @Binding o @Environment que lee
//   · Cambia una propiedad @Observable que lee durante body
//   · Su identidad estructural cambia (posición en el árbol)
//
// El objetivo: que cada cambio de estado re-evalúe el mínimo de Views posible.


// MARK: - CONCEPTO 1: Granularidad de estado — el problema más común

// Si pones todo el estado en un único objeto @Observable grande,
// cualquier cambio re-evalúa todas las Views que observan ese objeto.

// Modelo de datos de ejemplo
struct ItemData: Identifiable, Equatable {
    let id: UUID
    var title: String
    var isCompleted: Bool
}

// ❌ Un ViewModel gigante para toda la app
@Observable @MainActor
final class BigAppState {
    var items: [ItemData] = []
    var isLoading = false
    var searchText = ""
    var selectedItemID: UUID?
    var userProfile: UserProfile2?
    var notificationCount = 0
    // ... 20 propiedades más

    // Problema: cualquier cambio (notificationCount ++) re-evalúa
    // TODAS las Views que observan BigAppState, aunque no lean notificationCount.
    // Con @Observable esto es menos grave (solo re-evalúa si LEES la propiedad),
    // pero sigue siendo mejor separar responsabilidades.
}

struct UserProfile2: Equatable { var name: String }

// ✅ Estado separado por dominio — cada View observa solo lo que necesita
@Observable @MainActor final class ItemsViewModel { var items: [ItemData] = [] }
@Observable @MainActor final class SearchViewModel2 { var searchText = "" }
@Observable @MainActor final class NotificationsViewModel { var count = 0 }


// MARK: - CONCEPTO 2: Equatable para evitar re-renders innecesarios

// Si un View recibe el mismo valor de sus propiedades, SwiftUI puede saltarse
// la re-evaluación de body. Para que funcione, el tipo debe ser Equatable.
//
// SwiftUI evalúa automáticamente si los inputs de una View cambiaron SOLO cuando:
//   · La View es un struct con todos sus props Equatable
//   · O implementas Equatable manualmente

// ❌ ItemRow se re-evalúa aunque item no haya cambiado
struct ItemRow_NoEquatable: View {
    let item: ItemData  // ItemData es Equatable, pero aquí hay un closure extra

    var body: some View {
        Text(item.title)
    }
}

// ✅ Conformance a Equatable — SwiftUI puede saltarse body si el item es igual
struct ItemRow: View, Equatable {
    let item: ItemData  // debe ser Equatable para que esto funcione

    static func == (lhs: ItemRow, rhs: ItemRow) -> Bool {
        lhs.item == rhs.item  // solo re-renderiza si el item cambió
    }

    var body: some View {
        HStack {
            Text(item.title)
            Spacer()
            if item.isCompleted {
                Image(systemName: "checkmark")
            }
        }
    }
}

// Nota: .equatable() modifier aplica esta optimización desde el lado del parent
struct OptimizedList: View {
    let items: [ItemData]

    var body: some View {
        List(items) { item in
            ItemRow(item: item)
                .equatable()  // SwiftUI compara con == antes de re-evaluar body
        }
    }
}


// MARK: - CONCEPTO 3: Identidad estable en listas

// SwiftUI usa la identidad de cada elemento para decidir si actualizar,
// mover o recrear la celda. Una identidad inestable → re-renderizado completo.

// ❌ Identidad inestable — índice del array
struct BadList: View {
    let items: [String]

    var body: some View {
        List(items.indices, id: \.self) { index in
            // El índice cambia cuando se inserta o elimina un item
            // → toda la lista se re-renderiza
            Text(items[index])
        }
    }
}

// ✅ Identidad estable — UUID que no cambia
struct GoodList: View {
    let items: [ItemData]  // ItemData.id = UUID estable

    var body: some View {
        List(items) { item in  // ForEach usa item.id automáticamente
            ItemRow(item: item)
        }
    }
}


// MARK: - CONCEPTO 4: Evitar trabajo en body

// body puede llamarse muchas veces por segundo durante animaciones.
// Cualquier cálculo pesado en body → jank garantizado.

// ❌ Cálculo pesado en body
struct BadStatsView: View {
    let numbers: [Double]

    var body: some View {
        // Esta operación se ejecuta en CADA re-render
        let average = numbers.reduce(0, +) / Double(numbers.count)
        let sorted = numbers.sorted()  // O(n log n) en cada frame
        let median = sorted[sorted.count / 2]

        return VStack {
            Text("Media: \(average, format: .number)")
            Text("Mediana: \(median, format: .number)")
        }
    }
}

// ✅ Pre-calcular fuera de body o memoizar con computed property en el ViewModel
@Observable @MainActor
final class StatsViewModel {
    let numbers: [Double]

    // Calculado una sola vez cuando cambia numbers, no en cada render
    lazy var average: Double = numbers.isEmpty ? 0 : numbers.reduce(0, +) / Double(numbers.count)
    lazy var median: Double = {
        let sorted = numbers.sorted()
        return sorted.isEmpty ? 0 : sorted[sorted.count / 2]
    }()

    init(numbers: [Double]) { self.numbers = numbers }
}

struct GoodStatsView: View {
    @State private var viewModel = StatsViewModel(numbers: [1, 2, 3, 4, 5])

    var body: some View {
        VStack {
            Text("Media: \(viewModel.average, format: .number)")
            Text("Mediana: \(viewModel.median, format: .number)")
        }
    }
}


// MARK: - CONCEPTO 5: Lazy loading en listas grandes

// List en SwiftUI ya es lazy (solo renderiza las celdas visibles).
// Pero si usas VStack + ForEach, renderiza TODO.

// ❌ VStack renderiza todos los elementos aunque no sean visibles
struct EagerList: View {
    let items: [ItemData]

    var body: some View {
        ScrollView {
            VStack {  // ← renderiza los 10.000 items de golpe
                ForEach(items) { item in
                    ItemRow(item: item)
                }
            }
        }
    }
}

// ✅ LazyVStack solo renderiza los elementos visibles + un buffer
struct LazyList: View {
    let items: [ItemData]

    var body: some View {
        ScrollView {
            LazyVStack {  // ← lazy: solo los elementos visibles
                ForEach(items) { item in
                    ItemRow(item: item)
                }
            }
        }
    }
}

// ✅ List es la opción más optimizada para listas largas
struct BestList: View {
    let items: [ItemData]

    var body: some View {
        List(items) { item in
            ItemRow(item: item)
        }
    }
}


// MARK: - CONCEPTO 6: Animaciones eficientes

// Las animaciones ineficientes recalculan body en cada frame (60-120fps).
// Dos reglas:
//   1. Anima valores simples (posición, opacidad, escala) — no recalcules layout
//   2. Usa withAnimation en el punto más específico posible

// ❌ Animar estado que causa re-layout costoso
struct BadAnimation: View {
    @State private var expanded = false

    var body: some View {
        VStack {
            // Cambiar expanded re-evalúa toda la View, incluyendo el ForEach
            ForEach(0..<100) { i in
                Text("Item \(i)")
                    .frame(height: expanded ? 50 : 25)  // ← re-layout en cada frame
            }
        }
    }
}

// ✅ Aislar la animación al elemento que cambia
struct GoodAnimation: View {
    @State private var isVisible = false

    var body: some View {
        VStack {
            Button("Toggle") {
                withAnimation(.easeInOut(duration: 0.3)) {
                    isVisible.toggle()
                }
            }
            // Solo esta View se anima — el resto no se re-evalúa
            if isVisible {
                Text("Contenido animado")
                    .transition(.opacity)
            }
        }
    }
}

// Tip avanzado: .animation(_:value:) solo activa la animación cuando
// ese valor específico cambia — más preciso que .animation global
struct PreciseAnimation: View {
    @State private var count = 0
    @State private var isLoading = false

    var body: some View {
        VStack {
            Text("\(count)")
                .animation(.spring, value: count)  // solo anima cuando count cambia

            if isLoading {
                ProgressView()
                    // No tiene .animation → no interfiere con otras animaciones
            }
        }
    }
}


// MARK: - CONCEPTO 7: drawingGroup — compositing en GPU

// drawingGroup() mueve el renderizado de una vista compleja a la GPU.
// Útil para Views con muchas capas, sombras, blurs o efectos visuales.
// SOLO útil cuando hay muchas subviews — para views simples puede ser contraproducente.

struct HeavyGridView: View {
    let items: [ItemData]

    var body: some View {
        LazyVGrid(columns: Array(repeating: .init(.flexible()), count: 3)) {
            ForEach(items) { item in
                RoundedRectangle(cornerRadius: 12)
                    .fill(.blue.gradient)
                    .shadow(radius: 4)
                    .overlay(Text(item.title))
            }
        }
        .drawingGroup()  // composita toda la grid como una sola textura en GPU
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum SwiftUIPerformanceExercises
// =============================================================================

enum SwiftUIPerformanceExercises {

    // MARK: EJ 1 — ⭐⭐ Identificar re-renders innecesarios
    // ¿Qué Views se re-renderizan cuando el usuario escribe en el campo de búsqueda?
    // ¿Hay algún problema de performance? ¿Cómo lo mejorarías?

    @Observable @MainActor
    final class SearchableListViewModel {
        var items: [ItemData] = Array(0..<1000).map {
            ItemData(id: UUID(), title: "Item \($0)", isCompleted: false)
        }
        var searchText = ""
        var filteredItems: [ItemData] {
            guard !searchText.isEmpty else { return items }
            return items.filter { $0.title.contains(searchText) }
        }
    }

    struct SearchableListView: View {
        @State private var vm = SearchableListViewModel()

        var body: some View {
            VStack {
                TextField("Buscar", text: $vm.searchText)
                    .padding()

                List(vm.filteredItems) { item in
                    // ← ¿esta View se re-evalúa cuando cambia searchText?
                    HeavyItemRow(item: item)
                }
            }
        }
    }

    struct HeavyItemRow: View {
        let item: ItemData
        var body: some View {
            // Simulamos una View "pesada"
            HStack {
                Circle().frame(width: 40, height: 40)
                VStack(alignment: .leading) {
                    Text(item.title).font(.headline)
                    Text(item.id.uuidString).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }


    // MARK: EJ 2 — ⭐⭐⭐ Optimizar la lista
    // Añade las optimizaciones necesarias a HeavyItemRow para minimizar re-renders.
    // Pistas: Equatable, estabilidad de identidad, body sin cálculos pesados.

    // Tu implementación aquí


    // MARK: EJ 3 — ⭐⭐⭐ VStack vs LazyVStack vs List
    // Tienes 10.000 items. ¿Cuándo usarías cada opción?
    //   a) 10 items con layout complejo y animaciones
    //   b) 10.000 items simples de texto
    //   c) 10.000 items con carga de imágenes desde red
    //   d) Grid de 500 fotos del carrete

    // Responde en comentario


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: diagnóstico con Instruments
    // Tu lista de 1000 items tiene jank al hacer scroll.
    // Time Profiler muestra que el 70% del tiempo está en "body" de ItemRow.
    // El otro 30% está en "filteredItems" del ViewModel.
    // Describe el plan de optimización paso a paso.

    // Responde en comentario

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Cuando searchText cambia:
//   · SearchableListViewModel.filteredItems se recalcula (filtra 1000 items)
//   · La List entera se re-evalúa con los nuevos filteredItems
//   · Cada HeavyItemRow visible se re-evalúa porque la List recibe nuevos items
//   Problema: con cada keystroke, se filtran 1000 items Y se re-renderizan todas
//   las celdas visibles. Si filteredItems devuelve los mismos items, SwiftUI
//   debería optimizarlo — pero sin Equatable en HeavyItemRow, no puede.
//
// EJ 2:
//    struct HeavyItemRow: View, Equatable {
//        let item: ItemData  // ItemData es Equatable
//        static func == (lhs: HeavyItemRow, rhs: HeavyItemRow) -> Bool {
//            lhs.item == rhs.item  // evita re-render si el item no cambió
//        }
//        var body: some View {
//            HStack {
//                Circle().frame(width: 40, height: 40)
//                VStack(alignment: .leading) {
//                    Text(item.title).font(.headline)
//                    // ← evitar item.id.uuidString en body — crea String en cada render
//                    // Mejor: almacenarlo en el modelo o en una propiedad lazy
//                }
//            }
//        }
//    }
//    Además: añadir debounce en searchText para no filtrar en cada keystroke
//
// EJ 3:
//   a) VStack — pocos items, necesitas control total del layout y animaciones
//   b) List — nativo, optimizado, soporta swipe-to-delete, reordenamiento
//   c) LazyVStack con AsyncImage o List — lazy loading crítico + carga async de imágenes
//   d) LazyVGrid — grid lazy que solo renderiza las fotos visibles + buffer
//
// EJ 4: Plan de optimización:
//   Problema 1 (70% en body de ItemRow):
//     · Añadir Equatable a ItemRow → SwiftUI puede saltarse body si item no cambió
//     · Verificar si hay cálculos en body que deberían estar en el modelo
//     · Verificar que la identidad de cada item es estable (UUID, no índice)
//   Problema 2 (30% en filteredItems):
//     · Añadir debounce: no filtrar en cada keystroke, esperar 300ms tras la última letra
//     · Mover el filtrado a background: Task.detached para no bloquear @MainActor
//     · Precalcular índices de búsqueda si la lista es estática
//   Verificación: medir de nuevo con Time Profiler después de cada cambio.
//     No aplicar todas las optimizaciones a ciegas — mide el impacto de cada una.
