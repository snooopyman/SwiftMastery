// =============================================================================
// MÓDULO 11 · Design System — Liquid Glass
// =============================================================================
// Prerequisito: 04_SwiftUI (cualquier fichero)
// Nivel: Intermedio → Senior
// Referencia: WWDC25 Session 219 "Meet Liquid Glass"
// =============================================================================

import SwiftUI


// MARK: - ¿POR QUÉ existe Liquid Glass?
//
// iOS 7 (2013) introdujo el diseño flat: eliminó todo el skeuomorfismo de iOS 6
// y apostó por capas translúcidas (materials) y minimalismo.
// iOS 26 (2025) hace lo mismo pero en la dirección contraria al flat:
// vuelve la profundidad, pero no el skeuomorfismo. Es un nuevo paradigma.
//
// Liquid Glass NO es:
//   · Un efecto visual más (como el blur de .ultraThinMaterial)
//   · Una capa decorativa opcional
//   · Retrocompatible con iOS 25 o anteriores
//
// Liquid Glass ES:
//   · El nuevo lenguaje de diseño de Apple para iOS 26+
//   · Una ARQUITECTURA de capas con reglas claras
//   · Un material que extrae color del contenido que hay debajo,
//     crea reflejos dinámicos, y se adapta al contexto
//
// Analogía física: una lente de cristal líquido que dobla la luz del fondo.
// A diferencia del blur estático, el glass "lensa" y colorea lo que hay debajo.


// MARK: - CONCEPTO 1: Arquitectura de capas — la regla fundamental
//
// iOS 26 divide la pantalla en DOS capas conceptuales:
//
//   ┌─────────────────────────────────────┐
//   │  CAPA DE NAVEGACIÓN                 │  ← GLASS VIVE AQUÍ
//   │  Tab bars · toolbars · sheets       │
//   │  FABs · botones flotantes · badges  │
//   ├─────────────────────────────────────┤
//   │  CAPA DE CONTENIDO                  │  ← GLASS NUNCA AQUÍ
//   │  Listas · cards · ScrollViews       │
//   │  fondos · texto · imágenes          │
//   └─────────────────────────────────────┘
//
// REGLA: Glass = capa de navegación. Nunca = capa de contenido.
//
// La distinción no es estética, es funcional.
// Los elementos de navegación FLOTAN sobre el contenido.
// Los elementos de contenido SON el contenido.
// Mezclarlos rompe la jerarquía visual — Apple puede rechazar la app por esto.

struct LayerDemoView: View {
    var body: some View {
        ZStack {
            // ─── CAPA DE CONTENIDO ───────────────────────────────
            ScrollView {
                VStack(spacing: 16) {
                    ForEach(0..<10, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color(.systemBackground))
                            .frame(height: 80)
                            .overlay(Text("Item \(i)"))
                        // ❌ Nunca: .glassEffect(in: RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding(.horizontal)
            }

            // ─── CAPA DE NAVEGACIÓN ──────────────────────────────
            VStack {
                Spacer()
                Button { } label: {
                    Image(systemName: "plus")
                        .font(.title2)
                        .padding(20)
                }
                // ✅ El FAB es navegación → glass correcto
                .glassEffect(in: .circle)
                .padding(.bottom, 32)
            }
        }
    }
}


// MARK: - CONCEPTO 2: El modificador `.glassEffect()` — API completa
//
// Firma completa:
//   func glassEffect<S: Shape>(
//       _ glass: Glass = .regular,
//       in shape: S,
//       isEnabled: Bool = true
//   ) -> some View
//
// Parámetros:
//   · glass    → qué variante del material (ver Concepto 3)
//   · shape    → la forma del recorte (circle, capsule, RoundedRectangle…)
//   · isEnabled → para activar/desactivar condicionalmente
//
// REGLA CRÍTICA: `.glassEffect()` debe ser el ÚLTIMO modificador de layout.
// Modificadores de tamaño o padding DESPUÉS de glassEffect cambian la forma
// del recorte pero no el contenido, produciendo efectos incorrectos.

struct GlassModifierExamplesView: View {
    @State private var isGlassEnabled = true

