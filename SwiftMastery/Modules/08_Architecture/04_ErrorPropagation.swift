// =============================================================================
// MÓDULO 08 · Arquitectura — Error Propagation y Domain Errors
// =============================================================================
// Prerequisito: 03_CleanArchitecture.swift, 07_Networking/03_ErrorHandling.swift
// Nivel: Senior
// =============================================================================

import Foundation
import SwiftUI


// MARK: - ¿POR QUÉ EL MANEJO DE ERRORES ES ARQUITECTÓNICO?
//
// El flujo de errores en una app con capas es:
//
//   URLSession lanza URLError
//        ↓
//   Repository lo transforma en DomainError
//        ↓
//   UseCase añade contexto de negocio (si es necesario)
//        ↓
//   ViewModel decide cómo presentarlo
//        ↓
//   View muestra el mensaje correcto al usuario
//
// Por qué importa esta separación:
//   · La UI no debería saber que existe URLSession
//   · Los domain errors son estables — los de infraestructura cambian
//   · Centralizar el mapeo evita duplicar lógica de manejo de errores
//   · Un senior diseña errores que el equipo pueda entender y extender


// MARK: - CONCEPTO 1: Domain Errors vs Infrastructure Errors

// Infrastructure errors: específicos de la capa de datos (URLError, DecodingError,
// errores de SwiftData). Son detalles de implementación.
//
// Domain errors: reflejan conceptos del negocio. La UI los puede entender
// sin saber nada de la infraestructura subyacente.

// ❌ Exponer errores de infraestructura a la UI:
func badFetch() async throws {
    // Si esto lanza URLError(.notConnectedToInternet), la UI recibe URLError
    // — un detalle de implementación que no debería cruzar la frontera
    let _ = try await URLSession.shared.data(from: URL(string: "https://api.example.com")!)
}

// ✅ Mapear a domain errors en el Repository:
enum AppError: Error, LocalizedError, Equatable {
    // Errores de red
    case noInternet
    case serverUnavailable
    case requestTimeout

    // Errores de autenticación
    case unauthorized
    case sessionExpired

    // Errores de negocio
    case resourceNotFound(resource: String)
    case validationFailed(field: String, reason: String)
    case operationNotPermitted(reason: String)

    // Errores de datos
    case dataCorrupted
    case syncConflict

    var errorDescription: String? {
        switch self {
        case .noInternet:
            return "Sin conexión a internet. Comprueba tu red."
        case .serverUnavailable:
            return "El servicio no está disponible. Inténtalo más tarde."
        case .requestTimeout:
            return "La solicitud ha tardado demasiado. Inténtalo de nuevo."
        case .unauthorized, .sessionExpired:
            return "Sesión expirada. Por favor, vuelve a iniciar sesión."
        case .resourceNotFound(let resource):
            return "\(resource) no encontrado."
        case .validationFailed(let field, let reason):
            return "El campo '\(field)' no es válido: \(reason)."
        case .operationNotPermitted(let reason):
            return "Operación no permitida: \(reason)."
        case .dataCorrupted:
            return "Error procesando los datos del servidor."
        case .syncConflict:
            return "Conflicto de sincronización. Recarga los datos."
        }
    }

    // Saber si el error es recuperable (el usuario puede hacer algo)
    var isRecoverable: Bool {
        switch self {
        case .noInternet, .requestTimeout, .serverUnavailable: return true
        case .sessionExpired: return true  // puede hacer login de nuevo
        default: return false
        }
    }
}


// MARK: - CONCEPTO 2: Error mapping en el Repository

// El Repository es el único lugar que debería saber cómo mapear
// errors de infraestructura a domain errors.

func mapToDomainError(_ error: Error) -> AppError {
    if let appError = error as? AppError { return appError }  // ya mapeado

    if let urlError = error as? URLError {
        switch urlError.code {
        case .notConnectedToInternet, .networkConnectionLost:
            return .noInternet
        case .timedOut:
            return .requestTimeout
        case .badServerResponse:
            return .serverUnavailable
        default:
            return .serverUnavailable
        }
    }

    if error is DecodingError {
        return .dataCorrupted
    }

    return .serverUnavailable
}

// Ejemplo de repository que siempre lanza AppError
struct UserRepository {
    func fetchUser(id: UUID) async throws -> UserEntity {
        do {
            let url = URL(string: "https://api.example.com/users/\(id)")!
            let (data, response) = try await URLSession.shared.data(from: url)

            guard let http = response as? HTTPURLResponse else {
                throw AppError.serverUnavailable
            }

            switch http.statusCode {
            case 200..<300: break
            case 401:       throw AppError.unauthorized
            case 404:       throw AppError.resourceNotFound(resource: "Usuario")
            case 409:       throw AppError.syncConflict
            case 500..<600: throw AppError.serverUnavailable
            default:        throw AppError.serverUnavailable
            }

            return try JSONDecoder().decode(UserEntity.self, from: data)

        } catch let appError as AppError {
            throw appError  // ya es domain error — pasa tal cual
        } catch {
            throw mapToDomainError(error)  // infraestructura → dominio
        }
    }
}

