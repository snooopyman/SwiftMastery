// =============================================================================
// MÓDULO 05 · SwiftData — Migraciones y Versionado de Esquema
// =============================================================================
// Prerequisito: 01_Model.swift · 02_Context.swift
// Nivel: Senior
// =============================================================================

import SwiftData
import Foundation


// MARK: - ¿POR QUÉ son necesarias las migraciones?
//
// Cuando lanzas la v1 de tu app, SwiftData crea el esquema en SQLite.
// Si en v2 cambias el esquema (renombrar campo, añadir columna, cambiar tipo),
// el SQLite de los usuarios en v1 no tiene esa estructura.
//
// Sin migración → crash al abrir la DB con esquema incompatible.
// Con migración → SwiftData transforma la DB antigua al nuevo esquema.
//
// Un senior debe saber:
// 1. Cuándo se necesita migración (no todo cambio lo requiere)
// 2. Diferencia entre migración ligera (automática) y pesada (manual)
// 3. Cómo implementar SchemaMigrationPlan
// 4. Cómo testear migraciones


// MARK: - CONCEPTO 1: VersionedSchema
//
// Para versionar el esquema, envuelves tus modelos en un enum
// que conforma VersionedSchema.
// Cada versión es un enum separado con sus propios tipos @Model.
//
// Nota: los modelos de versiones antiguas se declaran como clases anidadas
// dentro del enum de esa versión.

// ── Versión 1: esquema inicial ──────────────────────────────────────────────
enum EsquemaV1: VersionedSchema {
    // Identificador de versión — debe ser único y monotónico
    static var versionIdentifier = Schema.Version(1, 0, 0)

    // Todos los modelos que existían en esta versión
    static var models: [any PersistentModel.Type] { [Articulo.self] }

    @Model
    final class Articulo {
        var titulo: String
        var contenido: String

        init(titulo: String, contenido: String) {
            self.titulo = titulo
            self.contenido = contenido
        }
    }
}

// ── Versión 2: añadimos 'autor' y renombramos 'contenido' → 'cuerpo' ────────
enum EsquemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Articulo.self] }

    @Model
    final class Articulo {
        var titulo: String
        var cuerpo: String       // antes se llamaba 'contenido'
        var autor: String        // nueva propiedad

        init(titulo: String, cuerpo: String, autor: String) {
            self.titulo = titulo
            self.cuerpo = cuerpo
            self.autor = autor
        }
    }
}

// ── Versión 3: añadimos fecha de publicación ─────────────────────────────────
enum EsquemaV3: VersionedSchema {
    static var versionIdentifier = Schema.Version(3, 0, 0)
    static var models: [any PersistentModel.Type] { [Articulo.self] }

    @Model
    final class Articulo {
        var titulo: String
        var cuerpo: String
        var autor: String
        var fechaPublicacion: Date  // nueva propiedad con valor por defecto

        init(titulo: String, cuerpo: String, autor: String, fechaPublicacion: Date = Date()) {
            self.titulo = titulo
            self.cuerpo = cuerpo
            self.autor = autor
            self.fechaPublicacion = fechaPublicacion
        }
    }
}


// MARK: - CONCEPTO 2: Migración Ligera (Lightweight)
//
// Automática. SwiftData la hace sin código adicional.
// Soporta:
// - Añadir nuevas propiedades con valor por defecto
// - Añadir nuevos modelos
// - Añadir nuevas relaciones opcionales
//
// NO soporta (requiere migración pesada):
// - Renombrar propiedades (sin MappingModel)
// - Cambiar el tipo de una propiedad
// - Dividir un modelo en dos
// - Eliminar propiedades con datos importantes


// MARK: - CONCEPTO 3: Migración Pesada (Custom / Heavy)
//
// Necesitas código explícito para transformar datos.
// Se implementa mediante SchemaMigrationPlan + MigrationStage.
//
// Hay dos tipos de MigrationStage:
// - .lightweight → sin código, solo cambios estructurales compatibles
// - .custom      → con closures willMigrate y didMigrate para transformar datos

enum ArticuloMigrationPlan: SchemaMigrationPlan {
    // Esquema activo (el más nuevo) — el que usa la app ahora
    static var currentSchema: any VersionedSchema.Type { EsquemaV3.self }

    // Lista ORDENADA de todas las etapas de migración
    static var stages: [MigrationStage] { [migracionV1aV2, migracionV2aV3] }