    var body: some View {
        VStack(spacing: 24) {
            // Forma circle (el más común para botones icono)
            Button { } label: { Image(systemName: "heart.fill") }
                .padding(16)
                .glassEffect(in: .circle)  // ← glassEffect al final

            // Forma capsule (botones de texto)
            Button { } label: { Text("Continuar").padding(.horizontal, 24).padding(.vertical, 12) }
                .glassEffect(in: .capsule)

            // Forma RoundedRectangle custom
            Button { } label: { Text("Guardar").padding() }
                .glassEffect(in: RoundedRectangle(cornerRadius: 20))

            // Condicional con isEnabled
            Button { } label: { Text("Acción").padding() }
                .glassEffect(in: .capsule, isEnabled: isGlassEnabled)

            // ❌ INCORRECTO — padding después de glassEffect altera el recorte
            // Button { } label: { Text("Mal") }
            //     .glassEffect(in: .capsule)
            //     .padding(16)          ← ❌ afecta al frame, no al contenido
        }
    }
}


// MARK: - CONCEPTO 3: Variantes de Glass — .regular, .clear, .identity
//
// Glass no es un tipo enum, es una struct con propiedades estáticas
// y métodos que devuelven versiones modificadas (builder pattern).

struct GlassVariantsView: View {
    var body: some View {
        ZStack {
            // Imagen de fondo para que el glass tenga algo que "lensear"
            LinearGradient(
                colors: [.purple, .blue, .teal],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 32) {
                // ── Glass.regular ──────────────────────────────────
                // • Variante por defecto — la más versátil
                // • Se adapta automáticamente: tint, sombras, opacidad
                // • Funciona sobre cualquier fondo, cualquier tamaño
                // • Para elementos pequeños: muy translúcido
                // • Para elementos grandes (menus, sidebars): más opaco
                Button { } label: { Text("Regular (default)").padding() }
                    .glassEffect(.regular, in: .capsule)

                // ── Glass.clear ────────────────────────────────────
                // • Alta transparencia — muestra más el contenido debajo
                // • NO se adapta automáticamente
                // • REQUIERE capa de oscurecimiento (dimming) debajo para legibilidad
                // • Solo usar cuando las 3 condiciones se cumplen:
                //   1. El elemento está sobre contenido rico en media (foto, mapa, video)
                //   2. El dimming no perjudica el contenido
                //   3. El contenido encima del glass es bold y brillante
                Button { } label: { Text("Clear (sobre media)").padding() }
                    .glassEffect(.clear, in: .capsule)

                // ── Glass.identity ─────────────────────────────────
                // • Sin efecto visual — para toggle condicional sin layout jump
                // • Útil con isEnabled, pero identity es más semántico
                Button { } label: { Text("Identity (sin efecto)").padding() }
                    .glassEffect(.identity, in: .capsule)
            }
            .padding()
        }
    }
}


// MARK: - CONCEPTO 4: Métodos encadenables — .tint() e .interactive()
//
// Glass es un builder: sus métodos devuelven otro Glass modificado.
// Se pueden encadenar en cualquier orden.

struct GlassMethodsView: View {
    var body: some View {
        VStack(spacing: 24) {
            // ── .tint(_ color: Color) ──────────────────────────────
            // El glass "colorea" con el tint extrayendo tonos del contenido.
            // NO es un fill de color sólido — genera un rango de tonos adaptativos.
            //
            // REGLA: una pantalla → un tint → solo en la acción principal.
            // El tint comunica semántica (primario, destructivo, success).
            // NO usar para decoración.
            Button { } label: { Text("Acción Principal").padding() }
                .glassEffect(.regular.tint(.blue), in: .capsule)  // ✅ solo este tiene tint

            Button { } label: { Text("Acción Secundaria").padding() }
                .glassEffect(.regular, in: .capsule)  // sin tint

            // Tint semántico:
            Button { } label: { Label("Eliminar", systemImage: "trash").padding() }
                .glassEffect(.regular.tint(.red), in: .capsule)

            // ── .interactive() ─────────────────────────────────────
            // Solo disponible en iOS (no macOS).
            // Añade comportamientos de respuesta al tacto:
            //   · Escala al pulsar (press animation)
            //   · Efecto bounce
            //   · Shimmer en el cristal
            //   · Iluminación en el punto de toque que irradia a glass cercano
            //   · Respuesta a drag gestures
            //
            // Usar en botones de acción que el usuario toca directamente.
            Button { } label: { Image(systemName: "play.fill").font(.title).padding(20) }
                .glassEffect(.regular.tint(.blue).interactive(), in: .circle)
            //              ^──────────────────────────────────
            //              Los métodos se encadenan en cualquier orden:
            //              .interactive().tint(.blue) es equivalente
        }
        .padding()
    }
}


// MARK: - CONCEPTO 5: GlassEffectContainer — el compositor de cristales
//
// EL problema: el glass funciona "lenseando" lo que hay DEBAJO.
// Si hay dos elementos glass adyacentes, cada uno intenta lensear al otro.
// Resultado: efecto de "doble cristal" incorrecto visualmente.
//
// GlassEffectContainer soluciona esto indicando al sistema que los materiales
// de sus hijos deben COMPONERSE JUNTOS como un solo cristal.
//
// Firma:
//   GlassEffectContainer(spacing: CGFloat) { ... }
//
// El parámetro `spacing` define la distancia umbral en puntos a la que
// dos elementos glass se "fusionan" visualmente durante transiciones.
//
// CUÁNDO usarlo:
//   · Dos o más elementos glass están visualmente próximos o adyacentes
//   · Quieres morphing/transiciones suaves entre elementos glass
//
// CUÁNDO NO usarlo:
//   · Un solo elemento glass → no necesita container
//   · Elementos glass muy separados (varias pantallas de distancia)

struct GlassContainerExampleView: View {
    var body: some View {
        ZStack {
            backgroundGradient

            VStack {
                Spacer()

                // ❌ INCORRECTO — dos glass sin container:
                // HStack {
                //     Button { } label: { Image(systemName: "backward.fill").padding(16) }
                //         .glassEffect(in: .circle)          ← cristal 1 lensea cristal 2
                //     Button { } label: { Image(systemName: "forward.fill").padding(16) }
                //         .glassEffect(in: .circle)          ← cristal 2 lensea cristal 1
                // }

                // ✅ CORRECTO — dentro de GlassEffectContainer:
                GlassEffectContainer(spacing: 16) {
                    // spacing: 16 → elementos a menos de 16pt se fusionan al animar
                    HStack(spacing: 12) {
                        Button { } label: { Image(systemName: "backward.fill").padding(16) }
                            .glassEffect(in: .circle)

                        Button { } label: { Image(systemName: "play.fill").font(.title2).padding(20) }
                            .glassEffect(.regular.tint(.blue).interactive(), in: .circle)

                        Button { } label: { Image(systemName: "forward.fill").padding(16) }
                            .glassEffect(in: .circle)
                    }
                }
                // GlassEffectContainer es un ViewBuilder transparente:
                // no cambia el layout, no añade padding, no afecta al tamaño.
                // Solo indica cómo componer los materiales de los hijos.
                .padding(.bottom, 40)
            }
        }
    }

