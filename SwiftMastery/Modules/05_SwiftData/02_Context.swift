// =============================================================================
// MÓDULO 05 · SwiftData — ModelContainer y ModelContext
// =============================================================================
// Prerequisito: 01_Model.swift
// Nivel: Intermedio → Senior
// =============================================================================

import SwiftData
import SwiftUI
import Foundation


// MARK: - ¿QUÉ es ModelContainer?
//
// ModelContainer es el equivalente a NSPersistentContainer en CoreData.
// Es el objeto raíz que:
// 1. Configura el esquema (qué modelos existen)
// 2. Abre la base de datos SQLite (o crea una en memoria para tests)
// 3. Provee el ModelContext principal (mainContext)
// 4. Gestiona la pila de persistencia completa
//
// Suele crearse UNA sola vez en la app (en App struct o SceneDelegate).


// MARK: - CONCEPTO 1: Configurar ModelContainer

@Model final class Nota {
    var texto: String
    var fecha: Date
    init(texto: String) {
        self.texto = texto
        self.fecha = Date()
    }
}

// Configuración básica — SwiftData elige la ubicación del SQLite automáticamente
func crearContainerBasico() throws -> ModelContainer {
    let schema = Schema([Nota.self])
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
    return try ModelContainer(for: schema, configurations: config)
}

// Configuración en memoria — ideal para tests y previews
func crearContainerEnMemoria() throws -> ModelContainer {
    let schema = Schema([Nota.self])
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: config)
}

// Forma compacta (SwiftData infiere el Schema de los tipos)
func crearContainerCompacto() throws -> ModelContainer {
    try ModelContainer(for: Nota.self)
}


// MARK: - CONCEPTO 2: ModelContext — el centro de operaciones
//
// ModelContext es el equivalente a NSManagedObjectContext.
// Gestiona un "grafo" de objetos en memoria que eventualmente se persisten.
//
// Operaciones CRUD:
// - insert(_:)   → registra un nuevo objeto para persistir
// - delete(_:)   → marca un objeto para borrar
// - fetch(_:)    → carga objetos con un FetchDescriptor
// - save()       → escribe los cambios pendientes a disco
//
// Hay un mainContext por container (en el MainActor).
// Puedes crear contextos adicionales para background.

@MainActor
func ejemploCRUD(container: ModelContainer) throws {
    let context = container.mainContext

    // CREATE — insertar una nueva nota
    let nota = Nota(texto: "Mi primera nota")
    context.insert(nota)

    // READ — ver más en 03_Queries.swift
    let descriptor = FetchDescriptor<Nota>()
    let notas = try context.fetch(descriptor)
    print("Notas: \(notas.count)")

    // UPDATE — modificar directamente (change tracking automático)
    nota.texto = "Texto actualizado"

    // DELETE
    context.delete(nota)

    // SAVE — escribe todos los cambios pendientes
    try context.save()
}


// MARK: - CONCEPTO 3: Autosave
//
// Por defecto, mainContext tiene autosave activado.
// SwiftData guarda automáticamente:
// - Cuando la app pasa a background
// - Antes de terminar la app
// - En ciertos puntos del RunLoop
//
// Puedes desactivarlo para control manual:

func ejemploAutosave(container: ModelContainer) throws -> ModelContainer {
    let schema = Schema([Nota.self])
    // autosaveEnabled: false → tú controlas cuándo llamar save()
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
    return try ModelContainer(for: schema, configurations: config)
    // Nota: autosaveEnabled se configura en ModelContext, no en ModelConfiguration
}

// Desactivar autosave en el contexto directamente
@MainActor
func desactivarAutosave(container: ModelContainer) {
    container.mainContext.autosaveEnabled = false
    // Ahora debes llamar try context.save() manualmente
}


// MARK: - CONCEPTO 4: Contextos en background
//
// Para operaciones costosas (importar 10.000 registros) NO uses mainContext.
// Eso bloquearía la UI.
//
// Solución: crear un contexto en background con ModelContext(container).
// Los cambios en background se "mergean" automáticamente al mainContext.
//
// IMPORTANTE: ModelContext NO es Sendable.
// Debes crear el contexto DENTRO del Task, en el mismo contexto de concurrencia.

func importarDatosEnBackground(container: ModelContainer, textos: [String]) async throws {
    // ModelContext se crea en el Task — no se puede pasar entre actores
    let context = ModelContext(container)

    for texto in textos {
        let nota = Nota(texto: texto)
        context.insert(nota)
    }

    // Guardar en background — no bloquea la UI
    try context.save()
    // SwiftData hace merge automático con mainContext
}


// MARK: - CONCEPTO 5: Integrar con SwiftUI

// La forma canónica: inyectar el container al inicio de la app
struct SwiftDataApp: App {
    var body: some Scene {
        WindowGroup {
            ContentViewSD()
        }
        .modelContainer(for: Nota.self)  // crea y provee el container
    }
}

struct ContentViewSD: View {
    // @Environment da acceso al modelContext del container inyectado
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Button("Añadir nota") {
            let nota = Nota(texto: "Nueva nota")
            modelContext.insert(nota)
            // autosave guardará automáticamente
        }
    }
}


