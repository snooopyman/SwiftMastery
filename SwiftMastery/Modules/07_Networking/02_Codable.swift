// =============================================================================
// MÓDULO 07 · Networking — Codable Avanzado
// =============================================================================
// Prerequisito: 01_URLSession.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿QUÉ ES CODABLE?
//
// Codable = Encodable & Decodable. Es un protocolo de síntesis automática:
// el compilador genera la implementación si todos los campos son Codable.
//
// Por qué importa en entrevistas:
//   · JSON mal formado (snake_case, fechas raras, valores nulos) requiere
//     implementación manual — un senior sabe hacerlo sin googlear
//   · Errores de decoding son la fuente número 1 de crashes de networking
//   · Codable custom revela si alguien entiende el protocolo de verdad


// MARK: - CONCEPTO 1: Síntesis automática y CodingKeys

// Si el JSON coincide exactamente con los nombres de las propiedades → automático.
// Si no, usas CodingKeys para mapear nombres distintos.

struct Article: Codable {
    let id: Int
    let title: String
    let publishedAt: Date     // JSON: "published_at"
    let authorName: String    // JSON: "author_name"

    // CodingKeys permite mapear nombre Swift ↔ clave JSON
    enum CodingKeys: String, CodingKey {
        case id
        case title
        case publishedAt = "published_at"
        case authorName  = "author_name"
    }
}

// Alternativa sin CodingKeys: keyDecodingStrategy en el decoder
func decodeWithStrategy(data: Data) throws -> Article {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    // convertFromSnakeCase mapea published_at → publishedAt automáticamente
    // Así no necesitas CodingKeys para snake_case simple
    return try decoder.decode(Article.self, from: data)
}


// MARK: - CONCEPTO 2: Estrategias para fechas

// JSONDecoder soporta varias estrategias para decodificar fechas:

func configureDateStrategies() {
    let decoder = JSONDecoder()

    // ISO8601: "2024-01-15T10:30:00Z"
    decoder.dateDecodingStrategy = .iso8601

    // Timestamp Unix: 1705312200 (segundos desde 1970)
    decoder.dateDecodingStrategy = .secondsSince1970

    // Formato personalizado: "2024-01-15"
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd"
    decoder.dateDecodingStrategy = .formatted(formatter)

    // Custom: control total para múltiples formatos en el mismo JSON
    decoder.dateDecodingStrategy = .custom { decoder in
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)
        // Intentar varios formatos...
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: string) { return date }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Formato de fecha no reconocido: \(string)"
        )
    }
}


// MARK: - CONCEPTO 3: init(from:) manual — decodificación personalizada

// Cuando el JSON tiene estructura irregular, implementas init(from:) manualmente.
// Caso típico: campo que puede ser String o Int, o estructura anidada que quieres aplanar.

struct UserProfile: Decodable {
    let id: Int
    let displayName: String   // combinamos first_name + last_name
    let avatarURL: URL?       // puede ser null o ausente

    enum CodingKeys: String, CodingKey {
        case id
        case firstName = "first_name"
        case lastName  = "last_name"
        case avatarURL = "avatar_url"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(Int.self, forKey: .id)

        // Combinar dos campos del JSON en una propiedad Swift
        let first = try container.decode(String.self, forKey: .firstName)
        let last  = try container.decode(String.self, forKey: .lastName)
        displayName = "\(first) \(last)"

        // decodeIfPresent devuelve nil si el campo falta o es null
        avatarURL = try container.decodeIfPresent(URL.self, forKey: .avatarURL)
    }
}


// MARK: - CONCEPTO 4: Tipos polimórficos — discriminator pattern

// Patrón frecuente en APIs: un array de eventos heterogéneos con campo "type".
// El discriminador indica qué tipo concreto decodificar.

enum FeedEvent: Decodable {
    case post(PostEvent)
    case like(LikeEvent)
    case follow(FollowEvent)
    case unknown

