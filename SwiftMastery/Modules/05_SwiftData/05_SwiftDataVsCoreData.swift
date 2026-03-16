// =============================================================================
// MÓDULO 05 · SwiftData — SwiftData vs CoreData
// =============================================================================
// Prerequisito: 01_Model.swift → 04_Migrations.swift
// Nivel: Senior
// =============================================================================

import SwiftData
import CoreData
import Foundation


// MARK: - ¿POR QUÉ saber los dos?
//
// En 2026, la mayoría de apps nuevas usan SwiftData.
// Pero en proyectos con años de historia, CoreData sigue dominando.
//
// Un senior debe:
// 1. Saber leer y modificar código CoreData legacy
// 2. Evaluar si migrar merece la pena (a veces NO)
// 3. Conocer los casos donde CoreData aún es superior
// 4. Saber cómo hacer interop CoreData ↔ SwiftData durante una migración gradual


// MARK: - CONCEPTO 1: Comparativa directa
//
// ┌─────────────────────────┬──────────────────────┬───────────────────────┐
// │ Característica          │ SwiftData             │ CoreData              │
// ├─────────────────────────┼──────────────────────┼───────────────────────┤
// │ Definición de esquema   │ Macros Swift (@Model) │ .xcdatamodeld (XML)   │
// │ Type safety             │ ✅ Compilación         │ ⚠️ Runtime (NSObject) │
// │ Concurrencia            │ ✅ Swift Concurrency   │ ⚠️ perform/performAndWait│
// │ SwiftUI integration     │ ✅ @Query nativo        │ ✅ @FetchRequest       │
// │ iOS mínimo              │ iOS 17+               │ iOS 3+                │
// │ Predicados              │ #Predicate (typesafe) │ NSPredicate (strings) │
// │ Migraciones             │ VersionedSchema       │ NSMigrationManager    │
// │ CloudKit sync           │ ✅ Automático           │ ✅ NSPersistentCloud…  │
// │ Batch operations        │ ⚠️ Limitado (2026)     │ ✅ NSBatchInsert/Delete│
// │ Faulting                │ Automático            │ Automático            │
// │ Relaciones complejas    │ ✅ Declarativo          │ ✅ Maduro y flexible   │
// │ Performance tuning      │ ⚠️ Menos control        │ ✅ Máximo control      │
// │ Testing                 │ ✅ In-memory fácil     │ ✅ In-memory disponible│
// └─────────────────────────┴──────────────────────┴───────────────────────┘


// MARK: - CONCEPTO 2: El mismo SQLite
//
// CRÍTICO: SwiftData y CoreData comparten el mismo store SQLite.
// No son frameworks incompatibles — son dos APIs sobre la misma base.
//
// Esto significa:
// - Puedes tener ambos en la misma app durante migración gradual
// - Un NSPersistentContainer puede abrir el mismo archivo que ModelContainer
// - Los datos son los mismos — solo cambia la API de acceso
//
// Para interop: usa ModelConfiguration con la URL del store CoreData existente.

// ── CoreData (API legacy) ────────────────────────────────────────────────────
func crearStackCoreData() -> NSPersistentContainer {
    let container = NSPersistentContainer(name: "MiModelo")
    container.loadPersistentStores { _, error in
        if let error { fatalError("CoreData error: \(error)") }
    }
    return container
}

// ── SwiftData apuntando al mismo SQLite que CoreData ────────────────────────
func crearStackSwiftDataInterop(urlSQLite: URL) throws -> ModelContainer {
    let config = ModelConfiguration(url: urlSQLite)
    return try ModelContainer(for: EsquemaInterop.Articulo.self, configurations: config)
}

enum EsquemaInterop: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Articulo.self] }

    @Model final class Articulo {
        var titulo: String
        init(titulo: String) { self.titulo = titulo }
    }
}


// MARK: - CONCEPTO 3: Cuándo CoreData sigue siendo mejor
//
// 1. BATCH OPERATIONS
//    CoreData: NSBatchInsertRequest → inserta 100k registros en una sola llamada SQL
//    SwiftData (iOS 17-18): no tiene equivalente → tienes que iterar y insertar uno a uno
//    → Si tu app hace imports masivos frecuentes, CoreData gana en rendimiento
//
// 2. SOPORTE iOS < 17
//    SwiftData requiere iOS 17+.
//    Si debes soportar iOS 16 o anterior → CoreData obligatorio
//
// 3. MODELOS MUY COMPLEJOS
//    CoreData tiene 20 años de optimizaciones.
//    Relaciones muy profundas, faulting personalizado, fetched properties...
//    CoreData ofrece más knobs para tuning.
//
// 4. PROYECTOS LEGACY GRANDES
//    Migrar 200 entidades CoreData a SwiftData puede tomar meses.
//    A veces mantener CoreData es más pragmático que reescribir.


