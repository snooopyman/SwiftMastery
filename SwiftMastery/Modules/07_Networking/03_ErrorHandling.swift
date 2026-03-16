// =============================================================================
// MÓDULO 07 · Networking — Manejo de Errores en Red
// =============================================================================
// Prerequisito: 01_URLSession.swift, 02_Codable.swift
// Nivel: Senior
// =============================================================================

import Foundation


// MARK: - ¿POR QUÉ EL MANEJO DE ERRORES DE RED ES CRÍTICO?
//
// La red es el componente menos fiable de tu app:
//   · Puede no haber conexión (avión, túnel, zona rural)
//   · El servidor puede devolver 4xx/5xx
//   · La respuesta puede llegar corrupta o en un formato inesperado
//   · Una petición puede tardar demasiado (timeout)
//
// Un senior diseña una capa de errores que:
//   1. Distingue tipos de error con semántica clara
//   2. Hace retry automático donde tiene sentido
//   3. Mapea errores de red a errores de dominio
//   4. No expone detalles internos a la UI


// MARK: - CONCEPTO 1: Jerarquía de errores de dominio

// Anti-patrón: exponer URLError o DecodingError directamente a la UI.
// Los errores de red son detalles de implementación — la UI necesita
// mensajes accionables para el usuario.

enum NetworkError: Error, LocalizedError {
    case noConnection           // sin internet
    case timeout                // request tardó demasiado
    case serverError(Int)       // 5xx
    case clientError(Int)       // 4xx
    case unauthorized           // 401 — necesita login
    case notFound               // 404
    case decodingFailed(Error)  // JSON no se pudo parsear
    case unknown(Error)         // cualquier otro error

    var errorDescription: String? {
        switch self {
        case .noConnection:        return "Sin conexión a internet. Comprueba tu red."
        case .timeout:             return "La solicitud ha tardado demasiado. Inténtalo de nuevo."
        case .serverError(let c):  return "Error del servidor (\(c)). Inténtalo más tarde."
        case .clientError(let c):  return "Error en la solicitud (\(c))."
        case .unauthorized:        return "Sesión expirada. Vuelve a iniciar sesión."
        case .notFound:            return "El recurso solicitado no existe."
        case .decodingFailed:      return "Error procesando la respuesta del servidor."
        case .unknown:             return "Ha ocurrido un error inesperado."
        }
    }
}

// Mapear URLError → NetworkError
func mapToNetworkError(_ error: Error) -> NetworkError {
    if let urlError = error as? URLError {
        switch urlError.code {
        case .notConnectedToInternet, .networkConnectionLost:
            return .noConnection
        case .timedOut:
            return .timeout
        default:
            return .unknown(urlError)
        }
    }
    return .unknown(error)
}

// Mapear status code HTTP → NetworkError
func mapStatusCode(_ code: Int) -> NetworkError? {
    switch code {
    case 200..<300: return nil         // éxito — sin error
    case 401:       return .unauthorized
    case 404:       return .notFound
    case 400..<500: return .clientError(code)
    case 500..<600: return .serverError(code)
    default:        return .unknown(URLError(.unknown))
    }
}


// MARK: - CONCEPTO 2: Retry automático con backoff exponencial

// Reintentar inmediatamente tras un error de red raramente ayuda.
// Backoff exponencial: esperar 1s, luego 2s, luego 4s...
// Solo tiene sentido hacer retry en errores transitorios (5xx, timeout, sin red).
// Nunca en 4xx (el error es del cliente — reintentar no cambia nada).

func withRetry<T>(
    maxAttempts: Int = 3,
    operation: () async throws -> T
) async throws -> T {
    var lastError: Error?

    for attempt in 0..<maxAttempts {
        do {
            return try await operation()
        } catch let networkError as NetworkError {
            // Solo reintentamos errores transitorios
            guard case .serverError = networkError,
                  attempt < maxAttempts - 1 else {
                throw networkError
            }
            lastError = networkError
        } catch {
            // Errores no-NetworkError: no reintentamos
            throw error
        }

        // Backoff exponencial: 1s, 2s, 4s...
        let delay = Double(1 << attempt)  // 2^attempt segundos
        try await Task.sleep(for: .seconds(delay))
    }

    throw lastError ?? URLError(.unknown)
}

