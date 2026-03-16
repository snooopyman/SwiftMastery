// =============================================================================
// MÓDULO 07 · Networking — URLSession con async/await
// =============================================================================
// Prerequisito: 02_Concurrency (async/await, Tasks, error handling)
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿QUÉ ES URLSession?
//
// URLSession es el framework nativo de Apple para todas las operaciones de red.
// Desde iOS 15 / Swift 5.5 expone una API async/await de primera clase.
//
// Tres tipos de tareas:
//   · data(from:)     → carga todo el cuerpo en memoria (JSON, APIs)
//   · download(from:) → escribe a disco, mejor para archivos grandes
//   · upload(for:from:) → sube datos (multipart, binarios)
//
// Por qué async/await en lugar de completion handlers:
//   · Manejo de errores con throws en lugar de (Data?, URLResponse?, Error?)
//   · El compilador razona sobre el flujo — no hay callback hell
//   · Cancelación automática al cancelar la Task padre


// MARK: - CONCEPTO 1: Petición GET básica

// URLSession.shared es el singleton. Para producción usarás una instancia
// con URLSessionConfiguration personalizada (timeouts, caché, headers).

func fetchUser(id: Int) async throws -> Data {
    let url = URL(string: "https://api.example.com/users/\(id)")!
    // data(from:) suspende la task — el thread queda libre para otro trabajo
    let (data, response) = try await URLSession.shared.data(from: url)

    // Siempre valida el status code — URLSession no lanza error en 4xx/5xx
    guard let http = response as? HTTPURLResponse,
          (200..<300).contains(http.statusCode) else {
        throw URLError(.badServerResponse)
    }
    return data
}


// MARK: - CONCEPTO 2: Decodificación con Codable

// El patrón estándar: fetch + decode en una sola función tipada.
// JSONDecoder configurable para snake_case, fechas ISO8601, etc.

struct User: Codable {
    let id: Int
    let name: String
    let email: String
}

func fetchDecodedUser(id: Int) async throws -> User {
    let url = URL(string: "https://api.example.com/users/\(id)")!
    let (data, response) = try await URLSession.shared.data(from: url)

    guard let http = response as? HTTPURLResponse,
          (200..<300).contains(http.statusCode) else {
        throw URLError(.badServerResponse)
    }

    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase  // user_name → userName
    return try decoder.decode(User.self, from: data)
}


// MARK: - CONCEPTO 3: Petición POST con URLRequest

// Para POST/PUT/PATCH necesitas configurar URLRequest manualmente.
// El body va como Data — usa JSONEncoder para serializar.

struct CreateUserRequest: Encodable {
    let name: String
    let email: String
}

func createUser(_ body: CreateUserRequest) async throws -> User {
    let url = URL(string: "https://api.example.com/users")!

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")

    let encoder = JSONEncoder()
    request.httpBody = try encoder.encode(body)

    let (data, response) = try await URLSession.shared.data(for: request)

    guard let http = response as? HTTPURLResponse,
          (200..<300).contains(http.statusCode) else {
        throw URLError(.badServerResponse)
    }

    return try JSONDecoder().decode(User.self, from: data)
}


// MARK: - CONCEPTO 4: Download de archivos grandes

// download(from:) escribe directamente a disco — no carga en RAM.
// Ideal para imágenes grandes, PDFs, vídeos.
// Devuelve una URL temporal que debes mover antes de que se borre.

func downloadFile(from url: URL, to destination: URL) async throws {
    let (tempURL, response) = try await URLSession.shared.download(from: url)

    guard let http = response as? HTTPURLResponse,
          (200..<300).contains(http.statusCode) else {
        throw URLError(.badServerResponse)
    }

    // tempURL se borra cuando la función retorna — muévelo inmediatamente
    try FileManager.default.moveItem(at: tempURL, to: destination)
}


// MARK: - CONCEPTO 5: Cancelación automática con Task

// Una ventaja clave de async/await: al cancelar la Task padre,
// URLSession cancela la petición de red automáticamente.
// No necesitas gestionar referencias a URLSessionTask manualmente.

@MainActor
class SearchViewModel {
    private var searchTask: Task<Void, Never>?

    func search(query: String) {
        // Cancela la búsqueda anterior antes de lanzar una nueva
        searchTask?.cancel()

        searchTask = Task {
            do {
                // Si la task se cancela, data(from:) lanza CancellationError
                let url = URL(string: "https://api.example.com/search?q=\(query)")!
                let (data, _) = try await URLSession.shared.data(from: url)
                // Procesar data...
                _ = data
            } catch is CancellationError {
                // Cancelación esperada — no es un error real
            } catch {
                // Manejar errores de red reales
                print("Error de red: \(error)")
            }
        }
    }
}


// MARK: - CONCEPTO 6: URLSessionConfiguration

// Para apps de producción, configura una instancia dedicada en lugar de .shared.
// .shared no admite background downloads ni delegates.

