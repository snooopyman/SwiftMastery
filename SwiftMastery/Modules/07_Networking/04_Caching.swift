// =============================================================================
// MÓDULO 07 · Networking — Caché y Estrategias Offline
// =============================================================================
// Prerequisito: 01_URLSession.swift, 03_ErrorHandling.swift
// Nivel: Senior
// =============================================================================

import Foundation


// MARK: - ¿POR QUÉ LA CACHÉ ES IMPORTANTE?
//
// Una app sin caché es inutilizable sin internet.
// Una app con caché mal diseñada muestra datos obsoletos o se queda sin espacio.
//
// Tres estrategias principales:
//   1. Cache-First (offline first): muestra caché inmediatamente, actualiza en bg
//   2. Network-First:              intenta red, cae a caché solo si falla
//   3. Stale-While-Revalidate:     muestra caché + actualiza silenciosamente
//
// Cuándo usar cada una:
//   Cache-First     → feeds, listas que cambian poco (perfil, catálogo)
//   Network-First   → datos críticos en tiempo real (saldo, stock)
//   Stale-While-Reval → contenido editorial (artículos, noticias)


// MARK: - CONCEPTO 1: URLCache — caché HTTP nativa

// URLCache intercepta responses y las almacena automáticamente si el servidor
// envía las cabeceras correctas (Cache-Control, Expires, ETag).
// iOS mantiene una instancia shared — para apps, configura una propia.

func configureURLCache() {
    // memoryCapacity en bytes — 50MB en RAM
    // diskCapacity en bytes   — 500MB en disco
    let cache = URLCache(
        memoryCapacity: 50 * 1024 * 1024,
        diskCapacity: 500 * 1024 * 1024
    )
    URLCache.shared = cache
}

// Forzar política de caché en una URLRequest concreta:
func fetchWithCachePolicy(url: URL) async throws -> Data {
    var request = URLRequest(url: url)
    // returnCacheDataElseLoad: usa caché si existe, red solo si no hay caché
    request.cachePolicy = .returnCacheDataElseLoad

    let (data, _) = try await URLSession.shared.data(for: request)
    return data
}

// Políticas disponibles:
// .useProtocolCachePolicy     → respeta las cabeceras del servidor (defecto)
// .reloadIgnoringLocalCache   → siempre red, nunca caché
// .returnCacheDataElseLoad    → caché primero, red como fallback
// .returnCacheDataDontLoad    → solo caché, falla si no hay (offline puro)


// MARK: - CONCEPTO 2: Caché manual con actor

// Para datos que no pasan por HTTP (procesados, transformados, combinados),
// implementas tu propia caché. Usar actor garantiza thread safety sin locks.

actor ImageCache {
    private var cache: [URL: Data] = [:]

    func image(for url: URL) -> Data? {
        cache[url]
    }

    func store(_ data: Data, for url: URL) {
        cache[url] = data
    }

    func remove(for url: URL) {
        cache.removeValue(forKey: url)
    }

    func clear() {
        cache.removeAll()
    }
}

// Patrón cache-aside: busca en caché, si no hay descarga y almacena
func loadImage(url: URL, cache: ImageCache) async throws -> Data {
    // 1. Intentar caché
    if let cached = await cache.image(for: url) {
        return cached
    }
    // 2. Descargar
    let (data, response) = try await URLSession.shared.data(from: url)
    guard let http = response as? HTTPURLResponse,
          (200..<300).contains(http.statusCode) else {
        throw URLError(.badServerResponse)
    }
    // 3. Almacenar en caché para la próxima vez
    await cache.store(data, for: url)
    return data
}


// MARK: - CONCEPTO 3: Caché con expiración (TTL)

// URLCache respeta Cache-Control del servidor, pero a veces necesitas
// control propio sobre cuándo expiran los datos.

struct CachedValue<T> {
    let value: T
    let expiresAt: Date