// MARK: - CONCEPTO 4: Cuándo SwiftData es la elección correcta
//
// 1. PROYECTO NUEVO con iOS 17+ target
//    No hay razón para empezar con CoreData en 2026.
//
// 2. INTEGRACIÓN SWIFTUI
//    @Query es más ergonómico que @FetchRequest con NSPredicate.
//    El código es más seguro y más legible.
//
// 3. SWIFT CONCURRENCY
//    CoreData con async/await es posible pero verboso (perform/performAndWait).
//    SwiftData es async-native.
//
// 4. MANTENIBILIDAD
//    Esquema en código Swift vs XML → más fácil de revisar en PR,
//    más fácil de refactorizar con Xcode rename.


// MARK: - CONCEPTO 5: Estrategia de migración gradual CoreData → SwiftData
//
// Opción A: Big Bang (todo de golpe)
//   - Conviertes todos los modelos a @Model
//   - Arriesgado en apps grandes con muchos usuarios
//   - Solo recomendable en apps pequeñas o nuevas features
//
// Opción B: Módulo a módulo (más seguro)
//   1. Añade SwiftData como capa nueva (mismo SQLite)
//   2. Migra un módulo a SwiftData, mantén el resto en CoreData
//   3. Valida en producción
//   4. Repite con el siguiente módulo
//   5. Cuando todo esté migrado, elimina CoreData
//
// Opción C: Solo nuevas features en SwiftData
//   - Las features existentes se quedan en CoreData
//   - Solo código nuevo usa SwiftData
//   - La deuda técnica nunca desaparece pero el riesgo es mínimo


// MARK: - CONCEPTO 6: NSPredicate vs #Predicate — el contraste más claro

// ── CoreData: NSPredicate con strings — error en RUNTIME ─────────────────────
func fetchCoreData(context: NSManagedObjectContext) -> [NSManagedObject] {
    let request = NSFetchRequest<NSManagedObject>(entityName: "Producto")
    // ❌ Error de typo → crash en runtime, no en compilación
    request.predicate = NSPredicate(format: "preciooo > %d", 100)
    return (try? context.fetch(request)) ?? []
}

// ── SwiftData: #Predicate type-safe — error en COMPILACIÓN ───────────────────
// let descriptor = FetchDescriptor<Producto>(
//     predicate: #Predicate { $0.preciooo > 100 }  // ❌ no compila — typo detectado
// )
// Con el nombre correcto:
// let descriptor = FetchDescriptor<Producto>(
//     predicate: #Predicate { $0.precio > 100 }    // ✅ compila
// )


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum SwiftDataVsCoreData
// =============================================================================

enum SwiftDataVsCoreData {

    // MARK: EJ 1 — ⭐⭐ Decisión arquitectónica
    // Para cada escenario, ¿usarías SwiftData o CoreData? Justifica.
    //
    // a) App nueva de notas, iOS 17+, equipo de 2 personas
    // b) App bancaria con iOS 15+, 5 millones de usuarios, 50 entidades
    // c) App que importa catálogos de 200.000 productos desde un API
    // d) App legacy de iOS con 100k líneas usando CoreData desde iOS 9
    // e) App nueva que usará CloudKit sync y tiene modelo simple
    //
    // TODO: responde aquí como comentario


    // MARK: EJ 2 — ⭐⭐⭐ Leer código CoreData
    // Traduce este código CoreData a su equivalente SwiftData.
    // No necesitas el modelo CoreData real — céntrate en la estructura.

    @MainActor
    static func fetchCoreDateEJ2(context: NSManagedObjectContext) {
        let request = NSFetchRequest<NSManagedObject>(entityName: "Tarea")
        request.predicate = NSPredicate(format: "completada == NO AND prioridad > %d", 1)
        request.sortDescriptors = [NSSortDescriptor(key: "fechaCreacion", ascending: false)]
        request.fetchLimit = 20

        // let resultados = try context.fetch(request)
        _ = request
    }

    // TODO: escribe aquí el equivalente con FetchDescriptor y #Predicate


    // MARK: EJ 3 — ⭐⭐⭐ Concurrencia CoreData vs SwiftData
    // ¿Cuál es el problema de este código CoreData?
    // ¿Cómo lo escribirías en SwiftData?