// MARK: - CONCEPTO 6: Errores comunes
//
// ❌ ERROR 1: Usar el mismo ModelContext en múltiples threads
//   let ctx = container.mainContext
//   Task.detached { ctx.insert(nota) }  // CRASH — mainContext es @MainActor
//
// ✅ CORRECTO:
//   Task.detached {
//       let ctx = ModelContext(container)  // nuevo contexto en este hilo
//       ctx.insert(nota)
//       try ctx.save()
//   }
//
// ❌ ERROR 2: No llamar save() cuando autosave está desactivado
//   → los cambios se pierden al destruir el contexto
//
// ❌ ERROR 3: Insertar en un contexto y leer en otro sin sincronizar
//   → el contexto B no ve los cambios hasta que A hace save()
//   → después del save, SwiftData notifica al mainContext que haga merge


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum SwiftDataContext
// =============================================================================

enum SwiftDataContext {

    // MARK: EJ 1 — ⭐⭐ Crear un ModelContainer para tests
    // Implementa una función `makeTestContainer()` que devuelva
    // un ModelContainer con Nota en memoria (sin persistir en disco).
    // ¿Por qué es importante para tests?

    // TODO: implementa makeTestContainer()


    // MARK: EJ 2 — ⭐⭐⭐ CRUD básico
    // Usando un container en memoria, implementa:
    // 1. Insertar 3 notas con textos distintos
    // 2. Leer todas las notas con fetch
    // 3. Borrar la primera nota
    // 4. Guardar y verificar que quedan 2 notas

    @MainActor
    static func ej2(container: ModelContainer) throws {
        // TODO: implementa el CRUD
    }


    // MARK: EJ 3 — ⭐⭐⭐ Background import
    // Implementa `importarNotas(textos:container:)` que inserte
    // un array de textos en background sin bloquear la UI.
    // Pista: usa Task + ModelContext(container)

    static func importarNotas(textos: [String], container: ModelContainer) async throws {
        // TODO: implementa el import en background
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: ¿qué imprime este código?
    // Analiza qué sucede cuando se ejecuta este código.
    // ¿Los cambios del background context son visibles inmediatamente en main?

    @MainActor
    static func ej4(container: ModelContainer) async throws {
        let mainCtx = container.mainContext

        // Insertamos en background
        await Task.detached {
            let bgCtx = ModelContext(container)
            let nota = Nota(texto: "Desde background")
            bgCtx.insert(nota)
            try? bgCtx.save()
        }.value

        // ¿Cuántas notas hay aquí?
        let notas = try mainCtx.fetch(FetchDescriptor<Nota>())
        print("Notas en main: \(notas.count)")
        // TODO: explica si es 0 o 1 y por qué
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: diseño de la capa de datos
    // Diseña un `NotasRepository` que:
    // - Reciba ModelContainer en el init
    // - Exponga func cargarNotas() async throws -> [Nota]
    // - Exponga func guardarNota(texto: String) async throws
    // - Use background context para operaciones de escritura
    // - Use mainContext para lectura (para ser compatible con @Query)

    // TODO: implementa NotasRepository

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   func makeTestContainer() throws -> ModelContainer {
//       let schema = Schema([Nota.self])
//       let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
//       return try ModelContainer(for: schema, configurations: config)
//   }
//   Importante para tests porque: no contamina el SQLite de producción,
//   cada test parte de un estado limpio, y los tests son más rápidos (RAM vs disco).
//
// EJ 2:
//   let ctx = container.mainContext
//   let n1 = Nota(texto: "A"); ctx.insert(n1)
//   let n2 = Nota(texto: "B"); ctx.insert(n2)
//   let n3 = Nota(texto: "C"); ctx.insert(n3)
//   let todas = try ctx.fetch(FetchDescriptor<Nota>())  // 3 notas
//   ctx.delete(todas[0])
//   try ctx.save()
//   let restantes = try ctx.fetch(FetchDescriptor<Nota>())  // 2 notas
//
// EJ 3:
//   static func importarNotas(textos: [String], container: ModelContainer) async throws {
//       try await Task.detached {
//           let ctx = ModelContext(container)
//           for texto in textos {
//               ctx.insert(Nota(texto: texto))
//           }
//           try ctx.save()
//       }.value
//   }
//
// EJ 4:
//   Imprime "Notas en main: 1" (después del merge automático).
//   Cuando el background context hace save(), SwiftData notifica al mainContext
//   que hay cambios disponibles. El mainContext hace merge automático.
//   El fetch en main DESPUÉS del save del background context verá los nuevos datos.
//   Si el fetch fuera ANTES del save del background → vería 0.
//
// EJ 5:
//   @MainActor
//   final class NotasRepository {
//       private let container: ModelContainer
//
//       init(container: ModelContainer) { self.container = container }
//
//       func cargarNotas() throws -> [Nota] {
//           try container.mainContext.fetch(FetchDescriptor<Nota>())
//       }
//
//       func guardarNota(texto: String) async throws {
//           try await Task.detached { [container] in
//               let ctx = ModelContext(container)
//               ctx.insert(Nota(texto: texto))
//               try ctx.save()
//           }.value
//       }
//   }