    private var backgroundGradient: some View {
        LinearGradient(colors: [.indigo, .purple], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}


// MARK: - CONCEPTO 6: glassEffectID — morphing entre elementos
//
// Dentro de un GlassEffectContainer, puedes hacer que dos elementos glass
// hagan morphing entre sí con una animación fluida usando glassEffectID.
//
// Firma:
//   func glassEffectID<ID: Hashable>(_ id: ID, in namespace: Namespace.ID) -> some View
//
// Cómo funciona:
//   · Dos elementos con el mismo glassEffectID en el mismo namespace
//     y el mismo GlassEffectContainer harán morphing entre sí al animar.
//   · Sin glassEffectID: los elementos aparecen/desaparecen normalmente.
//   · Con glassEffectID: las formas mutan de una a otra (morphing).
//
// La animación recomendada es `.bouncy` para reflejar el comportamiento
// orgánico del líquido.

struct GlassMorphingView: View {
    @Namespace private var glassNamespace
    @State private var isExpanded = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack {
                Spacer()

                GlassEffectContainer(spacing: 40) {
                    VStack(spacing: 40) {
                        // Elemento fijo — siempre visible
                        Image(systemName: "music.note")
                            .font(.title)
                            .padding(20)
                            .glassEffect(.regular.interactive(), in: .circle)
                            .glassEffectID("music", in: glassNamespace)

                        // Elemento condicional — aparece/desaparece con morphing
                        if isExpanded {
                            HStack(spacing: 20) {
                                Button { } label: {
                                    Image(systemName: "backward.fill").padding(14)
                                }
                                .glassEffect(in: .circle)
                                .glassEffectID("back", in: glassNamespace)
                                // ↑ mismo ID que el que aparecería en collapsed state
                                //   → hace morphing desde la posición anterior

                                Button { } label: {
                                    Image(systemName: "forward.fill").padding(14)
                                }
                                .glassEffect(in: .circle)
                                .glassEffectID("forward", in: glassNamespace)
                            }
                        }
                    }
                }
                .onTapGesture {
                    withAnimation(.bouncy) {  // .bouncy para comportamiento orgánico
                        isExpanded.toggle()
                    }
                }

                Spacer()
            }
        }
    }
}


// MARK: - CONCEPTO 7: .buttonStyle(.glass) y .buttonStyle(.glassProminent)
//
// iOS 26 introduce dos ButtonStyle predefinidos que encapsulan glass + animaciones:
//
//   .buttonStyle(.glass)
//     → Glass translúcido — para acciones secundarias
//     → Ya incluye glass + press animation + bounce
//     → NO añadir .glassEffect() encima — es redundante
//     → NO añadir .background(.material) — ya está incluido
//
//   .buttonStyle(.glassProminent)
//     → Glass más opaco — para acciones primarias (CTA)
//     → Más énfasis visual que .glass
//
//   Modificadores adicionales compatibles:
//     .controlSize(.mini / .small / .regular / .large / .extraLarge)
//     .buttonBorderShape(.circle / .capsule / .roundedRectangle)
//     .buttonSizing(.flexible)  → ocupa el ancho disponible

struct ButtonStyleExamplesView: View {
    var body: some View {
        VStack(spacing: 20) {
            // Secundario — translúcido
            Button("Cancelar") { }
                .buttonStyle(.glass)
                .controlSize(.large)

            // Primario — más opaco
            Button("Continuar") { }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .buttonSizing(.flexible)  // ocupa todo el ancho disponible

            // Circular
            Button { } label: { Image(systemName: "plus") }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .buttonBorderShape(.circle)

            // ❌ INCORRECTO — nunca añadir .glassEffect() encima de .buttonStyle(.glass)
            // Button("Error") { }
            //     .buttonStyle(.glass)
            //     .glassEffect(in: .capsule)  ← redundante e incorrecto visualmente
        }
        .padding()
    }
}


// MARK: - CONCEPTO 8: Jerarquía de fondos — para que glass funcione bien
//
// El glass extrae color del fondo. Si el fondo y las cards tienen el mismo color,
// el glass pierde contraste y el resultado visual se degrada.
//
// Jerarquía recomendada:
//
//   App background:  #F5F5F5  (gris muy claro — perceptiblemente distinto del blanco)
//   Cards/cells:     #FFFFFF  (blanco puro — se diferencia del fondo)
//   Glass elements:  translúcido sobre todo lo anterior
//
// Por qué importa:
//   · Si fondo = #FFFFFF y cards = #FFFFFF → las cards "desaparecen" visualmente
//   · El glass sin suficiente contraste de fondo pierde el efecto de lensing
//   · El tinte del glass será menos saturado si el fondo no tiene color
//
// Accesibilidad automática (sin código adicional):
//   · Reduce Transparency ON → glass más frost, fondo más oscurecido
//   · Increase Contrast ON  → predominantemente negro/blanco con borde de contraste
//   · Reduce Motion ON      → menos morphing, transiciones más simples

private extension Color {
    // Tokens semánticos de ejemplo — en un Design System real usarías Color Assets
    static let appBackground = Color(red: 0.96, green: 0.96, blue: 0.96)   // #F5F5F5
    static let cardBackground = Color.white
}

struct DesignSystemDemoView: View {
    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()  // fondo gris perceptible

