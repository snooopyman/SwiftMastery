// =============================================================================
// MÓDULO 05 · SwiftData — @Query, FetchDescriptor y Predicates
// =============================================================================
// Prerequisito: 01_Model.swift · 02_Context.swift
// Nivel: Intermedio → Senior
// =============================================================================

import SwiftData
import SwiftUI
import Foundation


// MARK: - Modelo de referencia para este fichero

@Model final class Producto {
    var nombre: String
    var precio: Double
    var categoria: String
    var disponible: Bool
    var fechaAlta: Date

    init(nombre: String, precio: Double, categoria: String, disponible: Bool = true) {
        self.nombre = nombre
        self.precio = precio
        self.categoria = categoria
        self.disponible = disponible
        self.fechaAlta = Date()
    }
}


// MARK: - ¿QUÉ son las Queries en SwiftData?
//
// SwiftData ofrece DOS formas de consultar datos:
//
// 1. @Query — property wrapper para SwiftUI.
//    Observa cambios en tiempo real y re-renderiza la vista automáticamente.
//    Solo puede usarse en Views (igual que @State).
//
// 2. FetchDescriptor + context.fetch(_:) — imperativo, para código no-UI.
//    Útil en repositories, background tasks, tests.
//
// Los Predicates (#Predicate) reemplazaron NSPredicate con type-safety
// y verificación en tiempo de compilación (Swift 5.9+).


// MARK: - CONCEPTO 1: @Query básico

struct ListaProductos: View {
    // @Query carga y observa TODOS los productos, ordenados por nombre
    @Query(sort: \Producto.nombre) private var productos: [Producto]

    var body: some View {
        List(productos) { producto in
            VStack(alignment: .leading) {
                Text(producto.nombre)
                Text("€\(producto.precio, specifier: "%.2f")")
                    .foregroundStyle(.secondary)
            }
        }
    }
}


// MARK: - CONCEPTO 2: @Query con filtro y ordenación

struct ProductosDisponibles: View {
    // Filtrar: solo disponibles
    // Ordenar: por precio ascendente
    @Query(
        filter: #Predicate<Producto> { $0.disponible == true },
        sort: \Producto.precio,
        order: .forward
    ) private var productos: [Producto]

    var body: some View {
        List(productos) { producto in
            Text("\(producto.nombre) — €\(producto.precio, specifier: "%.2f")")
        }
    }
}


// MARK: - CONCEPTO 3: @Query dinámico
//
// Para cambiar el filtro en tiempo de ejecución (ej: barra de búsqueda),
// hay que pasar la Query como parámetro o reconstruir la vista.
// No puedes mutar @Query directamente — es inmutable después de init.
//
// Patrón: recibir el FetchDescriptor o el filtro desde el padre.

struct BuscadorProductos: View {
    let categoria: String

    // El init recibe el filtro dinámico
    @Query private var productos: [Producto]

    init(categoria: String) {
        self.categoria = categoria
        // Construir la query en el init con el valor dinámico
        _productos = Query(
            filter: #Predicate<Producto> { $0.categoria == categoria },
            sort: \Producto.nombre
        )
    }

    var body: some View {
        List(productos) { p in Text(p.nombre) }
    }
}


// MARK: - CONCEPTO 4: FetchDescriptor — queries imperativas
//
// FetchDescriptor<T> es la forma de hacer fetch desde código no-UI.
// Equivale a NSFetchRequest en CoreData.
//
// Propiedades clave:
// - predicate: #Predicate<T>?
// - sortBy: [SortDescriptor<T>]
// - fetchLimit: Int?  → LIMIT en SQL
// - fetchOffset: Int? → OFFSET en SQL (paginación)
// - includePendingChanges: Bool (incluir cambios no guardados)