    var isExpired: Bool {
        Date.now > expiresAt
    }
}

actor TTLCache<Key: Hashable, Value> {
    private var storage: [Key: CachedValue<Value>] = [:]
    private let ttl: Duration

    init(ttl: Duration) {
        self.ttl = ttl
    }

    func get(_ key: Key) -> Value? {
        guard let entry = storage[key], !entry.isExpired else {
            storage.removeValue(forKey: key)  // limpia expirados
            return nil
        }
        return entry.value
    }

    func set(_ value: Value, for key: Key) {
        let expiry = Date.now.addingTimeInterval(ttl.timeInterval)
        storage[key] = CachedValue(value: value, expiresAt: expiry)
    }
}

// Extensión para convertir Duration a TimeInterval
extension Duration {
    var timeInterval: TimeInterval {
        let (seconds, attoseconds) = components
        return TimeInterval(seconds) + TimeInterval(attoseconds) * 1e-18
    }
}


// MARK: - CONCEPTO 4: Estrategia Stale-While-Revalidate

// Devuelve datos de caché inmediatamente (para UX rápida)
// y en background actualiza silenciosamente.
// La próxima petición ya tendrá los datos frescos.

@MainActor
class ArticleFeedViewModel {
    var articles: [String] = []   // simplificado
    private let cache = TTLCache<String, [String]>(ttl: .seconds(300))

    func loadArticles() async {
        let cacheKey = "feed"

        // Paso 1: mostrar caché inmediatamente (si existe)
        if let cached = await cache.get(cacheKey) {
            articles = cached
        }

        // Paso 2: refrescar desde red en segundo plano
        Task {
            do {
                let fresh = try await fetchArticlesFromNetwork()
                await cache.set(fresh, for: cacheKey)
                articles = fresh  // seguimos en @MainActor — actualización segura
            } catch {
                // No mostrar error si ya tenemos datos en caché
                if articles.isEmpty {
                    // Solo mostrar error si no teníamos nada
                    print("Error cargando artículos: \(error)")
                }
            }
        }
    }

    private func fetchArticlesFromNetwork() async throws -> [String] {
        // Simulación — en real sería una llamada URLSession
        try await Task.sleep(for: .milliseconds(500))
        return ["Artículo 1", "Artículo 2", "Artículo 3"]
    }
}


// MARK: - CONCEPTO 5: Offline-First con persistencia en disco

// Para offline real, la caché en memoria no es suficiente — se pierde al relanzar la app.
// SwiftData o FileManager para persistir respuestas en disco.

