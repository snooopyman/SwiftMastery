// =============================================================================
// MÓDULO 05 · SwiftData — @Model y el sistema de modelos
// =============================================================================
// THEORY.md → sección "SwiftData"
// Prerequisito: 03_Protocols.swift · 07_Macros.swift
// Nivel: Intermedio → Senior
// =============================================================================

import SwiftData
import Foundation


// MARK: - ¿QUÉ es SwiftData?
//
// SwiftData es el framework de persistencia moderno de Apple (iOS 17+).
// Es la respuesta nativa a CoreData, reescrita con macros de Swift 5.9.
//
// La macro @Model convierte una clase Swift ordinaria en un modelo persistido:
// - Genera el esquema automáticamente
// - Añade tracking de cambios (change tracking)
// - Integra con SwiftUI a través de @Query
// - Usa el mismo SQLite por debajo que CoreData
//
// Un senior debe saber qué genera @Model en tiempo de compilación,
// no solo cómo usarlo.


// MARK: - CONCEPTO 1: @Model — la macro principal
//
// @Model es una macro "attached" que:
// 1. Conforma la clase a PersistentModel (protocolo interno de SwiftData)
// 2. Genera getters/setters que notifican cambios al ModelContext
// 3. Añade un PersistentIdentifier estable (equivalente a objectID en CoreData)
// 4. Genera el schema (tipos, nombre de tabla, claves)
//
// IMPORTANTE: @Model solo puede aplicarse a CLASES (reference semantics).
// Los structs no pueden ser modelos porque SwiftData necesita referenciarlos.

@Model
final class Libro {
    // Propiedades almacenadas → columnas en SQLite automáticamente
    var titulo: String
    var autor: String
    var paginas: Int
    var fechaCreacion: Date

    // Propiedades no almacenadas → deben marcarse explícitamente
    @Transient var cachePortada: Data? = nil  // NO se persiste

    init(titulo: String, autor: String, paginas: Int) {
        self.titulo = titulo
        self.autor = autor
        self.paginas = paginas
        self.fechaCreacion = Date()
    }
}


// MARK: - CONCEPTO 2: @Attribute — personalizar columnas
//
// @Attribute permite configurar cómo se almacena una propiedad:
// - .unique → restricción UNIQUE en la columna (clave candidata)
// - .externalStorage → almacena Data fuera de la base de datos SQLite
//   (útil para imágenes grandes, evita inflar la DB)
// - .spotlight → indexa en Spotlight para búsquedas del sistema

@Model
final class Usuario {
    @Attribute(.unique) var email: String    // restricción UNIQUE
    var nombre: String
    @Attribute(.externalStorage) var avatar: Data?  // fuera del SQLite
    var edad: Int

    init(email: String, nombre: String, edad: Int) {
        self.email = email
        self.nombre = nombre
        self.edad = edad
    }
}


// MARK: - CONCEPTO 3: @Relationship — relaciones entre modelos
//
// SwiftData infiere relaciones automáticamente cuando una propiedad
// es otro @Model o una colección de @Model.
//
// @Relationship permite configurar:
// - deleteRule: .cascade (borra hijos), .nullify (pone nil), .deny (lanza error)
// - minimumModelCount / maximumModelCount
// - inverse: especificar la relación inversa explícitamente
//
// Relaciones siempre se declaran en AMBOS lados para integridad referencial.

@Model
final class Autor {
    var nombre: String
    // Relación uno-a-muchos: un Autor tiene muchos Libros2
    // cascade: al borrar el Autor, se borran todos sus libros
    @Relationship(deleteRule: .cascade, inverse: \Libro2.autor)
    var libros: [Libro2] = []

    init(nombre: String) {
        self.nombre = nombre
    }
}

@Model
final class Libro2 {
    var titulo: String
    var autor: Autor?  // SwiftData infiere la relación inversa automáticamente

    init(titulo: String) {
        self.titulo = titulo
    }
}


// MARK: - CONCEPTO 4: Tipos soportados y limitaciones
//
// SwiftData soporta de forma nativa:
// - Tipos básicos: String, Int, Double, Bool, Date, Data, URL
// - Colecciones: Array, Set, Dictionary (si el valor es soportado)
// - Enums con rawValue (Int o String) — deben ser Codable
// - Otros @Model (como relaciones)
//
// NO soporta directamente:
// - Structs personalizados (deben ser Codable y se serializan como Data)
// - Tipos de CoreData (NSManagedObject)
//
// Para structs, usa Codable + almacenamiento como Data:

struct Direccion: Codable {
    var calle: String
    var ciudad: String
    var codigoPostal: String
}

@Model
final class Empresa {
    var nombre: String
    // Struct codificado como Data en SQLite
    var direccion: Direccion?

    init(nombre: String) {
        self.nombre = nombre
    }
}