            ScrollView {
                VStack(spacing: 16) {
                    ForEach(0..<5, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.cardBackground)   // cards blancas — destacan del fondo
                            .frame(height: 80)
                            .overlay(Text("Card \(i)").foregroundStyle(.primary))
                            .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
                        // El fondo gris hace que esta sombra sutil sea visible
                        // y da profundidad sin usar glass en content layer
                    }
                }
                .padding()
            }

            // FAB flotante con glass — capa de navegación
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button { } label: {
                        Image(systemName: "plus")
                            .font(.title2.bold())
                            .padding(20)
                    }
                    .glassEffect(.regular.tint(.blue).interactive(), in: .circle)
                    .padding()
                }
            }
        }
    }
}


// MARK: - CONCEPTO 9: Navegación nativa — glass automático
//
// Los componentes de navegación de iOS 26 ya tienen glass integrado.
// NO añadir .glassEffect() sobre ellos — es redundante e incorrecto.

/*
 Componentes con glass AUTOMÁTICO (no hace falta código):
 ─────────────────────────────────────────────────────────

 TabView { ... }
 // ✅ Tab bar inferior ya tiene glass

 NavigationStack { ... }
 // ✅ Navigation bar ya tiene glass

 .sheet { ... }
 // ✅ Sheets y modales ya tienen glass

 .tabViewStyle(.sidebarAdaptable)
 // ✅ Sidebar en iPad/Mac ya tiene glass

 ❌ NO hacer:
 TabView { ... }
     .glassEffect(...)           ← redundante, puede romper el rendering

 NavigationStack { ... }
     .background(.regularMaterial)  ← redundante en iOS 26
*/


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum LiquidGlass
// =============================================================================