// Uso:
func fetchWithRetry(url: URL) async throws -> Data {
    try await withRetry(maxAttempts: 3) {
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.unknown(URLError(.badServerResponse))
        }
        if let error = mapStatusCode(http.statusCode) { throw error }
        return data
    }
}


// MARK: - CONCEPTO 3: Timeout custom

// URLSessionConfiguration tiene timeoutIntervalForRequest (global),
// pero a veces necesitas un timeout diferente por petición.
// La forma idiomática en Swift 6: race entre la petición y Task.sleep.

func withTimeout<T>(
    seconds: Double,
    operation: () async throws -> T
) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        // Tarea 1: la operación real
        group.addTask { try await operation() }

        // Tarea 2: el timeout
        group.addTask {
            try await Task.sleep(for: .seconds(seconds))
            throw NetworkError.timeout
        }

        // El primero que termine gana — cancelamos el resto
        let result = try await group.next()!
        group.cancelAll()
        return result
    }
}


// MARK: - CONCEPTO 4: API Client — encapsular la lógica de red

// En producción no llamas a URLSession directamente desde los ViewModels.
// Un APIClient centraliza: base URL, auth headers, retry, error mapping.

struct APIClient {
    private let session: URLSession
    private let baseURL: URL
    private let authToken: String

    init(baseURL: URL, authToken: String) {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.waitsForConnectivity = true
        self.session = URLSession(configuration: config)
        self.baseURL = baseURL
        self.authToken = authToken
    }