// MARK: - CONCEPTO 5: PersistentIdentifier
//
// Cada instancia de @Model tiene un `persistentModelID` de tipo PersistentIdentifier.
// Es estable entre sesiones (equivale a NSManagedObjectID en CoreData).
// Útil para guardar referencias en UserDefaults, para deep links, etc.

func ejemploPersistentID(libro: Libro) {
    let id = libro.persistentModelID
    // Podemos codificarlo para guardarlo en UserDefaults
    // y luego recuperar el objeto con context.model(for: id)
    _ = id
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum SwiftDataModel
// =============================================================================

enum SwiftDataModel {

    // MARK: EJ 1 — ⭐⭐ Definir un modelo básico
    // Define un modelo `Tarea` con:
    // - id: UUID único (restricción .unique)
    // - titulo: String
    // - completada: Bool (valor por defecto false)
    // - fechaCreacion: Date
    // - prioridad: Int (1-3)
    // Añade un inicializador conveniente.

    // TODO: escribe aquí el modelo Tarea


    // MARK: EJ 2 — ⭐⭐⭐ Relación bidireccional
    // Crea dos modelos:
    // - `Proyecto` (nombre: String, muchas Tarea2)
    // - `Tarea2` (titulo: String, proyecto: Proyecto opcional)
    // La relación debe ser: al borrar un Proyecto, sus tareas se borran en cascada.

    // TODO: escribe aquí los modelos


    // MARK: EJ 3 — ⭐⭐⭐ @Transient y @Attribute
    // Dado este modelo, ¿qué se persiste y qué no?
    // ¿Qué cambiarías para que el email sea único?
    // ¿Qué pasaría si dos instancias tienen el mismo email?

    @Model
    final class EJ3Perfil {
        var username: String
        var email: String
        var seguidores: Int
        var cacheFoto: Data? = nil
        var urlAvatar: URL?

        init(username: String, email: String) {
            self.username = username
            self.email = email
            self.seguidores = 0
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: struct como propiedad
    // Tienes este struct que quieres guardar dentro de un @Model.
    // ¿Cómo lo harías? Implementa el modelo completo.

    struct Coordenadas {
        var latitud: Double
        var longitud: Double
    }

    // TODO: crea un modelo `Ubicacion` que persista el nombre (String)
    //       y las coordenadas (Coordenadas)


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: ¿qué hace @Model realmente?
    // Explica qué genera la macro @Model para esta clase.
    // ¿Por qué no puede aplicarse a un struct?
    // ¿Qué protocolo adopta implícitamente?
    // ¿Qué ocurre con los getters/setters de las propiedades?

    // (Ejercicio teórico — responde en comentarios debajo)
    // TODO: escribe tu explicación aquí como comentario

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Solución
//   @Model
//   final class Tarea {
//       @Attribute(.unique) var id: UUID
//       var titulo: String
//       var completada: Bool
//       var fechaCreacion: Date
//       var prioridad: Int
//
//       init(titulo: String, prioridad: Int = 1) {
//           self.id = UUID()
//           self.titulo = titulo
//           self.completada = false
//           self.fechaCreacion = Date()
//           self.prioridad = prioridad
//       }
//   }
//
// EJ 2: Solución
//   @Model final class Proyecto {
//       var nombre: String
//       @Relationship(deleteRule: .cascade, inverse: \Tarea2.proyecto)
//       var tareas: [Tarea2] = []
//       init(nombre: String) { self.nombre = nombre }
//   }
//   @Model final class Tarea2 {
//       var titulo: String
//       var proyecto: Proyecto?
//       init(titulo: String) { self.titulo = titulo }
//   }
//
// EJ 3:
//   - Se persiste: username, email, seguidores, urlAvatar
//   - NO se persiste: cacheFoto (debe marcarse @Transient para ser explícito,
//     aunque Data? se persistiría actualmente — habría que añadir @Transient)
//   - Para email único: @Attribute(.unique) var email: String
//   - Con dos emails iguales: SwiftData lanza un error al guardar (restricción UNIQUE violada)
//
// EJ 4: Solución
//   extension Coordenadas: Codable {}  // conformar Codable
//   @Model final class Ubicacion {
//       var nombre: String
//       var coordenadas: Coordenadas?   // se serializa como JSON en SQLite
//       init(nombre: String, coordenadas: Coordenadas? = nil) {
//           self.nombre = nombre
//           self.coordenadas = coordenadas
//       }
//   }
//
// EJ 5: @Model genera:
//   - Conformidad con PersistentModel (protocolo de SwiftData)
//   - Un persistentModelID: PersistentIdentifier (estable entre sesiones)
//   - Getters/setters instrumentados: cada set llama a _$observationRegistrar
//     para notificar cambios al ModelContext (change tracking)
//   - Metadatos de esquema: nombre de tabla, nombre de columnas, tipos
//   - No puede aplicarse a struct porque PersistentModel requiere semántica
//     de referencia — SwiftData guarda referencias a los objetos en el contexto
//     y necesita que mutaciones sean observables in-place.