    struct PostEvent: Decodable {
        let postId: Int
        let title: String
    }

    struct LikeEvent: Decodable {
        let postId: Int
        let userId: Int
    }

    struct FollowEvent: Decodable {
        let followerId: Int
        let followeeId: Int
    }

    // Decodificamos el discriminador primero, luego el tipo concreto
    private enum TypeKey: String, CodingKey { case type }

    init(from decoder: Decoder) throws {
        let typeContainer = try decoder.container(keyedBy: TypeKey.self)
        let type_ = try typeContainer.decode(String.self, forKey: .type)

        switch type_ {
        case "post":   self = .post(try PostEvent(from: decoder))
        case "like":   self = .like(try LikeEvent(from: decoder))
        case "follow": self = .follow(try FollowEvent(from: decoder))
        default:       self = .unknown
        }
    }
}


// MARK: - CONCEPTO 5: encode(to:) manual — serialización personalizada

// Cuando necesitas controlar exactamente cómo se serializa un objeto.
// Ej: la API espera un formato específico diferente a tu modelo interno.

struct APIRequest: Encodable {
    let query: String
    let page: Int
    let filters: [String: String]

    // La API espera: { "q": "...", "p": 1, "filter_key": "filter_value" }
    // (los filtros van aplanados, no en un objeto anidado)

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicCodingKey.self)

        try container.encode(query, forKey: .init("q"))
        try container.encode(page, forKey: .init("p"))

        // Aplanar el diccionario de filtros al nivel raíz
        for (key, value) in filters {
            try container.encode(value, forKey: .init(key))
        }
    }
}

// Clave dinámica: cuando no conoces los nombres de clave en compile time
struct DynamicCodingKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    init(_ value: String) { stringValue = value }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { return nil }
}


// MARK: - CONCEPTO 6: Manejo de errores de decoding

// DecodingError tiene cuatro casos — un senior sabe interpretarlos:
//   · .keyNotFound   → falta un campo requerido en el JSON
//   · .typeMismatch  → el tipo del valor no coincide (String donde esperaba Int)
//   · .valueNotFound → el campo existe pero es null y no es Optional
//   · .dataCorrupted → el JSON no es válido o el valor es semánticamente incorrecto