enum LiquidGlass {

    // MARK: EJ 1 — ⭐⭐ Identifica el error
    // Cada fragmento tiene un uso incorrecto de glass. ¿Cuál es el error en cada uno?

    // Fragmento A:
    struct FragmentoA: View {
        var body: some View {
            List {
                ForEach(0..<5, id: \.self) { i in
                    Text("Item \(i)")
                        .padding()
                        .glassEffect(in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    // Fragmento B:
    struct FragmentoB: View {
        var body: some View {
            VStack(spacing: 16) {
                Button("Guardar") { }
                    .glassEffect(.regular.tint(.blue), in: .capsule)

                Button("Compartir") { }
                    .glassEffect(.regular.tint(.green), in: .capsule)

                Button("Eliminar") { }
                    .glassEffect(.regular.tint(.red), in: .capsule)
            }
        }
    }

    // Fragmento C:
    struct FragmentoC: View {
        var body: some View {
            TabView {
                Text("Inicio").tabItem { Label("Inicio", systemImage: "house") }
                Text("Perfil").tabItem { Label("Perfil", systemImage: "person") }
            }
            .glassEffect(in: RoundedRectangle(cornerRadius: 0))
        }
    }

    // Fragmento D:
    struct FragmentoD: View {
        var body: some View {
            Button { } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(.glass)
            .glassEffect(in: .circle)  // añadido "por si acaso"
        }
    }


    // MARK: EJ 2 — ⭐⭐⭐ GlassEffectContainer: ¿necesario o no?
    // Para cada caso, decide si es obligatorio usar GlassEffectContainer.
    // Justifica tu respuesta.

    // Caso A: Un único FAB en la esquina inferior derecha.
    struct CasoA: View {
        var body: some View {
            Button { } label: { Image(systemName: "plus").padding(20) }
                .glassEffect(.regular.interactive(), in: .circle)
            // ¿Necesita GlassEffectContainer?
        }
    }

    // Caso B: Dos botones en una toolbar inferior, separados 12pt.
    struct CasoB: View {
        var body: some View {
            HStack(spacing: 12) {
                Button { } label: { Image(systemName: "mic").padding(16) }
                    .glassEffect(in: .circle)

                Button { } label: { Image(systemName: "camera").padding(16) }
                    .glassEffect(in: .circle)
            }
            // ¿Necesita GlassEffectContainer?
        }
    }

    // Caso C: Un badge de notificación sobre un botón glass.
    struct CasoC: View {
        var body: some View {
            ZStack(alignment: .topTrailing) {
                Button { } label: { Image(systemName: "bell").padding(16) }
                    .glassEffect(in: .circle)

                Circle()
                    .fill(.red)
                    .frame(width: 12, height: 12)
                    .offset(x: 4, y: -4)
                // El badge es UIKit (no glass), pero si fuera glass:
                // .glassEffect(.regular.tint(.red), in: .circle)
                // ¿Necesitaría GlassEffectContainer?
            }
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ Implementa el glass correcto
    // Tienes una pantalla de reproductor de música con:
    // · Fondo: imagen de álbum oscurecida
    // · Botones: atrás, play/pausa, adelante — en la parte inferior
    // · Un botón de compartir — esquina superior derecha
    // · Los tres botones centrales deben hacer morphing play↔pausa
    //
    // Implementa la estructura correcta (sin lógica, solo la UI/glass).

    struct MusicPlayerExerciseView: View {
        @State private var isPlaying = false
        // TU CÓDIGO AQUÍ
        var body: some View {
            Text("Implementa el reproductor")
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐ Corrige el glass.clear incorrecto
    // Este código usa .clear incorrectamente. ¿Cuál es el problema?
    // ¿Cómo lo corregirías?

    struct PerfilView: View {
        var body: some View {
            VStack {
                Circle()
                    .fill(Color.blue.opacity(0.2))
                    .frame(width: 80, height: 80)
                    .overlay(Text("AR").font(.title.bold()))
                    .glassEffect(.clear, in: .circle)  // ← ¿correcto?

                Text("Armando")
                    .font(.title2)
            }
        }
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: diseña sin errores
    // Diseña una pantalla de onboarding con:
    // · Fondo: gradiente de colores vivos
    // · Centro: una tarjeta hero con icono y título de la app
    // · Abajo: botón "Empezar" (acción primaria, tint azul)
    //          botón "Ya tengo cuenta" (acción secundaria, sin tint)
    // · Los dos botones están a 16pt de distancia entre sí
    //
    // Requisitos:
    // 1. Aplica correctamente las reglas de tint (uno, en la primaria)
    // 2. Usa GlassEffectContainer donde sea necesario
    // 3. La tarjeta hero puede usar glass (es una pantalla de showcase, no content layer)
    // 4. El botón primario usa .interactive()
    // 5. Fondo con suficiente contraste para que el glass funcione

    struct OnboardingExerciseView: View {
        // TU CÓDIGO AQUÍ
        var body: some View {
            Text("Implementa el onboarding")
        }
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1 — Errores:
//
//   Fragmento A: Glass en celdas de List → INCORRECTO.
//     Las celdas son content layer. Glass solo en navigation layer.
//     Fix: eliminar .glassEffect(). Las celdas usan .background(.card) o similar.
//
//   Fragmento B: Múltiples tints distintos en la misma pantalla → INCORRECTO.
//     Regla: una pantalla → un tint → en la acción principal.
//     Fix: solo el botón "Guardar" (o el "Eliminar") lleva tint. El resto sin tint.
//     El color destructivo (.red) sí puede coexistir con el primario si son
//     los únicos dos, pero tres tints distintos rompen el principio de jerarquía.
//
//   Fragmento C: Aplicar .glassEffect() a TabView → INCORRECTO.
//     TabView ya tiene glass integrado en iOS 26.
//     Añadir .glassEffect() encima es redundante y puede romper el rendering.
//     Fix: eliminar el modificador completamente.
//
//   Fragmento D: .buttonStyle(.glass) + .glassEffect() simultáneamente → INCORRECTO.
//     .buttonStyle(.glass) YA incluye el glass. Añadir .glassEffect() encima
//     produce "doble cristal" visual incorrecto.
//     Fix: usar solo uno de los dos, nunca ambos.
//
//
// EJ 2 — GlassEffectContainer:
//
//   Caso A: NO necesita container. Un solo elemento glass — no hay composición.
//
//   Caso B: SÍ necesita container. Dos elementos glass adyacentes (12pt).
//     Sin container, cada cristal intenta lensear al otro → "doble cristal".
//     Fix: envolver en GlassEffectContainer(spacing: 12).
//
//   Caso C: Si el badge fuera glass, SÍ necesitaría container.
//     El badge glass y el botón glass están superpuestos → composición necesaria.
//     Fix: ZStack dentro de GlassEffectContainer(spacing: 0).
//     Con spacing: 0 → elementos que se tocan o superponen se fusionan.
//
//
// EJ 3 — Reproductor de música (estructura correcta):
//
//   struct MusicPlayerView: View {
//       @Namespace private var ns
//       @State private var isPlaying = false
//
//       var body: some View {
//           ZStack {
//               // Fondo: imagen oscurecida (habilita .clear si se quisiera)
//               Image("album").resizable().scaledToFill().ignoresSafeArea()
//               Color.black.opacity(0.4).ignoresSafeArea()  // dimming layer
//
//               VStack {
//                   // Compartir — navigation layer, un solo glass → sin container
//                   HStack {
//                       Spacer()
//                       Button { } label: { Image(systemName: "square.and.arrow.up").padding(14) }
//                           .glassEffect(in: .circle)
//                   }
//                   .padding(.horizontal)
//
//                   Spacer()
//
//                   // Controles — 3 glass juntos → GlassEffectContainer
//                   GlassEffectContainer(spacing: 20) {
//                       HStack(spacing: 20) {
//                           Button { } label: { Image(systemName: "backward.fill").padding(16) }
//                               .glassEffect(in: .circle)
//                               .glassEffectID("back", in: ns)
//
//                           Button { isPlaying.toggle() } label: {
//                               Image(systemName: isPlaying ? "pause.fill" : "play.fill")
//                                   .font(.title2).padding(22)
//                           }
//                           .glassEffect(.regular.tint(.white.opacity(0.2)).interactive(), in: .circle)
//                           .glassEffectID("playPause", in: ns)  // morphing play↔pausa
//
//                           Button { } label: { Image(systemName: "forward.fill").padding(16) }
//                               .glassEffect(in: .circle)
//                               .glassEffectID("forward", in: ns)
//                       }
//                   }
//                   .padding(.bottom, 60)
//               }
//           }
//       }
//   }
//
//
// EJ 4 — .clear en avatar de perfil:
//
//   Errores:
//   1. El avatar es content layer (información de perfil) → glass incorrecto.
//      Regla: glass solo en navigation layer.
//   2. Aunque fuera válido, .clear requiere estar sobre media-rich content
//      (foto, mapa, video) con un dimming layer. Aquí el fondo es blanco.
//   3. Un avatar no es una acción — no comunica navegación ni control.
//
//   Fix: eliminar .glassEffect() completamente. El avatar usa colores/opacidades
//   normales de SwiftUI.
//
//
// EJ 5 — Onboarding (estructura correcta):
//
//   struct OnboardingView: View {
//       var body: some View {
//           ZStack {
//               // Fondo con contraste — no blanco puro
//               LinearGradient(colors: [.indigo, .purple], startPoint: .top, endPoint: .bottom)
//                   .ignoresSafeArea()
//
//               VStack(spacing: 48) {
//                   Spacer()
//
//                   // Tarjeta hero — showcase context, glass aceptable
//                   // Un solo elemento → sin container
//                   VStack(spacing: 16) {
//                       Image(systemName: "star.fill").font(.system(size: 60))
//                       Text("Mi App").font(.largeTitle.bold())
//                   }
//                   .padding(40)
//                   .glassEffect(.regular.tint(.white.opacity(0.15)), in: RoundedRectangle(cornerRadius: 24))
//
//                   Spacer()
//
//                   // Botones — dos glass a 16pt → GlassEffectContainer
//                   GlassEffectContainer(spacing: 16) {
//                       VStack(spacing: 16) {
//                           // Primaria: tint + interactive
//                           Button("Empezar") { }
//                               .buttonStyle(.glassProminent)  // o .glassEffect(.regular.tint(.blue).interactive())
//                               .controlSize(.large)
//                               .buttonSizing(.flexible)
//
//                           // Secundaria: sin tint
//                           Button("Ya tengo cuenta") { }
//                               .buttonStyle(.glass)           // sin tint
//                               .controlSize(.large)
//                               .buttonSizing(.flexible)
//                       }
//                   }
//                   .padding(.horizontal, 32)
//                   .padding(.bottom, 48)
//               }
//           }
//       }
//   }
//
//   Puntos clave:
//   · Un solo tint (azul en el botón primario)
//   · GlassEffectContainer porque dos glass a 16pt
//   · Fondo con gradiente oscuro → el glass funciona bien
//   · .interactive() en el botón primario (es la acción principal de la pantalla)
//   · La tarjeta hero está dentro de un contexto showcase → glass aceptable