    // ── Etapa 1 → 2: renombrar 'contenido' a 'cuerpo' y añadir 'autor' ───────
    // No es ligera porque renombramos una propiedad existente.
    static let migracionV1aV2 = MigrationStage.custom(
        fromVersion: EsquemaV1.self,
        toVersion: EsquemaV2.self,
        willMigrate: { context in
            // willMigrate se ejecuta ANTES de la migración estructural
            // Aquí podemos leer datos del esquema antiguo
            // Nota: en migración real, usarías el context para fetch + transform
            print("Iniciando migración V1 → V2")
        },
        didMigrate: { context in
            // didMigrate se ejecuta DESPUÉS de la migración estructural
            // Aquí los artículos ya tienen la estructura V2
            // Podemos poner valores por defecto para 'autor'
            let articulos = try context.fetch(FetchDescriptor<EsquemaV2.Articulo>())
            for articulo in articulos where articulo.autor.isEmpty {
                articulo.autor = "Desconocido"
            }
            try context.save()
        }
    )

    // ── Etapa 2 → 3: añadir fechaPublicacion con valor por defecto ───────────
    // Esta sí es ligera — solo añadimos una propiedad opcional con default
    static let migracionV2aV3 = MigrationStage.lightweight(
        fromVersion: EsquemaV2.self,
        toVersion: EsquemaV3.self
    )
    // SwiftData asignará Date() automáticamente a los registros existentes
    // porque el init de EsquemaV3.Articulo tiene fechaPublicacion = Date()
}


// MARK: - CONCEPTO 4: Usar el plan en el ModelContainer
//
// Una vez definido el plan, se pasa al ModelContainer.
// SwiftData detecta automáticamente la versión actual de la DB
// y ejecuta las etapas necesarias en orden.

func crearContainerConMigracion() throws -> ModelContainer {
    try ModelContainer(
        for: EsquemaV3.Articulo.self,
        migrationPlan: ArticuloMigrationPlan.self
    )
}


// MARK: - CONCEPTO 5: Estrategias cuando la migración no es posible
//
// A veces no puedes migrar (cambio demasiado radical).
// Opciones:
//
// 1. Borrar y recrear la DB (aceptable si los datos no son críticos):
//    ModelConfiguration(isStoredInMemoryOnly: false, allowsSave: true)
//    + borrar el archivo SQLite antes de crear el container
//
// 2. Migración manual fuera de SwiftData:
//    Leer el SQLite antiguo con SQLite.swift o similar,
//    transformar datos, escribir al nuevo esquema.
//
// 3. Doble esquema temporal:
//    Mantener V1 y V2 simultáneamente durante una versión de transición.
//
// En producción: SIEMPRE testea las migraciones con datos reales
// antes de lanzar una actualización.


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum SwiftDataMigrations
// =============================================================================

enum SwiftDataMigrations {

    // MARK: EJ 1 — ⭐⭐⭐ ¿Ligera o pesada?
    // Para cada uno de estos cambios, indica si requiere migración ligera
    // o pesada, y por qué:
    //
    // a) Añadir `var vistas: Int = 0` a Articulo
    // b) Renombrar `titulo` por `headline`
    // c) Cambiar `var categoria: String` por `var categoria: Categoria` (enum)
    // d) Añadir un nuevo @Model `Comentario` con relación a Articulo
    // e) Eliminar la propiedad `var borrador: Bool`
    //
    // TODO: responde aquí como comentario


    // MARK: EJ 2 — ⭐⭐⭐ VersionedSchema
    // Dado este modelo v1:
    //   @Model final class Evento { var nombre: String; var fecha: Date }
    // Crea una v2 que añada `var descripcion: String = ""` y
    // una v3 que añada `var ubicacion: String = "Sin ubicación"`.
    // Define el VersionedSchema para las 3 versiones.

    // TODO: implementa los 3 esquemas


    // MARK: EJ 3 — ⭐⭐⭐⭐ MigrationStage custom
    // Tienes usuarios en V1 con `nombre: String` (nombre completo).
    // En V2 quieres separarlo en `nombre: String` y `apellidos: String`.
    // Implementa la migración custom que:
    // - En didMigrate: lee cada usuario V1, divide el nombre en partes
    //   (primera palabra = nombre, resto = apellidos) y guarda en V2