struct UserEntity: Codable { let id: UUID; let name: String }


// MARK: - CONCEPTO 3: throws vs Result<T, Error>

// Dos formas de modelar operaciones que pueden fallar.
// Cuándo usar cada una:
//
// throws: cuando el error es excepcional y el caller SIEMPRE debería manejarlo.
//   → Operaciones de red, I/O, parsing
//   → El flujo normal no incluye el error
//
// Result<T, E>: cuando el error es un resultado válido del dominio.
//   → Formularios con validación (éxito o lista de errores)
//   → Operaciones donde quieres acumular múltiples errores
//   → APIs síncronas que necesitas pasar como valor (callbacks, tests)

// throws — para errores excepcionales
func fetchData() async throws -> Data {
    try await URLSession.shared.data(from: URL(string: "https://api.example.com")!).0
}

// Result — para validación (el error es un resultado esperado)
enum ValidationError: Error {
    case tooShort(minLength: Int)
    case tooLong(maxLength: Int)
    case invalidFormat
    case alreadyTaken
}

func validateUsername(_ username: String) -> Result<String, ValidationError> {
    if username.count < 3  { return .failure(.tooShort(minLength: 3)) }
    if username.count > 20 { return .failure(.tooLong(maxLength: 20)) }
    if username.contains(" ") { return .failure(.invalidFormat) }
    return .success(username)
}

// Usar switch para consumir un Result:
func handleUsernameValidation(username: String) {
    switch validateUsername(username) {
    case .success(let valid):
        print("Username válido: \(valid)")
    case .failure(.tooShort(let min)):
        print("Demasiado corto — mínimo \(min) caracteres")
    case .failure(.tooLong(let max)):
        print("Demasiado largo — máximo \(max) caracteres")
    case .failure(.invalidFormat):
        print("Formato inválido")
    case .failure(.alreadyTaken):
        print("Nombre de usuario ya en uso")
    }
}


// MARK: - CONCEPTO 4: Presentar errores en SwiftUI

// El ViewModel decide cómo presentar cada error.
// La View solo muestra lo que el ViewModel le dice.

@Observable
@MainActor
final class OrderViewModel {
    var order: OrderEntity?
    var isLoading = false

    // Estado de error estructurado — la View puede reaccionar diferente
    // dependiendo del tipo de error
    var errorState: ErrorState?

    enum ErrorState {
        case recoverable(message: String, action: String)  // puede reintentar
        case fatal(message: String)                        // no puede hacer nada
        case requiresLogin                                  // redirigir a login
    }

    func loadOrder(id: UUID) async {
        isLoading = true
        errorState = nil

        do {
            // order = try await orderRepository.fetch(id: id)
            throw AppError.noInternet  // simulación
        } catch let error as AppError {
            errorState = mapToErrorState(error)
        } catch {
            errorState = .fatal(message: "Error inesperado")
        }

        isLoading = false
    }

    private func mapToErrorState(_ error: AppError) -> ErrorState {
        switch error {
        case .sessionExpired, .unauthorized:
            return .requiresLogin
        case .noInternet, .requestTimeout, .serverUnavailable:
            return .recoverable(
                message: error.localizedDescription ?? "",
                action: "Reintentar"
            )
        default:
            return .fatal(message: error.localizedDescription ?? "Error desconocido")
        }
    }
}

struct OrderEntity: Identifiable { let id: UUID }

// La View reacciona al tipo de error:
struct OrderView: View {
    @State private var vm = OrderViewModel()
    let orderID: UUID

    var body: some View {
        Group {
            if vm.isLoading {
                ProgressView()
            } else if let order = vm.order {
                Text("Pedido: \(order.id)")
            } else if let error = vm.errorState {
                errorView(for: error)
            }
        }
        .task { await vm.loadOrder(id: orderID) }
    }

    @ViewBuilder
    private func errorView(for state: OrderViewModel.ErrorState) -> some View {
        switch state {
        case .recoverable(let message, let action):
            VStack {
                Text(message)
                Button(action) { Task { await vm.loadOrder(id: orderID) } }
            }
        case .fatal(let message):
            Text(message).foregroundStyle(.red)
        case .requiresLogin:
            // NavigationLink o redirección al login
            Text("Sesión expirada")
        }
    }
}


// MARK: - CONCEPTO 5: Error propagation en Use Cases

// Un Use Case puede añadir contexto al error antes de propagarlo.
// No siempre tiene que relanzar el error original.

struct PlaceOrderUseCase {
    private let orderRepo: any OrderDomainRepositoryProtocol
    private let inventoryRepo: any InventoryRepositoryProtocol

    init(
        orderRepo: any OrderDomainRepositoryProtocol,
        inventoryRepo: any InventoryRepositoryProtocol
    ) {
        self.orderRepo = orderRepo
        self.inventoryRepo = inventoryRepo
    }

