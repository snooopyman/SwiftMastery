// =============================================================================
// MÓDULO 04 · SwiftUI Avanzado — Layout System
// =============================================================================
// THEORY.md → sección "SwiftUI Layout"
// Prerequisito: 01_ViewIdentity.swift
// Nivel: Intermedio → Senior
// =============================================================================

import SwiftUI


// MARK: - ¿CÓMO funciona el layout de SwiftUI?
//
// El sistema de layout de SwiftUI sigue un protocolo de 3 pasos:
//
//   1. OFFER:  el padre ofrece al hijo un tamaño propuesto (ProposedViewSize)
//   2. DECIDE: el hijo decide su tamaño final (puede ignorar la propuesta)
//   3. PLACE:  el padre coloca al hijo en una posición
//
// Regla fundamental: el HIJO elige su tamaño, el PADRE elige su posición.
// Esto es diferente a UIKit donde el padre puede forzar el tamaño.
//
// El tamaño propuesto puede ser:
//   · Exacto: "tienes 200×100 puntos"
//   · Comprimido (.zero): "dime tu tamaño mínimo"
//   · Expandido (.infinity): "puedes tener el tamaño que quieras"
//   · nil (unspecified): "no tengo preferencia"


// MARK: - CONCEPTO 1: Layout Protocol — implementar tu propio layout
//
// Layout te permite crear algoritmos de layout completamente custom
// sin recurrir a GeometryReader o preference keys.

struct DiagonalLayout: Layout {

    // Paso 1: el sistema nos pregunta qué tamaño necesitamos dado un tamaño propuesto
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // Preguntamos a cada subview su tamaño ideal
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        // Nuestra diagonal requiere: sum(widths) × sum(heights)
        let totalWidth  = sizes.reduce(0) { $0 + $1.width }
        let totalHeight = sizes.reduce(0) { $0 + $1.height }
        return CGSize(width: totalWidth, height: totalHeight)
    }

    // Paso 2: colocamos cada subview
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            subview.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += size.width   // cada elemento desplazado a la derecha y abajo
            y += size.height
        }
    }
}

struct DiagonalLayoutDemo: View {
    var body: some View {
        DiagonalLayout {
            Text("Primero")
            Text("Segundo")
            Text("Tercero")
        }
        .border(.blue)
    }
}


// MARK: - CONCEPTO 2: ViewThatFits — layout adaptativo
//
// ViewThatFits prueba cada View en orden y usa la primera que CABE
// en el espacio disponible. Ideal para layouts que se adaptan al tamaño.

struct AdaptiveButtonBar: View {
    var body: some View {
        ViewThatFits {
            // Primera opción: botones horizontales (si caben)
            HStack {
                Button("Guardar") { }
                Button("Compartir") { }
                Button("Eliminar") { }
            }
            // Segunda opción: botones verticales (si los horizontales no caben)
            VStack {
                Button("Guardar") { }
                Button("Compartir") { }
                Button("Eliminar") { }
            }
        }
        .padding()
    }
}

// ViewThatFits también funciona con texto que puede truncarse:
struct AdaptiveTitle: View {
    let title: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(title)                          // título completo si cabe
                .font(.title)
            Text(title)                          // más pequeño si no cabe
                .font(.headline)
                .lineLimit(2)
        }
    }
}


// MARK: - CONCEPTO 3: containerRelativeFrame — sizing relativo al contenedor
//
// Antes: GeometryReader para obtener el tamaño del padre.
// Ahora: containerRelativeFrame para tamaños relativos, mucho más declarativo.

struct ContainerRelativeDemo: View {
    var body: some View {
        ScrollView(.horizontal) {
            HStack {
                ForEach(0..<5) { index in
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(hue: Double(index) / 5, saturation: 0.7, brightness: 0.8))
                        // 80% del ancho del contenedor (ScrollView), altura fija
                        .containerRelativeFrame(.horizontal) { size, _ in
                            size * 0.8
                        }
                        .frame(height: 200)
                }
            }
        }
    }
}