@MainActor
func fetchProductosCaros(context: ModelContext) throws -> [Producto] {
    var descriptor = FetchDescriptor<Producto>(
        predicate: #Predicate { $0.precio > 100 },
        sortBy: [SortDescriptor(\Producto.precio, order: .reverse)]
    )
    descriptor.fetchLimit = 10  // solo los 10 más caros

    return try context.fetch(descriptor)
}


// MARK: - CONCEPTO 5: #Predicate — type-safe y verificado en compilación
//
// #Predicate reemplaza NSPredicate (strings con errores en runtime).
// Se verifica EN COMPILACIÓN — si escribes mal un keyPath, no compila.
//
// Operadores soportados: ==, !=, <, >, <=, >=, &&, ||, !
// Métodos de String: .contains(), .localizedStandardContains(), .hasPrefix()
// Opcionales: usar flatMap o nil-coalescing dentro del predicate

func predicadosEjemplos() {
    // Comparación simple
    let _ = #Predicate<Producto> { $0.precio > 50 }

    // Combinación con &&
    let _ = #Predicate<Producto> { $0.disponible && $0.precio < 200 }

    // Búsqueda en string (case-insensitive, locale-aware)
    let _ = #Predicate<Producto> { $0.nombre.localizedStandardContains("iPhone") }

    // OR
    let _ = #Predicate<Producto> { $0.categoria == "Electrónica" || $0.categoria == "Informática" }

    // Negación
    let _ = #Predicate<Producto> { !$0.disponible }
}


// MARK: - CONCEPTO 6: SortDescriptor
//
// SortDescriptor reemplaza NSSortDescriptor con type-safety.
// Se puede componer un array para ordenación múltiple.

func fetchOrdenadoMultiple(context: ModelContext) throws -> [Producto] {
    var descriptor = FetchDescriptor<Producto>(
        sortBy: [
            SortDescriptor(\Producto.categoria),      // primero por categoría
            SortDescriptor(\Producto.precio, order: .reverse)  // luego por precio desc
        ]
    )
    descriptor.fetchLimit = 50
    return try context.fetch(descriptor)
}


// MARK: - CONCEPTO 7: fetchCount — eficiencia
//
// Si solo necesitas el número de registros, usa fetchCount.
// Es mucho más eficiente que fetch + .count porque evita cargar los objetos.