    // Método genérico: construye request, ejecuta, valida, decodifica
    func request<T: Decodable>(
        path: String,
        method: String = "GET",
        body: (any Encodable)? = nil
    ) async throws -> T {
        let url = baseURL.appending(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw mapToNetworkError(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.unknown(URLError(.badServerResponse))
        }

        if let networkError = mapStatusCode(http.statusCode) {
            throw networkError
        }

        do {
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(T.self, from: data)
        } catch {
            throw NetworkError.decodingFailed(error)
        }
    }
}


// MARK: - CONCEPTO 5: Error logging sin crashear

// Los errores de red son esperables — no deberían causar crashes.
// Usa Logger del framework os para registrarlos con el nivel correcto.

import os.log

private let logger = Logger(subsystem: "com.myapp.networking", category: "NetworkError")

func logNetworkError(_ error: NetworkError, context: String) {
    switch error {
    case .noConnection, .timeout:
        // Errores del usuario — no son bugs, no necesitan alta prioridad
        logger.info("[\(context)] \(error.localizedDescription)")
    case .serverError(let code):
        // Error del servidor — puede indicar un problema de backend
        logger.error("[\(context)] Server error \(code)")
    case .decodingFailed(let underlying):
        // Esto suele indicar un bug o cambio de API no anunciado
        logger.fault("[\(context)] Decoding failed: \(underlying)")
    default:
        logger.warning("[\(context)] \(error.localizedDescription)")
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum ErrorHandlingExercises
// =============================================================================

enum ErrorHandlingExercises {

    // MARK: EJ 1 — ⭐⭐ Mapear errores
    // Implementa una función fetch(url:) que:
    //   · Haga la petición con URLSession
    //   · Convierta URLError → NetworkError usando mapToNetworkError
    //   · Convierta status codes → NetworkError usando mapStatusCode
    //   · Devuelva Data o lance NetworkError

    static func ej1(url: URL) async throws -> Data {
        // Tu implementación aquí
        fatalError("Sin implementar")
    }


    // MARK: EJ 2 — ⭐⭐⭐ Retry selectivo
    // ¿Por qué NO debería hacerse retry en errores 401 o 404?
    // ¿Qué errores SÍ deberían reintentarse?
    // Implementa una versión de withRetry que solo reintente errores transitorios.

    static func ej2<T>(operation: () async throws -> T) async throws -> T {
        // Tu implementación aquí
        fatalError("Sin implementar")
    }


    // MARK: EJ 3 — ⭐⭐⭐ Timeout con race
    // Explica cómo funciona withThrowingTaskGroup para implementar un timeout.
    // ¿Qué pasa con la tarea "perdedora" cuando la ganadora termina?
    // ¿Hay algún memory leak?

    // Responde en comentario y luego implementa fetchWithTimeout(url:seconds:)
    static func ej3(url: URL, seconds: Double) async throws -> Data {
        // Tu implementación aquí
        fatalError("Sin implementar")
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: diseño de APIClient
    // Tu app tiene 20 endpoints distintos. Todos necesitan:
    //   · Header Authorization: Bearer <token>
    //   · Retry en 5xx (máx 2 intentos)
    //   · Mapeo de errores a NetworkError
    //   · Decodificación con snake_case
    //
    // ¿Cómo evitarías repetir esta lógica 20 veces?
    // Diseña la interfaz (no implementes todo) de un APIClient reutilizable.
    // ¿Usarías un protocol para poder testearlo?

    // Responde en comentario — no hay código que ejecutar aquí

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//    static func ej1(url: URL) async throws -> Data {
//        let (data, response): (Data, URLResponse)
//        do {
//            (data, response) = try await URLSession.shared.data(from: url)
//        } catch {
//            throw mapToNetworkError(error)
//        }
//        guard let http = response as? HTTPURLResponse else {
//            throw NetworkError.unknown(URLError(.badServerResponse))
//        }
//        if let error = mapStatusCode(http.statusCode) { throw error }
//        return data
//    }
//
// EJ 2: 401 → el token es inválido, reintentarlo dará el mismo resultado.
//        404 → el recurso no existe, reintentar tampoco lo creará.
//        Errores reintentables: 5xx (servidor sobrecargado, deploy en curso),
//        .noConnection (el usuario puede recuperar red), .timeout.
//        Nunca: 4xx, DecodingError (son bugs, no condiciones transitorias).
//
// EJ 3: withThrowingTaskGroup crea dos tareas que compiten.
//        group.next() espera a que CUALQUIERA termine primero.
//        Si la operación real termina antes → el timeout se cancela (cancelAll()).
//        Si el timeout termina antes → la operación se cancela (cancelAll()).
//        La tarea cancelada recibe CancellationError — URLSession limpia sus recursos.
//        No hay memory leak porque group.cancelAll() es cooperativo y
//        las tasks liberan sus referencias al terminar.
//
//    static func ej3(url: URL, seconds: Double) async throws -> Data {
//        try await withThrowingTaskGroup(of: Data.self) { group in
//            group.addTask {
//                let (data, response) = try await URLSession.shared.data(from: url)
//                guard let http = response as? HTTPURLResponse,
//                      (200..<300).contains(http.statusCode) else {
//                    throw NetworkError.unknown(URLError(.badServerResponse))
//                }
//                return data
//            }
//            group.addTask {
//                try await Task.sleep(for: .seconds(seconds))
//                throw NetworkError.timeout
//            }
//            let result = try await group.next()!
//            group.cancelAll()
//            return result
//        }
//    }
//
// EJ 4: APIClient como struct/class con URLSession interna.
//        Protocol para testing:
//        protocol NetworkClientProtocol { func request<T: Decodable>(path:method:body:) async throws -> T }
//        struct APIClient: NetworkClientProtocol { /* impl real */ }
//        struct MockNetworkClient: NetworkClientProtocol { /* impl de test */ }
//        El ViewModel recibe NetworkClientProtocol via init (DI) — no crea el cliente.
//        Esto permite tests sin red real.