// Con count y span para grids:
struct GridContainerDemo: View {
    var body: some View {
        ScrollView(.horizontal) {
            HStack {
                ForEach(0..<6) { index in
                    RoundedRectangle(cornerRadius: 8)
                        .fill(.blue.opacity(0.3))
                        // Divide el contenedor en 3 columnas, ocupa 1
                        .containerRelativeFrame(.horizontal, count: 3, span: 1, spacing: 8)
                        .frame(height: 100)
                }
            }
        }
    }
}


// MARK: - CONCEPTO 4: GeometryReader — cuándo y por qué usarlo (con precaución)
//
// GeometryReader ocupa TODO el espacio disponible y da acceso a métricas.
// Úsalo SOLO cuando necesites coordenadas o tamaños para cálculos.
// Preferir containerRelativeFrame o Layout cuando sea posible.

struct GeometryDemo: View {
    var body: some View {
        GeometryReader { geometry in
            // geometry.size → tamaño disponible
            // geometry.frame(in: .global) → frame en coordenadas globales
            // geometry.safeAreaInsets → safe area del contenedor

            HStack(spacing: 0) {
                Rectangle()
                    .fill(.blue)
                    .frame(width: geometry.size.width * 0.6)  // 60% del ancho

                Rectangle()
                    .fill(.orange)
                    .frame(width: geometry.size.width * 0.4)  // 40% del ancho
            }
        }
        .frame(height: 100)
        // ⚠️ GeometryReader siempre ocupa todo el espacio propuesto.
        //     Por eso, limitar su uso y siempre darle un frame explícito.
    }
}

// Mejor alternativa para la mayoría de casos:
struct BetterSplitView: View {
    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(.blue)
                .frame(maxWidth: .infinity)  // proporción 3:2
                .frame(width: 0)             // (ver patrón de flex-grow)
                .layoutPriority(3)

            Rectangle()
                .fill(.orange)
                .frame(maxWidth: .infinity)
                .layoutPriority(2)
        }
        .frame(height: 100)
    }
}


// MARK: - CONCEPTO 5: Layout priorities y fixedSize
//
// Cuando el espacio es limitado, SwiftUI comprime Views según su prioridad.
// layoutPriority más alto → la View resiste más la compresión.
// fixedSize() → ignora el tamaño propuesto, usa el ideal.

struct LayoutPriorityDemo: View {
    var body: some View {
        HStack {
            // Esta etiqueta tiene prioridad alta — no se comprimirá antes
            Text("Etiqueta importante:")
                .layoutPriority(1)
                .lineLimit(1)

            // Este texto tiene prioridad normal — se truncará antes
            Text("Texto largo que puede truncarse si no hay espacio suficiente")
                .lineLimit(1)
        }
        .frame(width: 250)
    }
}