    func execute(items: [CartItem]) async throws -> PlacedOrder {
        // Verificar inventario primero
        for item in items {
            let available = try await inventoryRepo.checkStock(productID: item.productID)
            guard available >= item.quantity else {
                // Transformar error genérico en error de negocio específico
                throw AppError.operationNotPermitted(
                    reason: "Sin stock suficiente para '\(item.productName)'"
                )
            }
        }

        // Crear el pedido
        return try await orderRepo.create(items: items)
    }
}

struct CartItem { let productID: UUID; let productName: String; let quantity: Int }
struct PlacedOrder { let id: UUID }

protocol OrderDomainRepositoryProtocol: Sendable {
    func create(items: [CartItem]) async throws -> PlacedOrder
}

protocol InventoryRepositoryProtocol: Sendable {
    func checkStock(productID: UUID) async throws -> Int
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum ErrorPropagationExercises
// =============================================================================

enum ErrorPropagationExercises {

    // MARK: EJ 1 — ⭐⭐ throws vs Result
    // Para cada caso, decide si usarías throws o Result<T, Error>:
    //   a) Descargar el perfil de usuario desde la API
    //   b) Validar un número de tarjeta de crédito (longitud, checksum de Luhn)
    //   c) Parsear un archivo JSON de configuración al arrancar la app
    //   d) Comprobar si un username está disponible (puede estar libre o en uso)
    //   e) Leer un archivo de disco que puede no existir

    // Responde en comentario


    // MARK: EJ 2 — ⭐⭐⭐ Diseñar errores de dominio
    // Diseña el enum de domain errors para una app de banco.
    // Debe cubrir: errores de red, autenticación, saldo insuficiente,
    // límites de transferencia, cuenta bloqueada.
    // Añade isRecoverable y un mensaje de usuario para cada caso.

    // enum BankingError: Error, LocalizedError { ... }


    // MARK: EJ 3 — ⭐⭐⭐ ErrorState en ViewModel
    // Implementa un ViewModel para una pantalla de transferencia bancaria.
    // Debe manejar al menos: sin conexión (reintentable), saldo insuficiente (fatal),
    // cuenta bloqueada (requiere contactar soporte), sesión expirada (login).
    // La View debe recibir suficiente información para renderizar cada caso distinto.

    // Tu implementación aquí


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: error handling en toda la stack
    // Traza el flujo de errores para este escenario:
    //   · El usuario pulsa "Pagar"
    //   · La API devuelve HTTP 409 (conflict) con body: {"code": "INSUFFICIENT_FUNDS"}
    //   · ¿Qué hace cada capa? Repository, UseCase, ViewModel, View
    //   · ¿Dónde se hace el mapeo de 409 → domain error?
    //   · ¿La View necesita saber que fue un 409?

    // Responde en comentario

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   a) throws → descargar de la API es excepcional (falla de red, servidor caído)
//   b) Result<String, ValidationError> → la validación puede devolver varios errores
//      específicos; el error es un resultado esperado del proceso
//   c) throws → si el config no parsea, la app no puede arrancar — es excepcional
//   d) Result<Bool, AppError> o simplemente throws → depende.
//      Si "en uso" es un resultado esperado del dominio: Result.
//      Si quieres unificar el manejo de errores de red: throws con domain error.
//   e) throws → la ausencia del archivo es excepcional en la mayoría de contextos;
//      si es esperado, usa try? y trata nil como "archivo no existe"
//
// EJ 2: (esquema)
//    enum BankingError: Error, LocalizedError {
//        case noInternet, timeout
//        case sessionExpired, invalidCredentials
//        case insufficientFunds(available: Decimal, required: Decimal)
//        case transferLimitExceeded(limit: Decimal)
//        case accountBlocked(reason: String)
//        case recipientNotFound
//        var isRecoverable: Bool { ... }
//        var errorDescription: String? { ... }
//    }
//
// EJ 3: Similar al patrón ErrorState de OrderViewModel en el Concepto 4.
//    Mapear BankingError a casos de ErrorState, donde la View recibe
//    suficiente contexto para mostrar una acción relevante al usuario.
//
// EJ 4: Flujo completo:
//   Repository: recibe HTTPResponse 409, lee el body, lo decodifica.
//     → Detecta code == "INSUFFICIENT_FUNDS", lanza AppError.insufficientFunds.
//     → NUNCA expone el 409 ni el body JSON al ViewModel.
//   UseCase: recibe AppError.insufficientFunds.
//     → En este caso lo propaga tal cual (no necesita transformación).
//     → Podría añadir contexto de negocio (ej: si la operación era programada,
//        lanzar un error diferente con más contexto).
//   ViewModel: recibe AppError, lo mapea a ErrorState.fatal (no es recuperable).
//     → Almacena el mensaje en errorMessage o errorState.
//   View: muestra alert o inline error con el mensaje.
//     → NO sabe que fue un 409. No le importa.
//   Por qué la View no necesita saber que fue un 409:
//     · Los status codes son un detalle de HTTP/REST
//     · Si mañana la API cambia 409 por 422, nada de UI cambia
//     · La View solo necesita saber: "¿puedo reintentar? ¿qué le digo al usuario?"