func decode<T: Decodable>(data: Data, as type: T.Type) -> Result<T, String> {
    do {
        let value = try JSONDecoder().decode(type, from: data)
        return .success(value)
    } catch DecodingError.keyNotFound(let key, let context) {
        return .failure("Campo '\(key.stringValue)' no encontrado: \(context.debugDescription)")
    } catch DecodingError.typeMismatch(let type, let context) {
        return .failure("Tipo incorrecto para \(type): \(context.debugDescription)")
    } catch DecodingError.valueNotFound(let type, let context) {
        return .failure("Valor null para tipo no-optional \(type): \(context.debugDescription)")
    } catch DecodingError.dataCorrupted(let context) {
        return .failure("JSON corrupto: \(context.debugDescription)")
    } catch {
        return .failure("Error desconocido: \(error)")
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum CodableExercises
// =============================================================================

enum CodableExercises {

    // MARK: EJ 1 — ⭐⭐ CodingKeys básico
    // La API devuelve este JSON:
    // { "user_id": 42, "full_name": "Ana García", "created_at": "2024-01-15T10:00:00Z" }
    // Define un struct Swift con propiedades en camelCase y mapeado correcto.
    // Decodifica también la fecha como Date.

    struct ServerUser: Decodable {
        // Tu implementación aquí
    }


    // MARK: EJ 2 — ⭐⭐⭐ init(from:) con lógica
    // La API devuelve coordenadas como array: [longitude, latitude]
    // { "name": "Madrid", "coordinates": [-3.7038, 40.4168] }
    // Crea un struct Location con propiedades name, latitude, longitude
    // decodificando el array en propiedades separadas.

    struct Location: Decodable {
        let name: String
        let latitude: Double
        let longitude: Double
        // Tu init(from:) aquí
    }


    // MARK: EJ 3 — ⭐⭐⭐ Campo polimórfico
    // La API devuelve un campo "value" que puede ser String, Int o Bool:
    // { "key": "theme", "value": "dark" }
    // { "key": "retries", "value": 3 }
    // { "key": "enabled", "value": true }
    // Modela Setting para que funcione con los tres casos.

    struct Setting: Decodable {
        let key: String
        // Cómo modelas 'value'?
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: Codable bidireccional
    // Implementa un struct ProductFilter que:
    //   · Al DECODIFICAR: recibe { "category_id": 5, "min_price": 10.0, "tags": ["sale"] }
    //   · Al ENCODIFICAR: produce { "cat": 5, "price_min": 10.0, "tags": ["sale"] }
    //   (nombres distintos en cada dirección — caso real de APIs legacy)

    struct ProductFilter: Codable {
        let categoryId: Int
        let minPrice: Double
        let tags: [String]
        // Tu implementación de CodingKeys + encode(to:) + init(from:)
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//    struct ServerUser: Decodable {
//        let userId: Int
//        let fullName: String
//        let createdAt: Date
//        // Opción A: CodingKeys explícitos
//        enum CodingKeys: String, CodingKey {
//            case userId = "user_id"
//            case fullName = "full_name"
//            case createdAt = "created_at"
//        }
//        // Opción B: decoder.keyDecodingStrategy = .convertFromSnakeCase (sin CodingKeys)
//    }
//    let decoder = JSONDecoder()
//    decoder.dateDecodingStrategy = .iso8601
//
// EJ 2:
//    init(from decoder: Decoder) throws {
//        let container = try decoder.container(keyedBy: CodingKeys.self)
//        name = try container.decode(String.self, forKey: .name)
//        var coords = try container.nestedUnkeyedContainer(forKey: .coordinates)
//        longitude = try coords.decode(Double.self)  // primer elemento
//        latitude  = try coords.decode(Double.self)  // segundo elemento
//    }
//    enum CodingKeys: String, CodingKey { case name, coordinates }
//
// EJ 3:
//    enum SettingValue: Decodable {
//        case string(String), int(Int), bool(Bool)
//        init(from decoder: Decoder) throws {
//            let c = try decoder.singleValueContainer()
//            if let b = try? c.decode(Bool.self)   { self = .bool(b);   return }
//            if let i = try? c.decode(Int.self)    { self = .int(i);    return }
//            if let s = try? c.decode(String.self) { self = .string(s); return }
//            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Tipo no soportado"))
//        }
//    }
//    struct Setting: Decodable { let key: String; let value: SettingValue }
//    IMPORTANTE: decodificar Bool antes que Int — en JSON true/false son distintos de 1/0,
//    pero algunos decoders los confunden si el orden es incorrecto.
//
// EJ 4:
//    // Dos enums CodingKeys distintos — uno para encode, otro para decode
//    enum DecodingKeys: String, CodingKey {
//        case categoryId = "category_id"; case minPrice = "min_price"; case tags
//    }
//    enum EncodingKeys: String, CodingKey {
//        case categoryId = "cat"; case minPrice = "price_min"; case tags
//    }
//    init(from decoder: Decoder) throws {
//        let c = try decoder.container(keyedBy: DecodingKeys.self)
//        categoryId = try c.decode(Int.self, forKey: .categoryId)
//        minPrice   = try c.decode(Double.self, forKey: .minPrice)
//        tags       = try c.decode([String].self, forKey: .tags)
//    }
//    func encode(to encoder: Encoder) throws {
//        var c = encoder.container(keyedBy: EncodingKeys.self)
//        try c.encode(categoryId, forKey: .categoryId)
//        try c.encode(minPrice, forKey: .minPrice)
//        try c.encode(tags, forKey: .tags)
//    }