// Ejemplo simple con FileManager (para JSON que no necesita consultas):
actor DiskCache {
    private let directory: URL

    init(name: String) throws {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        directory = caches.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func load(key: String) throws -> Data? {
        let file = directory.appendingPathComponent(key)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return try Data(contentsOf: file)
    }

    func save(_ data: Data, key: String) throws {
        let file = directory.appendingPathComponent(key)
        try data.write(to: file, options: .atomic)
    }

    func clear(key: String) throws {
        let file = directory.appendingPathComponent(key)
        if FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum CachingExercises
// =============================================================================

enum CachingExercises {

    // MARK: EJ 1 — ⭐⭐ Política de caché correcta
    // Para cada caso, elige la URLRequest.CachePolicy correcta y justifica:
    //   a) Mostrar el perfil del usuario (cambia raramente, quieres UX rápida)
    //   b) Verificar si un pago se ha completado (crítico, debe ser real-time)
    //   c) Mostrar lista de países (datos estáticos, casi nunca cambian)
    //   d) App en modo avión que no debe hacer ninguna llamada de red

    // Responde en comentario:
    //   a) ...
    //   b) ...
    //   c) ...
    //   d) ...


    // MARK: EJ 2 — ⭐⭐⭐ Cache actor thread-safe
    // Implementa un ImageLoader con:
    //   · Caché en memoria (actor)
    //   · Si no está en caché, descarga y almacena
    //   · Si dos peticiones simultáneas piden la misma URL, solo descarga una vez
    //   (el segundo punto es el difícil — ¿cómo evitas la descarga doble?)

    actor ImageLoader {
        // Tu implementación aquí
        func load(url: URL) async throws -> Data {
            fatalError("Sin implementar")
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ Stale-While-Revalidate
    // Implementa un ViewModel con estrategia stale-while-revalidate:
    //   · Devuelve datos de caché inmediatamente si los hay
    //   · Actualiza desde red en background
    //   · Si no hay caché, espera a la red y muestra un loading state

    @MainActor
    class ProductsViewModel {
        var products: [String] = []
        var isLoading = false

        func load() async {
            // Tu implementación aquí
        }
    }


    // MARK: EJ 4 — ⭐⭐⭐⭐ Senior: invalidación de caché
    // Uno de los problemas más difíciles en CS es la invalidación de caché.
    // Tienes un TTLCache de 5 minutos para el perfil de usuario.
    // El usuario actualiza su avatar en la app — ¿cómo invalidas la caché inmediatamente?
    // ¿Qué estrategias conoces para este problema?

    // Responde en comentario y escribe pseudocódigo si lo necesitas

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//   a) .returnCacheDataElseLoad → muestra caché rápido, datos frescos si no hay caché
//   b) .reloadIgnoringLocalCache → nunca caché, siempre datos reales del servidor
//   c) .returnCacheDataElseLoad con TTL largo (o hasta reloadIgnoringLocalCacheData)
//      — los países cambian tan poco que una caché de días/semanas es válida
//   d) .returnCacheDataDontLoad → solo caché local, sin intentar red en absoluto
//
// EJ 2: El truco del "no descarga doble" se resuelve con un diccionario de Tasks en vuelo:
//    actor ImageLoader {
//        private var cache: [URL: Data] = [:]
//        private var inFlight: [URL: Task<Data, Error>] = [:]
//
//        func load(url: URL) async throws -> Data {
//            if let cached = cache[url] { return cached }
//            // Si ya hay una descarga en vuelo para esta URL, espera a ella
//            if let existing = inFlight[url] { return try await existing.value }
//            // Nueva descarga
//            let task = Task<Data, Error> {
//                let (data, _) = try await URLSession.shared.data(from: url)
//                return data
//            }
//            inFlight[url] = task
//            do {
//                let data = try await task.value
//                cache[url] = data
//                inFlight.removeValue(forKey: url)
//                return data
//            } catch {
//                inFlight.removeValue(forKey: url)
//                throw error
//            }
//        }
//    }
//
// EJ 3:
//    func load() async {
//        let cacheKey = "products"
//        let cachedData = await cache.get(cacheKey)
//        if let cached = cachedData {
//            products = cached
//        } else {
//            isLoading = true
//        }
//        do {
//            let fresh = try await fetchFromNetwork()
//            products = fresh
//            await cache.set(fresh, for: cacheKey)
//        } catch {
//            if cachedData == nil { /* mostrar error */ }
//        }
//        isLoading = false
//    }
//
// EJ 4: Estrategias de invalidación:
//   1. Invalidación explícita: al guardar el perfil, llama cache.clear("user_profile").
//      El siguiente load() irá a red. Simple y predecible.
//   2. Versioning/ETag: el servidor devuelve un ETag (hash del recurso).
//      Al hacer petición, envías If-None-Match: <etag>. Si no ha cambiado: 304 Not Modified.
//   3. Event-driven: el servidor envía un push notification cuando cambia el perfil.
//      El cliente invalida la caché al recibirlo.
//   4. Short TTL: TTL de 30s en lugar de 5min para datos que cambian frecuentemente.
//   El patrón más robusto en apps móviles: invalidación explícita + ETag como verificación.
//   Nunca confíes solo en el TTL para datos que el usuario puede modificar.