struct FixedSizeDemo: View {
    var body: some View {
        VStack {
            // Sin fixedSize: el texto se trunca al ancho del contenedor
            Text("Este texto largo se trunca")
                .frame(width: 100)

            // Con fixedSize: usa el tamaño ideal, puede desbordarse
            Text("Este texto largo no se trunca")
                .fixedSize()
                .frame(width: 100)
        }
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum LayoutModule
// =============================================================================

enum LayoutModule {

    // MARK: EJ 1 — ⭐⭐ ViewThatFits
    // Crea una View que muestra un texto largo si cabe, y uno corto si no.
    // Si ninguno cabe, muestra un icono.

    struct EJ1AdaptiveLabel: View {
        let text: String

        var body: some View {
            // TODO: usa ViewThatFits con tres opciones
            Text(text)
        }
    }


    // MARK: EJ 2 — ⭐⭐⭐ containerRelativeFrame
    // Crea un carrusel horizontal donde cada card ocupa el 90% del ancho.
    // Las cards deben tener cornerRadius y colores distintos.

    struct EJ2Carousel: View {
        let items = ["Card 1", "Card 2", "Card 3", "Card 4"]

        var body: some View {
            // TODO: ScrollView + HStack + containerRelativeFrame
            EmptyView()
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ Layout Protocol
    // Implementa un layout que disponga las subviews en círculo.
    // Cada View en un ángulo equidistante del centro.

    struct CircularLayout: Layout {
        // TODO: implementar sizeThatFits y placeSubviews
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            CGSize(width: 200, height: 200)  // placeholder
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            // TODO: calcular ángulo para cada subview y colocarla
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: layout protocol con cache
    // El protocol Layout permite usar `cache` para evitar recalcular tamaños.
    // Implementa un FlowLayout (tipo wrapping) que use cache para las medidas.

    struct FlowLayout: Layout {
        var spacing: CGFloat = 8

        // Tipo de caché: guardamos los tamaños de las subviews
        struct CacheData {
            var sizes: [CGSize]
        }

        func makeCache(subviews: Subviews) -> CacheData {
            // TODO: calcular y guardar tamaños de todas las subviews
            CacheData(sizes: [])
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout CacheData) -> CGSize {
            // TODO: calcular tamaño total usando cache.sizes
            CGSize(width: proposal.width ?? 300, height: 100)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout CacheData) {
            // TODO: colocar subviews en filas, haciendo wrap cuando no caben
        }
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: diagnóstico de layout
    // ¿Por qué este código tiene un comportamiento inesperado?
    // El GeometryReader no tiene el tamaño que esperas. ¿Qué pasa y cómo lo corriges?

    struct EJ5ProblematicView: View {
        var body: some View {
            VStack {
                Text("Título")
                GeometryReader { geo in
                    Text("Ancho: \(Int(geo.size.width))")
                    // El desarrollador espera que esto ocupe el espacio restante
                    // pero el comportamiento no es el esperado en algunos casos
                }
                Text("Footer")
            }
        }
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   var body: some View {
//       ViewThatFits(in: .horizontal) {
//           Text(text).font(.body).lineLimit(1)
//           Text(String(text.prefix(20)) + "…").font(.caption).lineLimit(1)
//           Image(systemName: "doc.text")
//       }
//   }
//
// EJ 2:
//   var body: some View {
//       ScrollView(.horizontal, showsIndicators: false) {
//           HStack(spacing: 16) {
//               ForEach(items, id: \.self) { item in
//                   RoundedRectangle(cornerRadius: 16)
//                       .fill(.blue.gradient)
//                       .overlay(Text(item).foregroundStyle(.white))
//                       .containerRelativeFrame(.horizontal) { size, _ in size * 0.9 }
//                       .frame(height: 200)
//               }
//           }
//           .scrollTargetLayout()
//       }
//       .scrollTargetBehavior(.viewAligned)
//   }
//
// EJ 3: Circular layout:
//   func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
//       let radius = min(bounds.width, bounds.height) / 2 * 0.8
//       let center = CGPoint(x: bounds.midX, y: bounds.midY)
//       let angleStep = (2 * .pi) / Double(subviews.count)
//
//       for (index, subview) in subviews.enumerated() {
//           let angle = Double(index) * angleStep - .pi / 2
//           let x = center.x + radius * cos(angle)
//           let y = center.y + radius * sin(angle)
//           subview.place(at: CGPoint(x: x, y: y), anchor: .center, proposal: .unspecified)
//       }
//   }
//
// EJ 4: FlowLayout completo:
//   func makeCache(subviews: Subviews) -> CacheData {
//       CacheData(sizes: subviews.map { $0.sizeThatFits(.unspecified) })
//   }
//   func sizeThatFits(...) -> CGSize {
//       let maxWidth = proposal.width ?? 300
//       var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
//       for size in cache.sizes {
//           if x + size.width > maxWidth && x > 0 { y += rowHeight + spacing; x = 0; rowHeight = 0 }
//           x += size.width + spacing; rowHeight = max(rowHeight, size.height)
//       }
//       return CGSize(width: maxWidth, height: y + rowHeight)
//   }
//
// EJ 5: Problema — GeometryReader SIEMPRE ocupa TODO el espacio propuesto.
//   En un VStack, SwiftUI ofrece el espacio sobrante al GeometryReader.
//   El GeometryReader lo acepta todo → el footer queda empujado fuera.
//   Solución: dar un frame explícito al GeometryReader o usar overlay/background
//   si solo necesitas las dimensiones para posicionar algo dentro.
//   GeometryReader en VStack sin frame → consume todo el espacio disponible.