@MainActor
func contarProductosDisponibles(context: ModelContext) throws -> Int {
    let descriptor = FetchDescriptor<Producto>(
        predicate: #Predicate { $0.disponible }
    )
    return try context.fetchCount(descriptor)
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum SwiftDataQueries
// =============================================================================

enum SwiftDataQueries {

    // MARK: EJ 1 — ⭐⭐ @Query básico
    // Crea una vista `ListaProductosBaratos` que muestre
    // solo productos con precio < 50, ordenados por nombre ascendente.

    // TODO: implementa la vista


    // MARK: EJ 2 — ⭐⭐⭐ FetchDescriptor con paginación
    // Implementa `fetchPagina(numero:tamano:context:)` que devuelva
    // los productos de una página concreta (fetchOffset + fetchLimit).
    // Página 0 = primeros N productos, página 1 = siguientes N, etc.

    static func fetchPagina(
        numero: Int,
        tamano: Int,
        context: ModelContext
    ) throws -> [Producto] {
        // TODO: implementa la paginación con FetchDescriptor
        return []
    }


    // MARK: EJ 3 — ⭐⭐⭐ #Predicate compuesto
    // Crea un FetchDescriptor que devuelva productos:
    // - disponibles
    // - precio entre 20 y 200 (inclusive)
    // - nombre contiene el texto de búsqueda (case-insensitive)
    // Parámetro de búsqueda: String

    static func buscarProductos(
        texto: String,
        context: ModelContext
    ) throws -> [Producto] {
        // TODO: construye el predicado compuesto
        return []
    }


    // MARK: EJ 4 — ⭐⭐⭐ @Query dinámico
    // Crea una vista `FiltroCategoria` que:
    // - Tenga un Picker con categorías ["Todos", "Electrónica", "Ropa", "Hogar"]
    // - Cuando se selecciona "Todos" muestra todos los productos
    // - Cuando se selecciona una categoría, filtra por ella
    // Pista: necesitas una vista hija que reciba la categoría y construya @Query en su init.

    // TODO: implementa FiltroCategoria y su vista hija


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: rendimiento
    // Tienes 100.000 productos en la DB. El usuario ve una lista paginada.
    // ¿Qué técnicas usarías para que la lista sea fluida?
    // ¿Qué diferencia hay entre @Query y FetchDescriptor para este caso?
    // ¿Cuándo usarías fetchCount en lugar de fetch?
    // (Ejercicio teórico — responde como comentario)

    // TODO: escribe tu respuesta aquí

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   struct ListaProductosBaratos: View {
//       @Query(
//           filter: #Predicate<Producto> { $0.precio < 50 },
//           sort: \Producto.nombre
//       ) private var productos: [Producto]
//
//       var body: some View {
//           List(productos) { p in Text(p.nombre) }
//       }
//   }
//
// EJ 2:
//   static func fetchPagina(numero: Int, tamano: Int, context: ModelContext) throws -> [Producto] {
//       var descriptor = FetchDescriptor<Producto>(
//           sortBy: [SortDescriptor(\Producto.nombre)]
//       )
//       descriptor.fetchOffset = numero * tamano
//       descriptor.fetchLimit = tamano
//       return try context.fetch(descriptor)
//   }
//
// EJ 3:
//   static func buscarProductos(texto: String, context: ModelContext) throws -> [Producto] {
//       let descriptor = FetchDescriptor<Producto>(
//           predicate: #Predicate<Producto> {
//               $0.disponible &&
//               $0.precio >= 20 &&
//               $0.precio <= 200 &&
//               $0.nombre.localizedStandardContains(texto)
//           },
//           sortBy: [SortDescriptor(\Producto.nombre)]
//       )
//       return try context.fetch(descriptor)
//   }
//
// EJ 4:
//   struct FiltroCategoria: View {
//       @State private var categoriaSeleccionada = "Todos"
//       let categorias = ["Todos", "Electrónica", "Ropa", "Hogar"]
//
//       var body: some View {
//           VStack {
//               Picker("Categoría", selection: $categoriaSeleccionada) {
//                   ForEach(categorias, id: \.self) { Text($0) }
//               }.pickerStyle(.segmented)
//               if categoriaSeleccionada == "Todos" {
//                   ListaTodosProductos()
//               } else {
//                   ListaCategoria(categoria: categoriaSeleccionada)
//               }
//           }
//       }
//   }
//   struct ListaTodosProductos: View {
//       @Query(sort: \Producto.nombre) var productos: [Producto]
//       var body: some View { List(productos) { Text($0.nombre) } }
//   }
//   struct ListaCategoria: View {
//       @Query var productos: [Producto]
//       init(categoria: String) {
//           _productos = Query(
//               filter: #Predicate { $0.categoria == categoria },
//               sort: \Producto.nombre
//           )
//       }
//       var body: some View { List(productos) { Text($0.nombre) } }
//   }
//
// EJ 5: Estrategias para 100.000 registros:
//   - fetchLimit + fetchOffset para paginación → no cargar todo en memoria
//   - @Query con fetchLimit si la vista solo necesita N elementos visibles
//   - fetchCount para mostrar el total sin cargar objetos ("10.000 productos")
//   - @Query recarga automáticamente con cambios → conveniente para UI pero
//     puede ser costoso si no filtra — FetchDescriptor con fetchLimit es más controlado
//   - Lazy loading con List (SwiftUI ya es lazy por defecto en List/LazyVStack)
//   - Índices en SQLite configurables en futuras versiones de SwiftData
//   - @Query es mejor para binding UI porque observa cambios;
//     FetchDescriptor es mejor para operaciones puntuales y tests