    // TODO: implementa los esquemas y la migración


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: testear migraciones
    // ¿Cómo testearías que la migración V1→V2 funciona correctamente?
    // ¿Qué datos de prueba crearías? ¿Qué aserciones harías?
    // (Ejercicio teórico — responde como comentario)

    // TODO: escribe tu estrategia de test aquí


    // MARK: EJ 5 — ⭐⭐⭐⭐⭐ Senior: diseño
    // Tu app tiene 500.000 usuarios activos. Necesitas migrar un campo
    // `var estado: String` a un enum `var estado: EstadoCuenta`.
    // La migración puede tardar varios segundos.
    // ¿Qué estrategia seguirías para no bloquear el arranque de la app?
    // ¿Mostrarías una pantalla de carga? ¿Harías la migración en background?
    // (Ejercicio teórico — responde como comentario)

    // TODO: escribe tu estrategia aquí
}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   a) Ligera — añadir propiedad con valor por defecto es siempre ligera
//   b) Pesada — renombrar requiere MappingModel o custom migration
//      (SwiftData no puede inferir que "titulo" viejo = "headline" nuevo)
//   c) Pesada — cambiar el tipo almacenado requiere transformación de datos
//      (los strings almacenados no se convierten automáticamente al enum)
//   d) Ligera — añadir un nuevo modelo es compatible hacia adelante
//   e) Depende: si solo eliminas la columna (datos perdidos), puede ser
//      ligera. Si necesitas transformar esos datos antes, pesada.
//
// EJ 2:
//   enum EventoV1: VersionedSchema {
//       static var versionIdentifier = Schema.Version(1, 0, 0)
//       static var models: [any PersistentModel.Type] { [Evento.self] }
//       @Model final class Evento { var nombre: String; var fecha: Date
//           init(nombre: String, fecha: Date) { self.nombre=nombre; self.fecha=fecha }
//       }
//   }
//   enum EventoV2: VersionedSchema {
//       static var versionIdentifier = Schema.Version(2, 0, 0)
//       static var models: [any PersistentModel.Type] { [Evento.self] }
//       @Model final class Evento { var nombre: String; var fecha: Date
//           var descripcion: String = ""
//           init(nombre: String, fecha: Date) { self.nombre=nombre; self.fecha=fecha; self.descripcion="" }
//       }
//   }
//   enum EventoV3: VersionedSchema {
//       static var versionIdentifier = Schema.Version(3, 0, 0)
//       static var models: [any PersistentModel.Type] { [Evento.self] }
//       @Model final class Evento { var nombre: String; var fecha: Date
//           var descripcion: String; var ubicacion: String = "Sin ubicación"
//           init(nombre: String, fecha: Date) {
//               self.nombre=nombre; self.fecha=fecha
//               self.descripcion=""; self.ubicacion="Sin ubicación"
//           }
//       }
//   }
//
// EJ 3: (esquema simplificado)
//   En didMigrate:
//     let usuarios = try context.fetch(FetchDescriptor<UsuarioV2>())
//     for u in usuarios {
//         let partes = u.nombreCompleto.split(separator: " ", maxSplits: 1)
//         u.nombre = String(partes.first ?? "")
//         u.apellidos = partes.count > 1 ? String(partes[1]) : ""
//     }
//     try context.save()
//
// EJ 4: Estrategia de test:
//   1. Crear container V1 en memoria, insertar datos conocidos
//      (ej: usuario con nombre "Juan García")
//   2. Crear container V2 con migrationPlan, apuntando al mismo store
//   3. Hacer fetch de UsuarioV2 y verificar que nombre="Juan", apellidos="García"
//   4. Casos límite: nombre sin apellidos ("María"), nombre con múltiples partes
//   5. Verificar que count de V1 == count de V2 (no se perdieron registros)
//
// EJ 5: Estrategia para migración costosa:
//   - Mostrar pantalla de "Actualizando..." con ProgressView
//   - Crear el ModelContainer de forma asíncrona (en Task)
//     mientras la app muestra la pantalla de carga
//   - El ModelContainer(migrationPlan:) ya ejecuta la migración de forma
//     lazy — podemos envolver su init en un Task para no bloquear el MainActor
//   - Alternativa: migración en dos fases — lanzar con campo String,
//     hacer la transformación al enum en background después del arranque
//     con un "migration job" que corre una sola vez (guardando flag en UserDefaults)
//   - NUNCA hacer la migración en la pantalla principal sin feedback al usuario