func makeSession() -> URLSession {
    let config = URLSessionConfiguration.default
    config.timeoutIntervalForRequest = 30    // 30s por request
    config.timeoutIntervalForResource = 300  // 5min para el recurso completo
    config.waitsForConnectivity = true       // espera si no hay red en lugar de fallar
    config.httpMaximumConnectionsPerHost = 6 // máximo de conexiones simultáneas

    // Headers comunes — se aplican a todas las peticiones
    config.httpAdditionalHeaders = [
        "Accept": "application/json",
        "Accept-Language": "es-ES"
    ]

    return URLSession(configuration: config)
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum URLSessionExercises
// =============================================================================

enum URLSessionExercises {

    // MARK: EJ 1 — ⭐⭐ GET + Codable
    // Implementa fetchPosts() que descargue un array de Post desde
    // "https://jsonplaceholder.typicode.com/posts" y los decodifique.
    // Valida el status code antes de decodificar.

    struct Post: Codable {
        let id: Int
        let title: String
        let body: String
        let userId: Int
    }

    static func ej1() async throws -> [Post] {
        // Tu implementación aquí
        fatalError("Sin implementar")
    }


    // MARK: EJ 2 — ⭐⭐ POST con body
    // Implementa createPost(title:body:userId:) que haga un POST a
    // "https://jsonplaceholder.typicode.com/posts" con JSON body
    // y devuelva el Post creado (el servidor devuelve id: 101).

    static func ej2(title: String, body: String, userId: Int) async throws -> Post {
        // Tu implementación aquí
        fatalError("Sin implementar")
    }


    // MARK: EJ 3 — ⭐⭐⭐ Cancelación con debounce
    // Tienes un campo de búsqueda. Cada vez que el usuario escribe una letra
    // debes cancelar la búsqueda anterior y lanzar una nueva.
    // Implementa SearchService con método search(query:) que cancele tareas previas.
    // ¿Qué ocurre si cancelas una URLSession task a mitad? ¿Qué error recibes?

    @MainActor
    class SearchService {
        // Tu implementación aquí
    }


    // MARK: EJ 4 — ⭐⭐⭐ Varias peticiones en paralelo
    // Dado un array de IDs [1, 2, 3, 4, 5], descarga todos los posts en paralelo
    // usando async let o TaskGroup. ¿Cuál usarías aquí? ¿Por qué?

    static func ej4(ids: [Int]) async throws -> [Post] {
        // Tu implementación aquí
        fatalError("Sin implementar")
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: URLSession y actor isolation
    // Este código tiene un bug de concurrencia. Identifícalo y corrígelo.

    @MainActor
    class FeedViewModel {
        var posts: [Post] = []

        func loadFeed() {
            Task.detached {
                let url = URL(string: "https://jsonplaceholder.typicode.com/posts")!
                let (data, _) = try await URLSession.shared.data(from: url)
                let decoded = try JSONDecoder().decode([Post].self, from: data)
                self.posts = decoded  // ← ¿hay bug aquí?
            }
        }
    }

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//    static func ej1() async throws -> [Post] {
//        let url = URL(string: "https://jsonplaceholder.typicode.com/posts")!
//        let (data, response) = try await URLSession.shared.data(from: url)
//        guard let http = response as? HTTPURLResponse,
//              (200..<300).contains(http.statusCode) else {
//            throw URLError(.badServerResponse)
//        }
//        return try JSONDecoder().decode([Post].self, from: data)
//    }
//
// EJ 2:
//    static func ej2(title: String, body: String, userId: Int) async throws -> Post {
//        let url = URL(string: "https://jsonplaceholder.typicode.com/posts")!
//        var request = URLRequest(url: url)
//        request.httpMethod = "POST"
//        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
//        let payload = ["title": title, "body": body, "userId": userId] as [String: Any]
//        request.httpBody = try JSONSerialization.data(withJSONObject: payload)  // excepc: usar Encodable struct
//        let (data, _) = try await URLSession.shared.data(for: request)
//        return try JSONDecoder().decode(Post.self, from: data)
//    }
//    Nota: mejor usar un Encodable struct + JSONEncoder en lugar de JSONSerialization.
//
// EJ 3:
//    @MainActor class SearchService {
//        private var searchTask: Task<Void, Never>?
//        func search(query: String) {
//            searchTask?.cancel()
//            searchTask = Task {
//                do {
//                    let url = URL(string: "https://api.example.com/search?q=\(query)")!
//                    let (data, _) = try await URLSession.shared.data(from: url)
//                    _ = data
//                } catch is CancellationError {
//                    // Ignorar — cancelación esperada
//                } catch { print(error) }
//            }
//        }
//    }
//    Al cancelar, URLSession lanza URLError(.cancelled) que se convierte en CancellationError.
//
// EJ 4: TaskGroup es mejor para arrays dinámicos de tamaño desconocido.
//    async let requiere que el número de tareas sea conocido en compile time.
//    static func ej4(ids: [Int]) async throws -> [Post] {
//        try await withThrowingTaskGroup(of: Post.self) { group in
//            for id in ids {
//                group.addTask {
//                    let url = URL(string: "https://jsonplaceholder.typicode.com/posts/\(id)")!
//                    let (data, _) = try await URLSession.shared.data(from: url)
//                    return try JSONDecoder().decode(Post.self, from: data)
//                }
//            }
//            return try await group.reduce(into: []) { $0.append($1) }
//        }
//    }
//
// EJ 5: BUG → Task.detached no hereda @MainActor.
//    self.posts = decoded se ejecuta fuera del main actor → data race en Swift 6.
//    CORRECCIÓN: usar Task { } (hereda @MainActor) en lugar de Task.detached { }
//    O bien: await MainActor.run { self.posts = decoded } dentro del detached.
//    Con SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor, Task { } hereda el contexto correcto.