    static func problemaConCurrencia(container: NSPersistentContainer) {
        // ❌ Problema: usando el viewContext (MainActor) desde un thread background
        Task.detached {
            let context = container.viewContext  // viewContext es del main thread
            let request = NSFetchRequest<NSManagedObject>(entityName: "Nota")
            // let notas = try context.fetch(request)  // POSIBLE CRASH
            _ = context
            _ = request
        }
    }

    // TODO: escribe la versión correcta con CoreData Y la versión SwiftData


    // MARK: EJ 4 — ⭐⭐⭐⭐ Interop en migración gradual
    // Tienes una app con CoreData. Quieres añadir una nueva feature
    // usando SwiftData. Ambos deben compartir el mismo SQLite.
    // ¿Qué pasos seguirías? ¿Qué precauciones tomarías?
    // (Ejercicio teórico — responde como comentario)

    // TODO: describe tu estrategia


    // MARK: EJ 5 — ⭐⭐⭐⭐⭐ Senior: evaluación completa
    // Tu empresa tiene una app de gestión de inventario con:
    // - iOS 16+ (deben mantener soporte)
    // - 80 entidades CoreData bien testeadas
    // - Importaciones batch de 50.000 registros cada hora
    // - Equipo de 8 desarrolladores con experiencia media en CoreData
    // ¿Recomendarías migrar a SwiftData ahora? ¿Cuándo sería el momento?
    // ¿Qué factores cambiarían tu decisión?
    // (Ejercicio teórico — responde como comentario)

    // TODO: escribe tu evaluación
}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   a) SwiftData — proyecto nuevo, iOS 17+, team pequeño: menos boilerplate, más productivo
//   b) CoreData — iOS 15+, legacy, alto riesgo: migración de 5M usuarios no vale el riesgo ahora
//   c) CoreData — NSBatchInsertRequest es crítico para 200k registros en rendimiento
//   d) CoreData — no toques lo que funciona; considera SwiftData solo en nuevas features
//   e) SwiftData — CloudKit + modelo simple + iOS 17+ es el caso ideal para SwiftData
//
// EJ 2: Equivalente SwiftData
//   @Model final class TareaSD {
//       var completada: Bool; var prioridad: Int; var fechaCreacion: Date
//       init() { completada=false; prioridad=1; fechaCreacion=Date() }
//   }
//   var descriptor = FetchDescriptor<TareaSD>(
//       predicate: #Predicate { !$0.completada && $0.prioridad > 1 },
//       sortBy: [SortDescriptor(\TareaSD.fechaCreacion, order: .reverse)]
//   )
//   descriptor.fetchLimit = 20
//   let tareas = try context.fetch(descriptor)
//
// EJ 3: Problema CoreData — usar viewContext desde thread background
//   // CoreData correcto: newBackgroundContext()
//   Task.detached {
//       let bgContext = container.newBackgroundContext()
//       bgContext.perform {
//           let request = NSFetchRequest<NSManagedObject>(entityName: "Nota")
//           let notas = try? bgContext.fetch(request)
//       }
//   }
//   // SwiftData equivalente:
//   Task.detached {
//       let ctx = ModelContext(swiftDataContainer)
//       let notas = try ctx.fetch(FetchDescriptor<NotaSD>())
//   }
//
// EJ 4: Estrategia de interop
//   1. Obtener la URL del SQLite existente de CoreData
//      (NSPersistentContainer.persistentStoreCoordinator.persistentStores[0].url)
//   2. Crear ModelConfiguration con esa misma URL
//   3. Definir solo los modelos SwiftData para las NUEVAS entidades (no las CoreData)
//   4. Evitar crear modelos SwiftData con el mismo nombre que entidades CoreData existentes
//   5. Testear exhaustivamente que ambos stacks pueden operar sin corromper el SQLite
//   6. PRECAUCIÓN: SwiftData y CoreData pueden entrar en conflicto si modifican
//      las mismas tablas — mantenerlos en entidades separadas durante la transición
//
// EJ 5: Evaluación
//   Recomendación: NO migrar ahora. Planificar para dentro de 12-18 meses.
//   Razones para no migrar ahora:
//   - iOS 16 elimina SwiftData completamente
//   - NSBatchInsertRequest para 50k/hora es crítico — SwiftData no tiene equivalente
//   - 80 entidades bien testeadas → riesgo alto de regresiones
//   - Equipo necesita formación → productividad baja durante la transición
//   Factores que cambiarían la decisión:
//   - Subir deployment target a iOS 17 → SwiftData disponible
//   - SwiftData añade batch operations (posible en iOS 19+)
//   - Nueva feature grande que se puede hacer verde-field en SwiftData
//   - Equipo tiene capacidad de 3-6 meses de migración gradual sin presión
//   Estrategia futura: módulo a módulo, empezando por las entidades más simples
