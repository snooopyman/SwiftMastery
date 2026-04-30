# Swift Reference — Módulos 00–12
> Tutorial completo para juniors + repaso de entrevistas senior
> Stack: Swift 6.2 · iOS 18+ · SwiftUI · SwiftData · Strict Concurrency
> Última actualización: marzo 2026

---

## Índice

- [Módulo 00 · iOS por dentro](#módulo-00--ios-por-dentro)
- [Módulo 01 · Sistema de Tipos](#módulo-01--sistema-de-tipos)
- [Módulo 02 · Concurrencia Moderna](#módulo-02--concurrencia-moderna)
- [Módulo 03 · Protocolos y Generics](#módulo-03--protocolos-y-generics)
- [Módulo 04 · SwiftUI Avanzado](#módulo-04--swiftui-avanzado)
- [Módulo 05 · SwiftData](#módulo-05--swiftdata)
- [Módulo 06 · Combine](#módulo-06--combine)
- [Módulo 07 · Networking](#módulo-07--networking)
- [Módulo 08 · Arquitectura](#módulo-08--arquitectura)
- [Módulo 09 · Testing](#módulo-09--testing)
- [Módulo 10 · Performance & Debug](#módulo-10--performance--debug)
- [Módulo 11 · Design System & Liquid Glass](#módulo-11--design-system--liquid-glass)
- [Módulo 12 · AI-Assisted Development](#módulo-12--ai-assisted-development)
- [Tabla de Migraciones Swift 5 → 6.2](#tabla-de-migraciones-swift-5--62)

---

# Módulo 00 · iOS por dentro

## Proceso y Threads

### ¿Qué es?
Cuando lanzas una app en iOS, el sistema operativo crea un **proceso** aislado. Ese proceso tiene:
- **Un solo heap** compartido entre todos los threads
- **Un stack por thread** (privado, solo ese thread puede acceder)
- **Un hilo principal** (main thread) donde arranca la app

### Stack vs Heap

```
STACK (por thread)          HEAP (compartido)
─────────────────           ─────────────────
│ frame función 3 │         │ objeto A        │
│ frame función 2 │         │ objeto B        │
│ frame función 1 │         │ objeto C        │
│    main()       │         │ (creados con    │
└─────────────────┘          new / class)    │
```

| | Stack | Heap |
|---|---|---|
| **Quién lo usa** | Un solo thread | Todos los threads |
| **Gestión** | Automática (LIFO) | ARC (retain/release) |
| **Velocidad** | Rapidísimo (solo mover puntero) | Más lento (alloc + ref counting) |
| **Qué vive aquí** | Variables locales, structs, valores | Clases, closures capturadas |
| **Sincronización** | No necesita (privado) | Necesaria (acceso concurrente) |

**¿Cuántos stacks tiene una app con 4 threads?** → 4 stacks, uno por thread. No son accesibles entre ellos — por eso el stack es seguro sin locks.

### El Main Thread y por qué la UI es solo suya

UIKit y SwiftUI no son thread-safe. El **main thread** es el único que puede:
- Actualizar vistas
- Responder a toques
- Hacer layout y rendering

Si haces trabajo de UI desde un thread background → **crash o comportamiento indefinido**.

```swift
// ❌ INCORRECTO — actualizar UI desde background
Task.detached {
    let data = await fetchData()
    imageView.image = UIImage(data: data)  // ¡CRASH posible!
}

// ✅ CORRECTO
Task.detached {
    let data = await fetchData()
    await MainActor.run {
        imageView.image = UIImage(data: data)
    }
}
```

### El Run Loop

El **Run Loop** es el bucle de eventos del main thread. Gestiona:
- Eventos de toque del usuario
- Temporizadores (Timer)
- Fuentes de red
- Renderizado de pantalla (a 60/120 fps)

Si bloqueas el Run Loop (con trabajo pesado en main thread) → la app se congela. El usuario ve la UI "congelada" y iOS puede matar la app si tarda demasiado.

### GCD vs Swift Concurrency

**Problema de GCD (Grand Central Dispatch):**
```swift
// ❌ GCD: puede crear cientos de threads → thread explosion
DispatchQueue.global().async {
    // Si 200 tasks esperan I/O, GCD crea 200 threads
    // El sistema colapsa gestionando threads
}
```

**Solución: Cooperative Thread Pool (Swift Concurrency):**
```swift
// ✅ Swift Concurrency: N threads = N CPU cores (ej: 6 en iPhone 15)
// Las 200 tasks COMPARTEN esos 6 threads
// Cuando una tarea espera I/O → SUSPENDE (libera el thread)
// El thread acepta otra tarea mientras tanto
await fetchData()  // suspende aquí, no bloquea el thread
```

**Blocking vs Suspension:**
- **Blocking**: el thread queda inútil esperando. Sistema necesita crear más threads.
- **Suspension**: la tarea se pausa, el thread queda libre para otras tareas. Eficiente.

**Regla de oro:** en Swift Concurrency, NUNCA bloquees un thread con `Thread.sleep`, `semaphore.wait`, o código CPU-intensivo largo sin `Task.yield()`.

---

# Módulo 01 · Sistema de Tipos

## 1.1 Struct vs Class

### ¿Qué son?

**Struct** = tipo por **valor**. Cada copia es independiente.
**Class** = tipo por **referencia**. Múltiples variables apuntan al mismo objeto.

```swift
// STRUCT — copia independiente
struct Punto { var x: Int; var y: Int }
var a = Punto(x: 0, y: 0)
var b = a          // b es UNA COPIA
b.x = 10
print(a.x)  // → 0  (a no cambió)

// CLASS — referencia compartida
class Nodo { var valor: Int; init(_ v: Int) { valor = v } }
var n1 = Nodo(1)
var n2 = n1        // n2 apunta al MISMO objeto
n2.valor = 99
print(n1.valor)  // → 99  (¡cambió porque es el mismo objeto!)
```

### Dónde viven en memoria

**Struct** → generalmente en el **stack** (rápido, sin overhead de ARC)
**Class** → siempre en el **heap** (ARC gestiona la vida del objeto)

Excepciones: un struct dentro de una clase, o un struct capturado por un closure, acaba en el heap.

### Cuándo usar cada uno

| Usar **Struct** cuando... | Usar **Class** cuando... |
|---|---|
| Los datos son independientes por naturaleza | Necesitas identidad compartida |
| Valor matemático (Punto, Color, Rect) | Delegates, callbacks |
| Modelo de datos simple | Subclassing necesario |
| Thread safety (cada thread tiene su copia) | Ciclo de vida gestionado (UIViewController) |
| En SwiftUI (Views, modelos con @Observable) | Interop con ObjC/UIKit |

### `let` con structs vs classes

```swift
// let en STRUCT → nada mutable (ni las propiedades)
let p = Punto(x: 0, y: 0)
// p.x = 5  ← ERROR de compilación

// let en CLASS → la referencia es constante, el CONTENIDO puede cambiar
let nodo = Nodo(1)
nodo.valor = 99  // ✅ OK — let solo fija la referencia, no el objeto
```

### mutating en structs

Un método de struct que modifica `self` debe marcarse `mutating`:

```swift
struct Contador {
    var valor = 0
    mutating func incrementar() { valor += 1 }
    // func reset() { valor = 0 }  ← ERROR sin mutating
}
```

`mutating` reemplaza `self` con una nueva copia modificada. Por eso en una `let` struct no puedes llamar métodos `mutating`.

### Preguntas de entrevista — Struct vs Class

**¿Puede un struct estar en el heap?**
Sí. Si un struct tiene un campo de tipo class (como un Array o String, que internamente son clases), esa parte vive en el heap. También si el struct es capturado por un closure o está como propiedad de una clase.

**¿Por qué los structs son más seguros en concurrencia?**
Cada thread tiene su propia copia → no hay estado compartido → no hay condiciones de carrera.

---

## 1.2 ARC — Automatic Reference Counting

### ¿Qué es ARC?

ARC gestiona la memoria de las clases automáticamente. Cada objeto tiene un **contador de referencias**. Cuando llega a 0, el objeto se destruye (`deinit` se llama).

```
Objeto en heap: { datos... | retainCount: 2 }
                                         ↑
                              Se incrementa con cada nueva referencia
                              Se decrementa cuando la referencia desaparece
                              Llega a 0 → deinit() → memoria liberada
```

```swift
class Persona {
    let nombre: String
    init(_ n: String) { nombre = n; print("init \(n)") }
    deinit { print("deinit \(nombre)") }
}

func ejemplo() {
    let p1 = Persona("Ana")    // retainCount: 1
    let p2 = p1                // retainCount: 2
    print(p1.nombre)
}   // p2 sale de scope → count: 1 → p1 sale → count: 0 → deinit
```

### Retain Cycles — el problema

Un **retain cycle** ocurre cuando dos objetos se referencian mutuamente con `strong`. Ninguno llega a count=0, y hay **memory leak**.

```swift
class Padre {
    var hijo: Hijo?   // strong
    deinit { print("deinit Padre") }
}

class Hijo {
    var padre: Padre?  // strong — ¡RETAIN CYCLE!
    deinit { print("deinit Hijo") }
}

var p: Padre? = Padre()
var h: Hijo? = Hijo()
p?.hijo = h
h?.padre = p

p = nil  // retainCount Padre: 1 (Hijo lo retiene)
h = nil  // retainCount Hijo: 1 (Padre lo retiene)
// ¡NINGÚN deinit se llama! Memory leak.
```

### weak vs unowned

| | `weak` | `unowned` |
|---|---|---|
| **Tipo** | Optional (`T?`) | No-optional (`T`) |
| **Cuando el objeto muere** | Se pone a `nil` automáticamente | El valor queda "dangling" |
| **Si accedes después de muerte** | Seguro (es nil) | **CRASH** |
| **Cuándo usar** | Ciclo de vida incierto | El otro objeto SIEMPRE vive más |

```swift
class Hijo {
    weak var padre: Padre?  // ✅ weak rompe el ciclo
    deinit { print("deinit Hijo") }
}
```

**Regla práctica:**
- `weak` para delegates (el delegate puede vivir menos que tú)
- `weak` en closures capturando `self` cuando el ciclo de vida es incierto
- `unowned` solo cuando SABES con certeza que el objeto referenciado vive más que tú

### Closures y retain cycles

```swift
class ViewModel {
    var nombre = "Ana"
    var closure: (() -> Void)?

    func configurar() {
        // ❌ RETAIN CYCLE: closure retiene self, self retiene closure
        closure = {
            print(self.nombre)
        }

        // ✅ weak: self puede ser nil
        closure = { [weak self] in
            guard let self else { return }
            print(self.nombre)
        }

        // ✅ unowned: self definitivamente vive más que closure
        closure = { [unowned self] in
            print(self.nombre)
        }
    }
}
```

### Cuándo NO hay retain cycle con closures

- La closure no está almacenada (se ejecuta y se descarta)
- La closure es `@escaping` pero no se guarda en `self`
- En `Task {}` — las tasks tienen ciclo de vida propio, no retienen indefinidamente (pero aún recomendamos `[weak self]` en Tasks de larga duración)

---

## 1.3 Enums

### ¿Qué son?

Los enums de Swift son mucho más poderosos que en otros lenguajes. Pueden tener:
- **Raw values**: un valor primitivo asociado al case
- **Associated values**: datos adjuntos a cada case
- **Métodos y propiedades**
- **Conformance a protocolos**

### Raw Values

```swift
enum Prioridad: Int {
    case baja = 1, media = 2, alta = 3
}

enum Color: String {
    case rojo = "red", verde = "green"
}

let p = Prioridad(rawValue: 2)  // Optional<Prioridad> → .media
let c = Color.rojo.rawValue     // "red"

// Con Int, los valores se auto-incrementan:
enum Nivel: Int {
    case principiante  // 0
    case intermedio    // 1
    case experto       // 2
}
```

**Cuándo usar:** cuando el enum representa algo con un valor primitivo serializable (estados en API, códigos de error, niveles).

### Associated Values

```swift
enum Resultado {
    case exito(datos: Data)
    case error(codigo: Int, mensaje: String)
    case vacio
}

// Extracción con pattern matching
let r = Resultado.error(codigo: 404, mensaje: "No encontrado")
switch r {
case .exito(let d):
    procesar(d)
case .error(let codigo, let msg) where codigo >= 500:
    print("Error servidor: \(msg)")
case .error(let codigo, _):
    print("Error \(codigo)")
case .vacio:
    mostrarVacio()
}
```

**Importante:** un enum NO puede tener raw values Y associated values a la vez.

### Pattern Matching

```swift
// switch (exhaustivo por defecto en Swift)
// if case (un solo caso)
// guard case (uno solo, salir si no match)
// for case in (filtrar array)

let resultados: [Resultado] = [.vacio, .exito(datos: Data()), .error(codigo: 500, mensaje: "Fallo")]

for case .error(let codigo, _) in resultados where codigo >= 500 {
    print("Error grave: \(codigo)")
}
```

### CaseIterable

```swift
enum Planeta: CaseIterable {
    case mercurio, venus, tierra, marte
}

Planeta.allCases.forEach { print($0) }  // todos los planetas
Planeta.allCases.count  // 4
```

**Nota:** solo funciona si ningún case tiene associated values.

### Indirect Enums (recursivos)

```swift
indirect enum Arbol {
    case hoja(Int)
    case nodo(Arbol, Arbol)
}

let arbol = Arbol.nodo(.hoja(1), .nodo(.hoja(2), .hoja(3)))
```

`indirect` permite que el enum se referencie a sí mismo. Sin `indirect`, el compilador no puede calcular el tamaño del enum (sería infinito).

### Enums como máquinas de estado

```swift
enum EstadoCarga {
    case inactivo
    case cargando
    case completado(datos: [String])
    case fallido(error: Error)
}
```

Este patrón garantiza que solo existe **un estado a la vez** — imposible tener `isLoading = true` y `isError = true` al mismo tiempo (error clásico con múltiples booleans).

---

## 1.4 Copy-on-Write (COW)

### ¿Qué es?

**Copy-on-Write** es una optimización que hace Swift (y los tipos estándar como Array, Dictionary, String) para evitar copias innecesarias.

**Regla:** la copia real no ocurre al asignar, sino **solo cuando alguien modifica** el valor.

```swift
var a = [1, 2, 3]  // buffer en heap
var b = a           // b y a comparten el MISMO buffer (no hay copia aún)
                    // retainCount del buffer: 2

b.append(4)         // AQUÍ se detecta que el buffer tiene 2 referencias
                    // Swift hace la copia AHORA
                    // a → buffer original [1,2,3]
                    // b → buffer nuevo [1,2,3,4]
```

**Por qué importa:** pasar un Array de 1 millón de elementos a una función es **O(1)** si la función no lo modifica. La copia sería O(n).

### Cómo funciona internamente

Los tipos COW de Swift tienen una clase interna que actúa de buffer:

```swift
// Pseudocódigo de cómo funciona Array internamente:
struct MiArray<T> {
    private var buffer: ArrayBuffer<T>  // clase (heap)

    mutating func append(_ elemento: T) {
        // ¿Soy la única referencia al buffer?
        if !isKnownUniquelyReferenced(&buffer) {
            buffer = buffer.copy()  // copiar SOLO si hay otra referencia
        }
        buffer.append(elemento)
    }
}
```

`isKnownUniquelyReferenced` es la función clave: devuelve `true` si solo hay una referencia a esa instancia de clase.

### Implementar COW personalizado

```swift
private class Almacenamiento<T> {
    var datos: [T]
    init(_ d: [T]) { datos = d }
    func copy() -> Almacenamiento<T> { Almacenamiento(datos) }
}

struct ColeccionCOW<T> {
    private var storage: Almacenamiento<T>

    init(_ datos: [T] = []) {
        storage = Almacenamiento(datos)
    }

    mutating func añadir(_ elemento: T) {
        if !isKnownUniquelyReferenced(&storage) {
            storage = storage.copy()  // copia lazy
        }
        storage.datos.append(elemento)
    }

    var elementos: [T] { storage.datos }
}
```

### COW se pierde cuando...

```swift
class Contenedor {
    var lista = [1, 2, 3]  // Array dentro de clase → NO tiene COW
}

let c1 = Contenedor()
let c2 = c1           // referencia al MISMO objeto
c2.lista.append(4)    // c1.lista también cambió — no hay COW
```

COW solo funciona en **structs**. Dentro de una clase, el buffer siempre es mutable directamente.

### Tipos que usan COW en Swift

`Array`, `Dictionary`, `Set`, `String`, `Data`

---

# Módulo 02 · Concurrencia Moderna

## 2.1 async/await

### ¿Qué es?

`async/await` es el sistema de concurrencia nativo de Swift (desde Swift 5.5). Permite escribir código asíncrono con apariencia síncrona — sin callbacks, sin completion handlers.

```swift
// ❌ ANTES — callback hell
func cargarUsuario(id: Int, completion: @escaping (Result<Usuario, Error>) -> Void) {
    URLSession.shared.dataTask(with: url) { data, _, error in
        if let error { completion(.failure(error)); return }
        completion(.success(usuario))
    }.resume()
}

// ✅ AHORA — async/await
func cargarUsuario(id: Int) async throws -> Usuario {
    let (data, _) = try await URLSession.shared.data(from: url)
    return try JSONDecoder().decode(Usuario.self, from: data)
}
```

### Puntos de suspensión

`await` es un **punto de suspensión**. Cuando el runtime llega a un `await`:
1. La tarea actual se **suspende** (no el thread)
2. El thread queda **libre** para otras tareas
3. Cuando el resultado está listo, la tarea **se reanuda** (posiblemente en otro thread)

### Cooperative Thread Pool

Swift Concurrency usa un pool de threads igual al número de CPU cores. NO crea un thread por tarea. Las tareas se reparten entre esos cores.

**Ventaja:** sin thread explosion. 1000 tareas concurrentes = solo N threads (N = cores).

### async let — paralelismo real

```swift
// SECUENCIAL — total = tiempo(A) + tiempo(B)
let perfil = await cargarPerfil()
let posts = await cargarPosts()

// PARALELO — total = max(tiempo(A), tiempo(B))
async let perfil = cargarPerfil()
async let posts = cargarPosts()
let (p, ps) = try await (perfil, posts)
```

### Migración Swift 5 → 6.2

```swift
// ❌ ANTES — completion handler
func fetch(completion: @escaping (Data?) -> Void) { ... }

// ✅ AHORA — async throws
func fetch() async throws -> Data { ... }

// ❌ ANTES — GCD
DispatchQueue.global().async {
    let data = fetchDataSync()
    DispatchQueue.main.async { self.update(data) }
}

// ✅ AHORA
Task {
    let data = try await fetchData()
    await MainActor.run { self.update(data) }
}
```

---

## 2.2 Tasks

### Task.init vs Task.detached

```swift
// Task.init — HEREDA contexto del padre (actor + prioridad)
@MainActor
func accion() {
    Task {  // hereda @MainActor → corre en main thread
        let data = await fetchData()  // suspende, vuelve a MainActor
    }
}

// Task.detached — NO hereda nada
Task.detached {  // sin actor, sin prioridad heredada
    let data = await fetchData()
}
```

**Cuándo usar Task.detached:** trabajo genuinamente independiente que NO debe estar en ningún actor (procesamiento CPU en background). En la práctica, `Task {}` suele ser mejor.

### Prioridades

```swift
Task(priority: .userInitiated) { }  // respuesta a acción del usuario
Task(priority: .utility) { }        // trabajo secundario
Task(priority: .background) { }     // trabajo que el usuario no nota
```

**Priority Escalation:** si una task de alta prioridad espera el resultado de una de baja prioridad (`await task.value`), Swift sube automáticamente la prioridad de la segunda.

### TaskLocal

```swift
enum Sesion {
    @TaskLocal static var usuarioActual: String = "anónimo"
}

await Sesion.$usuarioActual.withValue("Ana") {
    await procesarPeticion()  // dentro: usuarioActual == "Ana"
}
// fuera: vuelve a "anónimo"
```

---

## 2.3 Cancelación de Tasks

### Cancelación cooperativa

La cancelación es **cooperativa**: el sistema marca la tarea como cancelada, pero la tarea debe comprobar esa marca y actuar. No hay kill forzado.

```swift
// Task.isCancelled — Bool, útil para resultados parciales
func procesarLista(_ items: [Item]) async -> [Resultado] {
    var resultados: [Resultado] = []
    for item in items {
        if Task.isCancelled { return resultados }
        resultados.append(await procesar(item))
    }
    return resultados
}

// Task.checkCancellation() — lanza CancellationError
func importarDatos() async throws {
    for chunk in chunks {
        try Task.checkCancellation()
        await procesarChunk(chunk)
    }
}
```

### withTaskCancellationHandler — reacción inmediata

```swift
func fetchConCancelacion(url: URL) async throws -> Data {
    return try await withTaskCancellationHandler {
        try await URLSession.shared.data(from: url).0
    } onCancel: {
        // se llama SÍNCRONAMENTE al cancelar — aquí cancelas recursos externos
    }
}
```

### defer para limpieza

```swift
func operacionConLimpieza() async throws {
    let recurso = adquirirRecurso()
    defer { recurso.liberar() }  // se ejecuta siempre, incluso si se cancela
    try await procesarConRecurso(recurso)
}
```

---

## 2.4 Actors

### ¿Qué es un Actor?

Un `actor` es como una `class` pero con **aislamiento automático**: solo una tarea puede ejecutar código del actor a la vez. Elimina condiciones de carrera sin locks manuales.

```swift
actor Contador {
    private var valor = 0
    func incrementar() { valor += 1 }
    func obtener() -> Int { valor }
}

let c = Contador()
await c.incrementar()  // await requerido desde fuera del actor
```

**Por qué `await`:** el actor puede estar ocupado. `await` espera a que el actor esté disponible.

### nonisolated

```swift
actor Motor {
    let modelo = "V8"  // let → nonisolated implícito
    var rpm = 0

    nonisolated func descripcion() -> String {
        "Motor \(modelo)"  // solo accede a 'modelo' (let) → OK sin await
    }
}

let m = Motor()
let desc = m.descripcion()  // sin await
```

### @MainActor

```swift
@MainActor
class ViewModel {
    var items: [Item] = []

    func cargar() async {
        let data = await fetchData()  // suspende
        items = procesar(data)        // vuelve a MainActor automáticamente
    }
}

// Desde cualquier contexto:
await MainActor.run { updateUI() }
```

### Actor Reentrancy — la trampa clásica

```swift
actor Cache {
    var datos: [String: Data] = [:]

    func obtener(clave: String) async -> Data {
        if let cached = datos[clave] { return cached }

        let data = await descargar(clave)
        // ⚠️ PELIGRO: otro await puede haber insertado 'clave' mientras esperábamos

        // ✅ CORRECTO: verificar de nuevo después del await
        if let existing = datos[clave] { return existing }
        datos[clave] = data
        return data
    }
}
```

---

## 2.5 Concurrencia Estructurada

### async let — tareas paralelas con tipos distintos

```swift
async let perfil: Perfil = fetchPerfil(id: 1)
async let settings: Configuracion = fetchSettings()
async let notifs: [Notificacion] = fetchNotificaciones()

let (p, s, n) = try await (perfil, settings, notifs)
```

**Cuándo usar:** número fijo de operaciones paralelas con tipos potencialmente distintos.

### TaskGroup — número dinámico de tareas

```swift
func descargarImagenes(urls: [URL]) async throws -> [UIImage] {
    try await withThrowingTaskGroup(of: (Int, UIImage).self) { group in
        for (i, url) in urls.enumerated() {
            group.addTask {
                let image = try await descargar(url)
                return (i, image)
            }
        }

        var resultados = Array(repeating: UIImage(), count: urls.count)
        for try await (i, imagen) in group {
            resultados[i] = imagen
        }
        return resultados
    }
}
```

**Cuándo usar:** número dinámico de operaciones del mismo tipo. `withThrowingTaskGroup` cancela todos al primer error.

### async let vs TaskGroup

| | `async let` | `TaskGroup` |
|---|---|---|
| **Número de tareas** | Fijo en compilación | Dinámico en runtime |
| **Tipos de resultado** | Pueden ser distintos | Todos iguales |
| **Cancelación** | Manual | Automática en throwing |

---

## 2.6 Sendable

### ¿Qué es Sendable?

`Sendable` marca tipos como seguros para pasar entre contextos de concurrencia. Swift 6 verifica esto en compilación — si pasas un tipo no-Sendable entre actores → error.

```swift
// ✅ Sendable automático
struct Punto: Sendable { var x: Double; var y: Double }  // struct con props Sendable
final class ID: Sendable { let valor: UUID = UUID() }     // final class con solo lets
actor MiActor { }                                          // actores siempre Sendable

// ❌ NO Sendable automático
class MutableCache { var datos: [String: Any] = [:] }    // clase mutable
```

### @unchecked Sendable

Para tipos que SÍ son thread-safe pero el compilador no puede verificarlo:

```swift
final class LegacyCache: @unchecked Sendable {
    private var data: [String: Any] = [:]
    private let lock = NSLock()

    func get(key: String) -> Any? {
        lock.lock(); defer { lock.unlock() }
        return data[key]
    }
}
```

**⚠️ Usar con cuidado.** Desactiva la verificación del compilador. Tú eres responsable.

---

## 2.7 AsyncSequence y AsyncStream

### AsyncSequence — secuencias asíncronas

```swift
// URLSession streaming (bytes llegan de a poco)
let (stream, _) = try await URLSession.shared.bytes(from: url)
for try await byte in stream {
    procesar(byte)  // un byte a la vez, sin cargar todo en memoria
}
```

**vs URLSession.data:** `.data(from:)` espera todo antes de continuar. `.bytes(from:)` procesa fragmento a fragmento.

### AsyncStream — crear tu propia fuente async

```swift
let actualizaciones = AsyncStream<Temperatura> { continuation in
    let sensor = TemperaturaSensor()
    sensor.onUpdate = { temp in continuation.yield(temp) }
    sensor.onFinish = { continuation.finish() }
    continuation.onTermination = { _ in sensor.detener() }  // limpieza
}

for await temp in actualizaciones {
    print("Temperatura: \(temp)°C")
}
```

### AsyncSequence vs Combine

| | `AsyncSequence` | `Combine` |
|---|---|---|
| **Paradigma** | async/await (Swift native) | Reactive (Rx-style) |
| **Operadores** | Básicos | Muy ricos (combineLatest, etc.) |
| **Curva aprendizaje** | Baja | Alta |
| **Disponibilidad** | iOS 15+ | iOS 13+ |
| **Cuándo** | Streams simples, secuenciales | Múltiples streams combinados |

---

# Módulo 03 · Protocolos y Generics

## 3.1 Protocolos

### ¿Qué es un protocolo?

Un protocolo define un **contrato** — qué métodos y propiedades debe tener un tipo, sin decir cómo implementarlos.

```swift
protocol Volador {
    var velocidadMaxima: Double { get }
    func despegar()
    func aterrizar()
}

struct Avion: Volador {
    var velocidadMaxima: Double { 900 }
    func despegar() { print("Despegando...") }
    func aterrizar() { print("Aterrizando...") }
}
```

### Default implementations

```swift
extension Volador {
    func descripcion() -> String {
        "Vehículo volador a \(velocidadMaxima) km/h"
    }
}
// Los conformantes obtienen descripcion() gratis, pero pueden sobreescribirla
```

### Protocol Composition

```swift
func entrenamiento(atleta: Volador & Nadador) {
    atleta.despegar()
    atleta.nadar()
}
```

### Protocol Witness Table — el costo oculto

Cuando usas `any Volador`, Swift crea una tabla de punteros a implementaciones (PWT). Tiene overhead de boxing y dispatch dinámico vs generics estáticos.

---

## 3.2 Associated Types (PAT)

```swift
protocol Contenedor {
    associatedtype Elemento
    mutating func añadir(_ item: Elemento)
    func obtener(en indice: Int) -> Elemento
    var count: Int { get }
}

struct Pila<T>: Contenedor {
    private var items: [T] = []
    mutating func añadir(_ item: T) { items.append(item) }
    func obtener(en i: Int) -> T { items[i] }
    var count: Int { items.count }
}
```

### PAT no puede usarse directamente como tipo existencial

```swift
// ❌ ERROR
// func procesar(c: any Contenedor) { }

// ✅ CORRECTO — constraint genérico
func procesar<C: Contenedor>(c: C) where C.Elemento == String { }

// ✅ O con 'some'
func procesar(c: some Contenedor) { }
```

### Type Erasure — AnyX pattern

```swift
struct AnyContenedor<Item>: Contenedor {
    private let _añadir: (Item) -> Void
    private let _obtener: (Int) -> Item
    private let _count: () -> Int

    init<C: Contenedor>(_ contenedor: C) where C.Elemento == Item {
        var c = contenedor
        _añadir = { c.añadir($0) }
        _obtener = { c.obtener(en: $0) }
        _count = { c.count }
    }

    mutating func añadir(_ item: Item) { _añadir(item) }
    func obtener(en i: Int) -> Item { _obtener(i) }
    var count: Int { _count() }
}

// Array heterogéneo de contenedores:
var contenedores: [AnyContenedor<String>] = [AnyContenedor(Pila<String>())]
```

### Primary Associated Types (Swift 5.7+)

```swift
protocol Cola<Elemento> {
    associatedtype Elemento
    mutating func encolar(_ item: Elemento)
}

func procesar(c: some Cola<String>) { }
func guardar(c: any Cola<String>) { }
```

---

## 3.3 some vs any

### La distinción más importante de Swift moderno

```swift
any Protocolo  // existential: tipo dinámico en runtime (caja)
some Protocolo // opaque: tipo fijo en compilación (sin caja)
```

### `any` — Existencial

```swift
var animales: [any Animal] = [Perro(), Gato()]  // heterogéneo ✅
func procesar(_ a: any Animal) { a.sonido() }   // dispatch dinámico
```

**Costo:** boxing posible en heap, dispatch por Protocol Witness Table.
**Cuándo usar:** arrays heterogéneos, parámetros flexibles, colecciones mixtas.

### `some` — Opaque Type

```swift
var body: some View { Text("Hola") }  // siempre devuelve Text (fijo)
// Dispatch estático — cero overhead
```

**Cuándo usar:** return types donde el caller no necesita saber el tipo exacto, body en SwiftUI, performance crítica.

### Diferencias clave

```swift
// some — un solo tipo concreto (fijo)
// ❌ var animales: [some Animal] = [Perro(), Gato()]  // NO — tipos distintos

// any — tipos distintos OK
var animales: [any Animal] = [Perro(), Gato()]  // ✅
```

### Migración: Swift 5.6 → 5.7+

```swift
// Swift 5.6: 'any' implícito (silencioso)
var a: Animal = Perro()

// Swift 5.7+: 'any' obligatorio (warning → error en Swift 6)
var a: any Animal = Perro()
```

---

## 3.4 Generics

### Función genérica

```swift
func maximo<T: Comparable>(_ a: T, _ b: T) -> T { a > b ? a : b }

maximo(3, 5)      // Int
maximo("a", "z")  // String
```

### Monomorphization — por qué son rápidos

El compilador genera una versión especializada para cada tipo usado:
```
maximo<Int>    → código específico para Int (dispatch estático)
maximo<String> → código específico para String
```
Más rápido que `any` (no hay boxing ni dispatch dinámico).

### where clauses y conditional conformance

```swift
// Constraint múltiple
func comparar<T: Comparable & Hashable>(_ a: T, _ b: T) -> Bool { a == b }

// Extension condicional
extension Array where Element: Numeric {
    func suma() -> Element { reduce(0, +) }
}

// Conditional conformance
extension Array: Equatable where Element: Equatable { }
```

---

## 3.5 Property Wrappers

```swift
@propertyWrapper
struct UserDefault<T> {
    let key: String
    let defaultValue: T

    var wrappedValue: T {  // OBLIGATORIO
        get { UserDefaults.standard.object(forKey: key) as? T ?? defaultValue }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

struct Preferencias {
    @UserDefault(key: "tema", defaultValue: "claro") var tema: String
}
// El compilador expande esto — 'tema' lee/escribe UserDefaults automáticamente
```

### projectedValue — el símbolo $

```swift
@propertyWrapper
struct Validated<T> {
    private var value: T
    var wrappedValue: T {
        get { value }
        set { value = newValue }
    }
    var projectedValue: Bool { validar(value) }  // accesible con $campo
}

var form = Formulario()
form.$email  // Bool — accede al projectedValue
```

### Cómo funciona @State por dentro

`@State` es un property wrapper que:
1. Almacena el valor **fuera** de la struct (en el runtime de SwiftUI)
2. Usa `nonmutating set` — puede modificar estado sin mutar `self`
3. `projectedValue` devuelve un `Binding<T>` (el `$`)

---

## 3.6 Result Builders

```swift
@resultBuilder
struct HTMLBuilder {
    static func buildBlock(_ components: String...) -> String {  // OBLIGATORIO
        components.joined(separator: "\n")
    }
    static func buildOptional(_ c: String?) -> String { c ?? "" }         // if sin else
    static func buildEither(first: String) -> String { first }            // if/else
    static func buildEither(second: String) -> String { second }
    static func buildArray(_ components: [String]) -> String {             // for loop
        components.joined(separator: "\n")
    }
}

@HTMLBuilder
func pagina(mostrarBoton: Bool) -> String {
    "<h1>Hola</h1>"
    if mostrarBoton { "<button>Click</button>" }
    for i in 1...3 { "<p>Párrafo \(i)</p>" }
}
```

**ViewBuilder** es un `@resultBuilder` de SwiftUI que combina views en `TupleView`, preservando tipos exactos para el motor de diff.

---

## 3.7 Macros

### Freestanding vs Attached

```swift
// FREESTANDING — empiezan con #
#Preview { MiVista() }
#warning("TODO: arreglar esto")

// ATTACHED — empiezan con @, se adjuntan a una declaración
@Observable class ViewModel { }
@Model final class Producto { }
```

### @Observable vs ObservableObject

```swift
// ❌ ANTES — ObservableObject (coarse-grained)
class ViewModel: ObservableObject {
    @Published var items: [Item] = []
    @Published var isLoading = false
}
struct MiVista: View {
    @StateObject private var vm = ViewModel()
    // Re-renderiza cuando CUALQUIER @Published cambia
}

// ✅ AHORA — @Observable (fine-grained, iOS 17+)
@Observable
class ViewModel {
    var items: [Item] = []
    var isLoading = false
    @ObservationIgnored var cache: [String] = []  // no tracked
}
struct MiVista: View {
    @State private var vm = ViewModel()
    // Re-renderiza SOLO si la propiedad que esta vista lee cambió
}
```

**Expansión de @Observable:** añade `access(keyPath:)` en getters y `withMutation(keyPath:)` en setters — tracking por propiedad individual.

| | `ObservableObject` | `@Observable` |
|---|---|---|
| **Granularidad** | Cualquier @Published | Por propiedad leída |
| **En Views** | `@StateObject`/`@ObservedObject` | `@State`/`let` |
| **Bindings** | `$prop` en @ObservedObject | `@Bindable` + `$prop` |
| **Disponibilidad** | iOS 13+ | iOS 17+ |

---

# Módulo 04 · SwiftUI Avanzado

## 4.1 Identidad de Vistas

### Identidad estructural

SwiftUI usa la **posición en el árbol de vistas** para identificar cada vista. Mismo tipo + misma posición = misma vista (solo actualiza).

```swift
// PROBLEMA: condicional cambia el tipo en la misma posición
var body: some View {
    if condicion {
        Text("A").foregroundStyle(.red)
    } else {
        Text("A").foregroundStyle(.blue)
    }
    // SwiftUI ve esto como: ConditionalContent<Text, Text>
    // Si condicion cambia → destruye y recrea → pierde animación
}
```

### .id() — identidad explícita

```swift
// Fuerza destruir y recrear la vista → resetea @State interno
TextField("Buscar", text: $texto)
    .id(sesionID)  // cuando sesionID cambia, el TextField se recrea
```

### ForEach e identidad estable

```swift
// ❌ Índices como identidad → animaciones rotas al reordenar
ForEach(Array(items.enumerated()), id: \.offset) { i, item in ... }

// ✅ IDs estables → animaciones correctas
ForEach(items) { item in ... }  // item conforma Identifiable
```

### AnyView destruye identidad — evitar siempre

```swift
// ❌ AnyView borra tipo → SwiftUI destruye y recrea siempre
func vista(condicion: Bool) -> some View {
    if condicion { return AnyView(Text("Sí")) }
    else { return AnyView(Image("no")) }
}

// ✅ @ViewBuilder preserva tipos → diff correcto
@ViewBuilder
func vista(condicion: Bool) -> some View {
    if condicion { Text("Sí") }
    else { Image("no") }
}
```

---

## 4.2 @State, @Binding, @Environment, @Bindable

### @State — dueño del estado

```swift
struct Contador: View {
    @State private var valor = 0  // SwiftUI es dueño, SIEMPRE private

    var body: some View {
        Button("Tap: \(valor)") { valor += 1 }
    }
}
```

### @Binding — referencia sin ownership

```swift
struct Toggle: View {
    @Binding var activo: Bool  // referencia al @State del padre

    var body: some View {
        Button(activo ? "ON" : "OFF") { activo.toggle() }
    }
}

struct Padre: View {
    @State private var activo = false
    var body: some View { Toggle(activo: $activo) }  // $ pasa Binding
}
```

### @Environment — sistema + DI

```swift
struct MiVista: View {
    // Valores del sistema:
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dismiss) var dismiss

    // Inyección de dependencias custom:
    @Environment(AppModel.self) var appModel
}

// Inyectar:
ContentView().environment(AppModel())
```

### @Bindable — bindings desde @Observable

```swift
@Observable class Formulario { var nombre = "" }

struct FormularioView: View {
    @Bindable var formulario: Formulario  // no dueña, pero puede crear $bindings

    var body: some View {
        TextField("Nombre", text: $formulario.nombre)
    }
}
```

---

## 4.3 Layout en SwiftUI

### El protocolo de layout: 3 pasos

1. El padre **ofrece** un tamaño al hijo
2. El hijo **decide** su tamaño (el hijo manda)
3. El padre **posiciona** al hijo

### ViewThatFits

```swift
ViewThatFits {
    HStack { boton1; boton2; boton3 }  // intenta primero
    VStack { boton1; boton2; boton3 }  // si no cabe, usa esto
}
```

### containerRelativeFrame — el nuevo GeometryReader

```swift
// Tamaño relativo sin GeometryReader:
Rectangle()
    .containerRelativeFrame(.horizontal, count: 3, span: 1, spacing: 8)
    // → 1/3 del ancho del contenedor

// GeometryReader SIEMPRE expande — limitar:
GeometryReader { proxy in
    Circle().frame(width: proxy.size.width * 0.8)
}
.frame(height: 200)  // sin esto, ocuparía todo el alto disponible
```

---

## 4.4 Navegación

### NavigationStack (iOS 16+)

```swift
struct AppRoot: View {
    @State private var path: [Destino] = []

    var body: some View {
        NavigationStack(path: $path) {
            ListaView()
                .navigationDestination(for: Destino.self) { destino in
                    switch destino {
                    case .detalle(let id): DetalleView(id: id)
                    case .settings: SettingsView()
                    }
                }
        }
    }
}

enum Destino: Hashable {
    case detalle(id: UUID)
    case settings
}
```

### Navegación programática

```swift
path.append(.detalle(id: item.id))  // push
path.removeLast()                    // pop uno
path = []                            // pop al root
path = [.detalle(id: targetID)]     // deep link
```

### Migración NavigationView → NavigationStack

```swift
// ❌ ANTES — deprecated en iOS 16
NavigationView {
    ContentView()
}

// ✅ AHORA
NavigationStack {
    ContentView()
}
```

---

## 4.5 Performance en SwiftUI

### Cuándo re-evalúa SwiftUI el body

1. `@State` de la vista cambió
2. Un `@Observable` que la vista lee cambió
3. El binding recibido cambió
4. Un `@Environment` que lee cambió
5. El padre se re-evaluó con nuevos valores

**Re-evaluar ≠ redibujar.** SwiftUI compara el resultado con el anterior.

### .task() vs onAppear()

```swift
// onAppear — el Task continúa si la vista desaparece
.onAppear { Task { await cargar() } }

// .task() — se cancela automáticamente cuando la vista desaparece ✅
.task { await cargar() }

// .task(id:) — cancela y reinicia cuando id cambia (debounce)
.task(id: queryActual) { await buscar(queryActual) }
```

### List vs LazyVStack vs VStack

| | `List` | `LazyVStack` | `VStack` |
|---|---|---|---|
| **Rendering** | Lazy | Lazy | Eager (todos a la vez) |
| **Para qué** | Datos tabulares, CRUD | Custom layouts lazy | Pocos elementos |

---

## 4.6 ViewModifiers y Componentes Custom

### ViewModifier

```swift
struct CartaModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding()
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

extension View {
    func estiloCarta() -> some View { modifier(CartaModifier()) }
}
```

### ButtonStyle

```swift
struct BotonPrimario: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 20).padding(.vertical, 12)
            .background(configuration.isPressed ? .blue.opacity(0.7) : .blue)
            .foregroundStyle(.white)
            .clipShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.2), value: configuration.isPressed)
    }
}
```

### @ViewBuilder containers

```swift
struct Tarjeta<Contenido: View>: View {
    let titulo: String
    @ViewBuilder let contenido: () -> Contenido

    var body: some View {
        VStack(alignment: .leading) {
            Text(titulo).font(.headline)
            Divider()
            contenido()
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// Uso natural:
Tarjeta(titulo: "Resumen") {
    Text("Elemento 1")
    Text("Elemento 2")
    Button("Acción") { }
}
```

---

# Módulo 05 · SwiftData

## 5.1 @Model — Definir Modelos

### ¿Qué es SwiftData?

Framework de persistencia moderno de Apple (iOS 17+). Reemplaza CoreData con API Swift-native usando macros. **Debajo, usa el mismo SQLite que CoreData.**

### @Model

```swift
@Model
final class Articulo {  // DEBE ser clase (reference semantics para el ORM)
    var titulo: String
    var contenido: String
    var fechaCreacion: Date

    init(titulo: String, contenido: String) {
        self.titulo = titulo
        self.contenido = contenido
        self.fechaCreacion = Date()
    }
}
```

### @Attribute

```swift
@Model final class Producto {
    @Attribute(.unique) var codigo: String           // unicidad en DB
    @Attribute(.externalStorage) var imagen: Data?   // fuera del SQLite principal
    @Attribute(.spotlight) var nombre: String        // indexado en Spotlight
    @Transient var cacheLocal: String = ""           // NO persiste
}
```

### @Relationship

```swift
@Model final class Autor {
    var nombre: String
    @Relationship(deleteRule: .cascade, inverse: \Articulo.autor)
    var articulos: [Articulo] = []
}

@Model final class Articulo {
    var titulo: String
    var autor: Autor?
}
```

**Delete rules:**
- `.cascade` — borrar padre borra todos los hijos
- `.nullify` — pone referencia en nil al borrar el padre
- `.deny` — no permite borrar si hay hijos

---

## 5.2 ModelContainer y ModelContext

### ModelContainer — raíz (una vez en la app)

```swift
@main struct MiApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
            .modelContainer(for: [Articulo.self, Autor.self])
    }
}
```

### ModelContext — CRUD

```swift
struct MiVista: View {
    @Environment(\.modelContext) private var context

    func crear() {
        let a = Articulo(titulo: "Nuevo")
        context.insert(a)  // autosave guardará
    }

    func borrar(_ a: Articulo) { context.delete(a) }
}
```

### Background import

```swift
func importar(container: ModelContainer, textos: [String]) async throws {
    try await Task.detached { [container] in
        let bgContext = ModelContext(container)  // nuevo contexto aquí
        for texto in textos { bgContext.insert(Articulo(titulo: texto)) }
        try bgContext.save()  // merge automático al mainContext
    }.value
}
```

**Regla crítica:** `ModelContext` NO es `Sendable`. Créalo en el mismo contexto de concurrencia.

---

## 5.3 @Query y FetchDescriptor

### @Query — para SwiftUI (live observation)

```swift
struct ListaArticulos: View {
    @Query(
        filter: #Predicate<Articulo> { $0.publicado == true },
        sort: \.fechaCreacion,
        order: .reverse
    ) private var articulos: [Articulo]

    var body: some View { List(articulos) { Text($0.titulo) } }
}
```

**@Query es "vivo":** cuando la DB cambia, la vista se re-renderiza.

### @Query dinámico

```swift
struct BusquedaView: View {
    let categoria: String
    @Query private var articulos: [Articulo]

    init(categoria: String) {
        self.categoria = categoria
        _articulos = Query(
            filter: #Predicate<Articulo> { $0.categoria == categoria },
            sort: \.titulo
        )
    }
    var body: some View { List(articulos) { Text($0.titulo) } }
}
```

### FetchDescriptor — para código no-UI

```swift
func buscar(texto: String, context: ModelContext) throws -> [Articulo] {
    var descriptor = FetchDescriptor<Articulo>(
        predicate: #Predicate { $0.titulo.localizedStandardContains(texto) },
        sortBy: [SortDescriptor(\.fechaCreacion, order: .reverse)]
    )
    descriptor.fetchLimit = 20
    return try context.fetch(descriptor)
}
```

### #Predicate — type-safe vs NSPredicate

```swift
// ❌ ANTES — NSPredicate: error en RUNTIME
NSPredicate(format: "preciooo > %d", 100)  // typo → crash

// ✅ AHORA — #Predicate: error en COMPILACIÓN
#Predicate<Articulo> { $0.preciooo > 100 }   // ← no compila
#Predicate<Articulo> { $0.precio > 100 }     // ← compila ✅
```

### fetchCount — eficiencia

```swift
// SELECT COUNT(*) — no carga objetos en memoria
let total = try context.fetchCount(FetchDescriptor<Articulo>())
```

---

## 5.4 Migraciones

### Tipos de migración

| Operación | Tipo |
|---|---|
| Añadir propiedad con valor por defecto | Ligera ✅ |
| Añadir nuevo modelo | Ligera ✅ |
| Añadir relación opcional | Ligera ✅ |
| Renombrar propiedad | **Pesada** ⚠️ |
| Cambiar tipo de propiedad | **Pesada** ⚠️ |
| Dividir modelo en dos | **Pesada** ⚠️ |

### VersionedSchema + SchemaMigrationPlan

```swift
enum EsquemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Articulo.self] }

    @Model final class Articulo {
        var titulo: String; var contenido: String
        init(titulo: String, contenido: String) {
            self.titulo = titulo; self.contenido = contenido
        }
    }
}

enum EsquemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Articulo.self] }

    @Model final class Articulo {
        var titulo: String
        var cuerpo: String   // antes: contenido
        var autor: String    // nueva
        init(titulo: String, cuerpo: String, autor: String = "") {
            self.titulo = titulo; self.cuerpo = cuerpo; self.autor = autor
        }
    }
}

enum ArticuloMigrationPlan: SchemaMigrationPlan {
    static var currentSchema: any VersionedSchema.Type { EsquemaV2.self }
    static var stages: [MigrationStage] { [migracionV1aV2] }

    static let migracionV1aV2 = MigrationStage.custom(
        fromVersion: EsquemaV1.self,
        toVersion: EsquemaV2.self,
        willMigrate: nil,
        didMigrate: { context in
            let articulos = try context.fetch(FetchDescriptor<EsquemaV2.Articulo>())
            for a in articulos where a.autor.isEmpty { a.autor = "Desconocido" }
            try context.save()
        }
    )
}

// Usar en el container:
try ModelContainer(for: EsquemaV2.Articulo.self, migrationPlan: ArticuloMigrationPlan.self)
```

---

## 5.5 SwiftData vs CoreData

### El mismo SQLite

Dos APIs sobre el mismo motor. Puedes tener ambos en la misma app apuntando al mismo archivo (interop durante migración gradual).

### Comparativa

| Característica | SwiftData | CoreData |
|---|---|---|
| Esquema | @Model (Swift code) | .xcdatamodeld (XML) |
| Type safety | ✅ #Predicate (compilación) | ⚠️ NSPredicate (runtime) |
| Concurrencia | ✅ async/await nativo | ⚠️ perform/performAndWait |
| iOS mínimo | **iOS 17+** | iOS 3+ |
| Batch operations | ⚠️ Limitado | ✅ NSBatchInsertRequest |
| Performance tuning | ⚠️ Menos control | ✅ Máximo control |

### Decisión rápida

**Usa SwiftData cuando:** proyecto nuevo iOS 17+, equipo Swift-first, integración SwiftUI prioritaria.

**Mantén CoreData cuando:** iOS < 17, importaciones batch 50k+ registros frecuentes, modelos legacy muy complejos, equipo con expertise CoreData.

### Estrategia de migración gradual

1. **Big Bang:** todo a la vez. Solo apps pequeñas.
2. **Módulo a módulo:** SwiftData con mismo SQLite, migrar feature por feature. Validar en producción antes de seguir.
3. **Solo features nuevas:** legacy en CoreData, nuevas en SwiftData.

---

# Tabla de Migraciones Swift 5 → 6.2

## Concurrencia

| Antes (Swift 5, GCD) | Ahora (Swift 6.2, async/await) |
|---|---|
| `DispatchQueue.main.async { }` | `await MainActor.run { }` o `@MainActor` |
| `DispatchQueue.global().async { }` | `Task.detached { }` o `Task { }` |
| Completion handlers `@escaping` | `async throws` |
| `DispatchGroup` | `async let` o `TaskGroup` |
| `DispatchSemaphore` | `async/await` o `actor` |
| `Thread.sleep` | `try await Task.sleep(for: .seconds(1))` |

## Datos y Modelos

| Antes | Ahora |
|---|---|
| `ObservableObject` + `@Published` | `@Observable` (iOS 17+) |
| `@StateObject` / `@ObservedObject` | `@State` / `let` (con @Observable) |
| `NSPredicate(format:)` | `#Predicate { }` |
| `NSFetchRequest` + `NSSortDescriptor` | `FetchDescriptor` + `SortDescriptor` |
| `NSPersistentContainer` | `ModelContainer` |
| `NSManagedObjectContext` | `ModelContext` |

## SwiftUI Navegación

| Antes | Ahora |
|---|---|
| `NavigationView` (deprecated iOS 16) | `NavigationStack` |
| `NavigationLink(destination:)` | `NavigationLink(value:)` + `.navigationDestination(for:)` |
| `isPresented` binding manual | `@Environment(\.dismiss)` |

## Tipos y Protocolos

| Antes | Ahora |
|---|---|
| `Protocol` como tipo (implicit existential) | `any Protocol` (explícito, obligatorio Swift 6) |
| Type erasure manual (AnyX) | `any Protocol<Assoc>` con primary assoc types |
| `JSONSerialization` | `Codable` + `JSONDecoder/JSONEncoder` |
| `NSAttributedString` | `AttributedString` |
| `print()` para logging | `Logger` del framework `os` |

## Strict Concurrency (Swift 6)

| Warning en Swift 5 (→ Error en Swift 6) | Solución |
|---|---|
| Enviar tipo no-Sendable entre actores | Conformar a `Sendable` |
| Acceder a estado mutable desde Task.detached | Usar `actor` o `@MainActor` |
| Capturar `self` mutable en @Sendable closure | `[weak self]` o hacer la clase un actor |
| Tipo ObjC no marcado como Sendable | `@preconcurrency import` o `@unchecked Sendable` |

---

## Preguntas de Entrevista Senior

### Módulo 00 — iOS Foundations

**¿Cuántos stacks tiene una app con 4 threads?**
4, uno por thread. Son privados e inaccesibles entre sí — por eso el stack no necesita sincronización.

**¿Por qué la UI solo puede tocarse desde el main thread?**
UIKit/SwiftUI no son thread-safe. Accesos concurrentes causarían condiciones de carrera en las estructuras de rendering.

**¿Qué diferencia hay entre blocking y suspension?**
Blocking deja el thread inútil esperando. Suspension libera el thread para otras tareas; la tarea se reanuda cuando el dato está disponible.

**¿Cuál es el problema de GCD para código concurrente masivo?**
Thread explosion: GCD puede crear cientos de threads para tareas I/O-bound. El cooperative thread pool de Swift usa solo N threads (N = cores), evitando este problema.

### Módulo 01 — Type System

**¿Dónde vive un struct en memoria?**
Generalmente en el stack. Puede ir al heap si es capturado por un closure, está en una clase, o es demasiado grande para el stack.

**¿Cuándo usas weak vs unowned?**
`weak` cuando el ciclo de vida del referenciado es incierto (puede morir antes que tú). `unowned` solo cuando SABES con certeza que vive más tiempo.

**¿Qué es COW y qué tipos lo usan?**
Copy-on-Write: la copia ocurre solo al mutar, no al asignar. Array, Dictionary, Set, String, Data lo usan.

**¿Por qué un struct no puede tener retain cycles?**
Los structs tienen semántica de valor — cada asignación es una copia. No hay referencias compartidas, por lo que es imposible que dos structs se referencien mutuamente.

### Módulo 02 — Concurrencia

**¿Cuántos threads usa el cooperative thread pool?**
Igual al número de CPU cores (típicamente 6 en iPhone moderno).

**¿Qué diferencia hay entre Task.init y Task.detached?**
`Task.init` hereda el actor y prioridad del contexto padre. `Task.detached` no hereda nada — corre sin contexto de actor.

**¿Qué es actor reentrancy?**
Un actor puede reanudar después de un `await` con estado diferente porque otras tareas corrieron mientras esperaba. Bug clásico: tomar decisiones basadas en estado anterior al `await`.

**¿Por qué Swift 6 convierte warnings de concurrencia en errores?**
Para forzar código thread-safe en compilación. Los data races en Swift 5 eran silenciosos y causaban crashes en producción difíciles de reproducir.

**¿Cuándo async let vs TaskGroup?**
`async let` para número fijo de tareas paralelas (posiblemente de distintos tipos). `TaskGroup` para número dinámico de tareas del mismo tipo.

### Módulo 03 — Protocolos y Generics

**¿Qué es un protocol witness table?**
Una tabla de punteros a implementaciones de métodos que se crea para cada conformante de un protocolo. Permite dispatch dinámico con `any Protocol`.

**¿Cuándo any Protocol vs some Protocol?**
`any` cuando necesitas heterogeneidad en runtime (arrays mixtos, parámetros flexibles). `some` cuando el tipo es fijo pero quieres ocultar los detalles (SwiftUI body, return types).

**¿Qué problema resuelven los generics que los protocolos solos no resuelven?**
Dispatch estático con cero overhead. Monomorphization genera código especializado por tipo. `any Protocol` tiene overhead de boxing y dispatch dinámico.

**¿Cómo implementarías type erasure sin AnyView?**
Con una struct genérica que capture las implementaciones del protocolo en closures, usando el patrón AnyX.

### Módulo 04 — SwiftUI

**¿Cuándo se recrea una View vs cuándo se actualiza?**
Se recrea (destruye y crea) cuando cambia su identidad (`.id()` diferente o posición en árbol). Se actualiza cuando el estado cambia pero la identidad es la misma.

**¿Por qué AnyView perjudica el rendimiento?**
Borra el tipo concreto → SwiftUI no puede hacer diff entre vistas del mismo tipo → destruye y recrea en lugar de actualizar.

**¿Cómo evitarías renders innecesarios en una lista de 10.000 elementos?**
`List` (rendering lazy), IDs estables en `ForEach`, vistas conformando `Equatable`, `@Observable` con tracking fino de propiedades (solo re-renderiza la vista que lee la propiedad que cambió).

**¿Qué diferencia hay entre @State y @Observable?**
`@State` es para valores simples que pertenecen a UNA vista. `@Observable` es para modelos que pueden ser compartidos entre múltiples vistas, con tracking fine-grained por propiedad.

### Módulo 05 — SwiftData

**¿Qué hace @Model debajo?**
Es una macro que añade conformance a `PersistentModel`, genera un `PersistentIdentifier`, e intercepta accesos a propiedades para change tracking.

**¿Cuándo migración ligera vs pesada?**
Ligera: añadir propiedad con default, añadir modelo, añadir relación opcional. Pesada: renombrar, cambiar tipo, dividir modelo.

**¿Cuándo usarías CoreData sobre SwiftData en 2026?**
iOS < 17, importaciones batch masivas con NSBatchInsertRequest, modelos legacy muy complejos con tuning específico, o app con 80+ entidades CoreData bien testeadas donde el riesgo de migración supera el beneficio.

**¿Cuál es la diferencia entre @Query y FetchDescriptor?**
`@Query` es para SwiftUI: observa cambios en tiempo real y re-renderiza automáticamente. Solo funciona en Views. `FetchDescriptor` es imperativo: para repositorios, background tasks, y tests. No observa cambios.

---

# Módulo 06 · Combine

## ¿Qué es?
Combine es el framework reactivo de Apple. Modela operaciones asíncronas y flujos de valores como una **pipeline declarativa**: un Publisher emite valores, los Operators los transforman, y un Subscriber los consume.

```
Publisher → Operator → Operator → Subscriber
Just(5)   →  map(*2) →  filter  →  sink { print($0) }
```

## Conceptos clave

### Publisher
Protocolo que define cómo se emiten valores. Dos tipos asociados:
- `Output` — el tipo de los valores emitidos
- `Failure` — el tipo del error (`Never` si no puede fallar)

| Publisher | Para qué |
|-----------|---------|
| `Just(value)` | Un único valor, sin error |
| `Empty()` | Completa sin emitir nada |
| `Fail(error:)` | Falla inmediatamente |
| `Future { promise in }` | Una operación async (se ejecuta al crear, antes de subscribe) |
| `Deferred { Future {...} }` | Future lazy — se ejecuta solo cuando hay subscriber |
| `PassthroughSubject<T, E>` | Enviar eventos manualmente, sin valor inicial |
| `CurrentValueSubject<T, E>` | Como PassthroughSubject pero con valor inicial legible |
| `Timer.publish(every:on:in:)` | Valores periódicos |
| `URLSession.shared.dataTaskPublisher(for:)` | Respuesta HTTP como Publisher |

### Subscriber y AnyCancellable

```swift
var cancellables = Set<AnyCancellable>()  // almacena las suscripciones activas

publisher
    .sink(
        receiveCompletion: { completion in
            switch completion {
            case .finished: break
            case .failure(let error): print(error)
            }
        },
        receiveValue: { value in print(value) }
    )
    .store(in: &cancellables)  // sin esto, el subscriber se destruye inmediatamente
```

Cuando el `AnyCancellable` se destruye (sale de scope o se elimina del Set), cancela la suscripción automáticamente.

### Operators esenciales

**Transformación:**
```swift
// map — transforma el valor
publisher.map { $0 * 2 }

// compactMap — elimina nils
publisher.compactMap { Int($0) }  // String → Int?, descarta los nil

// tryMap — puede lanzar error
publisher.tryMap { data in
    try JSONDecoder().decode(User.self, from: data)
}

// flatMap — transforma cada valor en un nuevo Publisher (todos activos a la vez)
publisher.flatMap { userID in
    fetchUser(id: userID)  // devuelve un Publisher<User, Error>
}
```

**Filtrado:**
```swift
publisher.filter { $0 > 0 }
publisher.removeDuplicates()          // no emite si el valor es igual al anterior
publisher.removeDuplicates(by: { $0.id == $1.id })
publisher.debounce(for: .seconds(0.3), scheduler: RunLoop.main)  // espera silencio de 300ms
publisher.throttle(for: .seconds(1), scheduler: RunLoop.main, latest: true) // máximo 1 por segundo
```

**Combinación:**
```swift
// combineLatest — emite cuando CUALQUIERA de los dos cambia (con el último valor del otro)
Publishers.CombineLatest(pub1, pub2)
    .map { a, b in "\(a) \(b)" }

// zip — emite pares: espera a que AMBOS hayan emitido
Publishers.Zip(pub1, pub2)

// merge — combina publishers del mismo tipo como uno solo
Publishers.Merge(pub1, pub2)

// switchToLatest — cuando llega un nuevo Publisher, cancela el anterior
searchText
    .map { text in fetchResults(for: text) }
    .switchToLatest()  // cancela la búsqueda anterior si el usuario sigue escribiendo
```

**Errores:**
```swift
publisher
    .catch { error in Just("valor de fallback") }       // sustituye el error por un Publisher
    .replaceError(with: "fallback")                      // versión simplificada
    .retry(3)                                            // reintenta hasta 3 veces si falla
```

### Subjects: PassthroughSubject vs CurrentValueSubject

```swift
// PassthroughSubject — solo recibe valores futuros
let subject = PassthroughSubject<String, Never>()
subject.send("hola")   // los subscribers existentes lo reciben
// un nuevo subscriber NO recibe "hola" — ya pasó

// CurrentValueSubject — tiene un valor actual, los nuevos subscribers lo reciben
let subject2 = CurrentValueSubject<Int, Never>(0)
subject2.value   // 0 — legible en cualquier momento
subject2.send(1)
// un nuevo subscriber recibe 1 inmediatamente

// Completar un Subject
subject.send(completion: .finished)
subject2.send(completion: .failure(MyError.reason))
```

**Patrón recomendado:** exponer el Subject como `AnyPublisher` para que otros no puedan hacer `.send()`:
```swift
private let _items = CurrentValueSubject<[Item], Never>([])
var items: AnyPublisher<[Item], Never> { _items.eraseToAnyPublisher() }
```

### AnyPublisher — type erasure

Ocultar el tipo concreto del publisher (útil en protocolos y APIs públicas):
```swift
func fetchUser(id: UUID) -> AnyPublisher<User, NetworkError> {
    URLSession.shared.dataTaskPublisher(for: url)
        .map(\.data)
        .decode(type: User.self, decoder: JSONDecoder())
        .mapError { NetworkError.from($0) }
        .eraseToAnyPublisher()  // ← borra el tipo concreto
}
```

## Combine vs async/await — cuándo usar cada uno

| Situación | Usa |
|-----------|-----|
| Operación secuencial simple | `async/await` |
| Flujo de un solo valor (fetch, guardado) | `async/await` |
| Combinar múltiples streams en tiempo real | Combine (`combineLatest`) |
| Búsqueda con debounce + cancelación | Combine (`debounce` + `switchToLatest`) |
| TextField → resultados en tiempo real | Combine |
| Múltiples publicadores que se combinan | Combine |
| Código nuevo sin Combine legacy | `async/await` |

### Puentes entre ambos mundos

```swift
// Combine → async/await
let value = try await publisher.values.first(where: { $0 != nil })

// async/await → Combine
func asyncWork() -> AnyPublisher<Result, Error> {
    Future { promise in
        Task {
            do {
                let result = try await someAsyncFunction()
                promise(.success(result))
            } catch {
                promise(.failure(error))
            }
        }
    }.eraseToAnyPublisher()
}
```

## Cuándo NO usar Combine
- En código nuevo donde async/await es suficiente: innecesariamente complejo
- Para operaciones de un solo disparo: usa `async throws` directamente
- En Swift 6 con strict concurrency: Combine tiene fricción con actores

## Preguntas de entrevista

**¿Qué es AnyCancellable y por qué es importante?**
Es el token de la suscripción. Cuando se destruye, cancela el pipeline automáticamente. Sin almacenarlo, la suscripción se cancela inmediatamente (memory management reactivo).

**¿Cuándo switchToLatest vs flatMap?**
`flatMap` mantiene todos los publishers activos en paralelo. `switchToLatest` cancela el anterior cuando llega uno nuevo. Para búsquedas: `switchToLatest` (no quieres resultados viejos). Para descargas paralelas: `flatMap`.

**¿Por qué Future es eager y Deferred es lazy?**
`Future` ejecuta su closure al crearse, antes de que haya subscriber. `Deferred { Future {...} }` espera al primer subscriber. Para operaciones costosas (red, disco): usa `Deferred`.

**¿Qué diferencia hay entre debounce y throttle?**
`debounce`: espera X tiempo de silencio antes de emitir (ideal para búsquedas — emite cuando el usuario deja de escribir). `throttle`: emite máximo 1 valor cada X tiempo, aunque sigan llegando (ideal para rate limiting).

**¿Cuándo CurrentValueSubject sobre @Published?**
`@Published` es syntactic sugar sobre `CurrentValueSubject` y solo funciona en clases `ObservableObject` (legacy). `CurrentValueSubject` funciona en cualquier contexto, te da más control, y puedes enviar completions de error. Con `@Observable` (iOS 17+), ya no necesitas ninguno.

---

# Módulo 07 · Networking

## ¿Qué es?
URLSession es el framework de Apple para comunicación en red. Desde iOS 15, tiene APIs async/await nativas que eliminan la necesidad de callbacks y GCD.

## URLSession con async/await

```swift
// Descarga de datos (respuesta de API)
let (data, response) = try await URLSession.shared.data(from: url)

// ⚠️ URLSession NO valida el status code automáticamente
guard let httpResponse = response as? HTTPURLResponse,
      (200..<300).contains(httpResponse.statusCode) else {
    throw NetworkError.invalidResponse
}

let user = try JSONDecoder().decode(User.self, from: data)
```

### Tipos de operación

```swift
// Datos (respuesta completa en memoria)
let (data, response) = try await URLSession.shared.data(from: url)
let (data2, _) = try await URLSession.shared.data(for: urlRequest)

// Descarga (archivo grande, va a disco directamente)
let (localURL, response) = try await URLSession.shared.download(from: url)

// Subida
let (data3, _) = try await URLSession.shared.upload(for: request, from: bodyData)
```

### Cancelación de Tasks

```swift
let task = Task {
    let (data, _) = try await URLSession.shared.data(from: url)
    return data
}

task.cancel()  // URLSession responde a la cancelación de Task automáticamente
// → lanza CancellationError
```

## Codable avanzado

### CodingKeys — cuando la API usa snake_case

```swift
struct User: Codable {
    let id: UUID
    let firstName: String   // la API devuelve "first_name"
    let lastName: String

    enum CodingKeys: String, CodingKey {
        case id
        case firstName = "first_name"
        case lastName  = "last_name"
    }
}

// Alternativa: decirle al decoder que convierta automáticamente
decoder.keyDecodingStrategy = .convertFromSnakeCase
encoder.keyEncodingStrategy = .convertToSnakeCase
```

### Fechas

```swift
// ISO 8601 ("2024-01-15T10:30:00Z")
decoder.dateDecodingStrategy = .iso8601

// Segundos desde epoch (Unix timestamp)
decoder.dateDecodingStrategy = .secondsSince1970

// Formato custom
let formatter = DateFormatter()
formatter.dateFormat = "yyyy-MM-dd"
decoder.dateDecodingStrategy = .formatted(formatter)
```

### init(from:) manual — cuando la estructura no encaja

```swift
struct Address: Codable {
    let street: String
    let city: String
    let postalCode: String?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        // Campo requerido
        street = try container.decode(String.self, forKey: .street)

        // Campo requerido pero con fallback
        city = try container.decode(String.self, forKey: .city)

        // Campo opcional
        postalCode = try container.decodeIfPresent(String.self, forKey: .postalCode)
    }
}
```

### Polimorfismo con discriminador de tipo

```swift
// La API devuelve: {"type": "circle", "radius": 5} o {"type": "rect", "width": 3, "height": 4}
struct Shape: Decodable {
    enum ShapeData {
        case circle(radius: Double)
        case rectangle(width: Double, height: Double)
    }
    let data: ShapeData

    enum CodingKeys: String, CodingKey { case type, radius, width, height }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type_ = try container.decode(String.self, forKey: .type)
        switch type_ {
        case "circle":
            data = .circle(radius: try container.decode(Double.self, forKey: .radius))
        case "rect":
            let w = try container.decode(Double.self, forKey: .width)
            let h = try container.decode(Double.self, forKey: .height)
            data = .rectangle(width: w, height: h)
        default:
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Unknown type: \(type_)")
        }
    }
}
```

## Manejo de errores de red

```swift
enum NetworkError: Error, LocalizedError {
    case invalidURL
    case invalidResponse         // status code fuera de 200-299
    case httpError(Int)          // status code específico
    case decodingError(Error)
    case noConnection
    case timeout

    var errorDescription: String? {
        switch self {
        case .httpError(let code): return "Error del servidor: \(code)"
        case .noConnection: return "Sin conexión a internet"
        default: return "Error de red"
        }
    }
}

// Mapeo de errores en el repositorio
func mapError(_ error: Error) -> NetworkError {
    switch error {
    case is URLError:
        let urlError = error as! URLError
        switch urlError.code {
        case .notConnectedToInternet: return .noConnection
        case .timedOut: return .timeout
        default: return .invalidResponse
        }
    case is DecodingError:
        return .decodingError(error)
    default:
        return .invalidResponse
    }
}
```

### Retry con backoff exponencial

```swift
func fetchWithRetry(url: URL, maxAttempts: Int = 3) async throws -> Data {
    var lastError: Error?
    for attempt in 0..<maxAttempts {
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode) else {
                throw NetworkError.invalidResponse
            }
            return data
        } catch {
            lastError = error
            if attempt < maxAttempts - 1 {
                // Backoff: 1s, 2s, 4s
                try await Task.sleep(nanoseconds: UInt64(pow(2.0, Double(attempt))) * 1_000_000_000)
            }
        }
    }
    throw lastError!
}
```

### Timeout

```swift
func fetchWithTimeout(url: URL, timeout: Duration) async throws -> Data {
    try await withThrowingTaskGroup(of: Data.self) { group in
        group.addTask {
            let (data, _) = try await URLSession.shared.data(from: url)
            return data
        }
        group.addTask {
            try await Task.sleep(for: timeout)
            throw NetworkError.timeout
        }
        let result = try await group.next()!
        group.cancelAll()
        return result
    }
}
```

## APIClient — centralizar la lógica

```swift
struct APIClient {
    private let session: URLSession
    private let decoder: JSONDecoder

    init(session: URLSession = .shared) {
        self.session = session
        decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
    }

    func fetch<T: Decodable>(_ type: T.Type, from url: URL) async throws -> T {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse else { throw NetworkError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw NetworkError.httpError(http.statusCode) }
        return try decoder.decode(T.self, from: data)
    }
}
```

## Caché

```swift
// URLCache — caché automática de URLSession
let cache = URLCache(memoryCapacity: 50 * 1024 * 1024,   // 50 MB memoria
                     diskCapacity: 200 * 1024 * 1024)     // 200 MB disco
URLCache.shared = cache

// CachePolicy en URLRequest
var request = URLRequest(url: url)
request.cachePolicy = .returnCacheDataElseLoad    // usa caché si existe, si no descarga
request.cachePolicy = .reloadIgnoringLocalCacheData // siempre descarga (para refresh manual)

// Actor de caché en memoria (para imágenes, respuestas costosas)
actor ImageCache {
    private var cache: [URL: Data] = [:]

    func image(for url: URL) -> Data? { cache[url] }
    func store(_ data: Data, for url: URL) { cache[url] = data }
}
```

## Cuándo NO hacer cada cosa
- **No validar status code automáticamente**: URLSession no lanza error en 404/500 — tú debes validarlo
- **No usar URLSession.data() en @MainActor sin moverse a background**: el decoding pesado debe ir a `Task.detached`
- **No almacenar respuestas completas en memoria**: usa `download(from:)` para archivos grandes

## Preguntas de entrevista

**¿Por qué URLSession no lanza error en un 404?**
`URLSession` considera exitosa cualquier respuesta HTTP que llega correctamente. El 404 es una respuesta válida del protocolo HTTP. El error lógico de "recurso no encontrado" es responsabilidad del caller, no del protocolo.

**¿Cómo cancelas una URLSession request?**
Cancelas el `Task` que la envuelve. `async/await` propaga la cancelación a `URLSession` automáticamente. Con la vieja API de completion handler, necesitabas llamar `.cancel()` en el `URLSessionDataTask`.

**¿Cuándo CodingKeys vs keyDecodingStrategy?**
`keyDecodingStrategy = .convertFromSnakeCase` es suficiente cuando TODOS los campos de la API son snake_case y los nombres Swift son camelCase directo. `CodingKeys` es necesario cuando hay excepciones, nombres totalmente distintos, o campos que quieres ignorar.

**¿Qué es un DecodingError y cómo lo diagnosticas?**
`DecodingError` tiene cuatro casos: `.keyNotFound` (campo esperado que no existe), `.typeMismatch` (tipo incorrecto), `.valueNotFound` (null donde esperabas non-optional), `.dataCorrupted` (JSON malformado). En desarrollo, imprime el error completo — tiene el keyPath exacto donde falló.

---

# Módulo 08 · Arquitectura

## MVVM moderno con @Observable

```
View (SwiftUI)          ViewModel (@Observable)      Repository (protocol)
─────────────           ──────────────────────       ─────────────────────
Lee propiedades    ←→   Estado + lógica de UI   ←→   Abstrae persistencia/red
No tiene lógica         @MainActor                    Implementaciones: real + mock
```

### ViewModel correcto

```swift
@Observable @MainActor
final class ProductListViewModel {
    // Estado de UI
    var products: [Product] = []
    var isLoading = false
    var error: String?
    var searchText = ""

    // Lógica derivada en el ViewModel, no en la View
    var filteredProducts: [Product] {
        guard !searchText.isEmpty else { return products }
        return products.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    // Dependencia inyectada por protocolo → testeable con mocks
    private let repository: ProductRepositoryProtocol

    init(repository: ProductRepositoryProtocol) {
        self.repository = repository
    }

    func loadProducts() async {
        isLoading = true
        do {
            products = try await repository.fetchAll()
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }
}
```

### View correcta (pasiva, sin lógica)

```swift
struct ProductListView: View {
    @State private var vm = ProductListViewModel(repository: ProductRepository())

    var body: some View {
        List(vm.filteredProducts) { product in
            ProductRow(product: product)
        }
        .searchable(text: $vm.searchText)
        .task { await vm.loadProducts() }
        .overlay {
            if vm.isLoading { ProgressView() }
        }
    }
}
```

## Repository Pattern

```swift
// Protocolo — define el contrato, no la implementación
protocol ProductRepositoryProtocol {
    func fetchAll() async throws -> [Product]
    func fetch(id: UUID) async throws -> Product
    func save(_ product: Product) async throws
    func delete(id: UUID) async throws
}

// Implementación real
final class ProductRepository: ProductRepositoryProtocol {
    private let modelContext: ModelContext
    init(modelContext: ModelContext) { self.modelContext = modelContext }

    func fetchAll() async throws -> [Product] {
        let descriptor = FetchDescriptor<Product>(sortBy: [SortDescriptor(\.name)])
        return try modelContext.fetch(descriptor)
    }
    // ...
}

// Mock para tests
final class MockProductRepository: ProductRepositoryProtocol {
    var productsToReturn: [Product] = []
    var errorToThrow: Error?

    func fetchAll() async throws -> [Product] {
        if let error = errorToThrow { throw error }
        return productsToReturn
    }
    // ...
}
```

## Inyección de Dependencias

### Por init (la más explícita y testeable)
```swift
// El ViewModel recibe lo que necesita, no lo crea
ProductListViewModel(repository: ProductRepository(modelContext: container.mainContext))
```

### Por @Environment (para vistas SwiftUI)
```swift
// Definir la key
struct ProductRepositoryKey: EnvironmentKey {
    static let defaultValue: any ProductRepositoryProtocol = ProductRepository()
}
extension EnvironmentValues {
    var productRepository: any ProductRepositoryProtocol {
        get { self[ProductRepositoryKey.self] }
        set { self[ProductRepositoryKey.self] = newValue }
    }
}

// Inyectar en la raíz
ContentView()
    .environment(\.productRepository, MockProductRepository())  // en tests/previews

// Consumir
struct ProductListView: View {
    @Environment(\.productRepository) private var repository
}
```

## Clean Architecture — capas

```
Entities (Models puros)
    ↑
Use Cases (lógica de negocio)
    ↑
Repository (protocolo de acceso a datos)
    ↑
ViewModel (estado de UI, delega a Use Cases)
    ↑
View (solo layout y bindings)
```

```swift
// Use Case — responsabilidad única, sin imports de UI
struct PurchaseProductUseCase {
    let productRepo: ProductRepositoryProtocol
    let inventoryRepo: InventoryRepositoryProtocol

    func execute(productID: UUID, quantity: Int) async throws -> Order {
        let product = try await productRepo.fetch(id: productID)
        guard try await inventoryRepo.isAvailable(productID, quantity: quantity) else {
            throw DomainError.insufficientStock
        }
        // lógica de negocio aquí, sin SwiftUI, sin URLSession directo
        return Order(product: product, quantity: quantity)
    }
}
```

## Cuándo usar qué arquitectura

| Tamaño | Arquitectura | Por qué |
|--------|-------------|---------|
| 1-4 pantallas | @State directo, sin ViewModel | Overhead de MVVM > beneficio |
| 4-8 pantallas | MVVM simple con @Observable | Separación clara, sin protocolos |
| 8+ pantallas con tests | MVVM + protocolos + repositorios | Testabilidad necesaria |
| Equipo / empresa | Clean Architecture (Use Cases) | Módulos independientes, contratos claros |

**Regla de oro:** empieza un tier por debajo de lo que crees necesitar. Subir de Tier 2 a Tier 3 es un refactor de horas. Haber sobre-arquitectado no se deshace.

## Propagación de errores

```swift
// Error de dominio — describe el "qué" sin detalles técnicos
enum DomainError: Error, Equatable, LocalizedError {
    case productNotFound
    case insufficientStock
    case paymentDeclined(reason: String)
    case sessionExpired

    var isRecoverable: Bool {
        switch self {
        case .paymentDeclined: return true   // el usuario puede reintentar
        case .sessionExpired: return false   // requiere login
        default: return true
        }
    }
}

// Estado de error en el ViewModel
enum ErrorState: Equatable {
    case none
    case recoverable(message: String, retryAction: String)
    case fatal(message: String)
    case requiresLogin
}
```

## Cuándo NO aplicar Clean Architecture
- App personal de pocas pantallas: agrega más boilerplate que valor
- Prototipo o MVP: ralentiza la iteración
- Sin tests: los protocolos solo tienen valor si hay mocks que los usan

## Preguntas de entrevista

**¿Qué pone en un ViewModel y qué no?**
Sí: estado de UI (isLoading, error, datos transformados para mostrar), lógica de filtrado/ordenación, llamadas a repositorios/use cases. No: llamadas directas a URLSession, lógica de negocio compleja (eso va en Use Cases), persistencia directa.

**¿Por qué Repository en protocolo?**
Para poder sustituirlo por un mock en tests. Sin protocolo, el ViewModel depende de la implementación concreta (SwiftData, URLSession) y no puedes testearlo sin efectos secundarios reales.

**¿Cuándo Use Cases sobre repositorios directos en el ViewModel?**
Cuando la operación orquesta múltiples repositorios o servicios, cuando la lógica de negocio es compleja y necesita ser compartida entre ViewModels, o cuando quieres que la lógica sea testeable sin UI. Para fetches simples, el ViewModel puede llamar al repositorio directamente.

**¿throws vs Result<T, E>?**
`throws` en código moderno con async/await: más legible, se propaga automáticamente, compatible con `try/catch`. `Result<T, E>` cuando: necesitas almacenar el resultado para procesarlo después, en APIs que deben ser compatibles con código no-async, o cuando quieres ser explícito sobre el tipo del error en la firma de la función.

---

# Módulo 09 · Testing

## Swift Testing — el framework moderno

Disponible desde iOS 16 / Swift 5.9. Reemplaza a XCTest para tests unitarios y de integración.

```swift
import Testing

// Suite agrupa tests relacionados
@Suite("ProductViewModel Tests")
struct ProductViewModelTests {
    // El init actúa como setUp — se crea una instancia nueva por cada @Test
    let vm: ProductListViewModel
    let mockRepo: MockProductRepository

    init() {
        mockRepo = MockProductRepository()
        vm = ProductListViewModel(repository: mockRepo)
    }

    @Test("Carga productos correctamente")
    func loadProducts() async throws {
        // Given
        mockRepo.productsToReturn = [Product(name: "iPhone")]

        // When
        await vm.loadProducts()

        // Then
        #expect(vm.products.count == 1)
        #expect(vm.products.first?.name == "iPhone")
        #expect(!vm.isLoading)
    }

    @Test("Muestra error cuando falla la carga")
    func loadProductsError() async throws {
        mockRepo.errorToThrow = NetworkError.noConnection
        await vm.loadProducts()
        #expect(vm.error != nil)
    }
}
```

### #expect vs #require

```swift
#expect(value == 42)        // falla el test pero continúa ejecutando
#require(value != nil)      // falla y DETIENE el test — usar cuando el resto no tiene sentido sin este valor
let unwrapped = try #require(optional)  // unwrap seguro — falla si es nil
```

### Tests parametrizados

```swift
@Test("Validación de email", arguments: [
    ("user@test.com", true),
    ("invalid", false),
    ("@.com", false),
    ("user@domain.co.uk", true)
])
func emailValidation(email: String, isValid: Bool) {
    #expect(validateEmail(email) == isValid)
}
// Crea 4 tests independientes — si uno falla, los otros siguen
```

### Traits y configuración

```swift
@Test(.enabled(if: ProcessInfo.processInfo.environment["RUN_SLOW_TESTS"] == "true"))
func slowIntegrationTest() { ... }

@Test(.disabled("Pendiente de implementar el mock de CloudKit"))
func cloudKitSync() { ... }

@Test(.timeLimit(.minutes(1)))  // falla si tarda más de 1 minuto
func longOperation() async { ... }

@Suite @MainActor  // todos los tests del suite corren en @MainActor
struct ViewModelTests { ... }
```

## Testing async

```swift
@Test func fetchData() async throws {
    let result = try await sut.fetchData()
    #expect(result.count > 0)
}

// Para código con callbacks (no async)
@Test func callbackBased() async {
    await confirmation("callback fue llamado") { confirm in
        sut.doSomething { result in
            #expect(result == "expected")
            confirm()
        }
    }
}

// Para AsyncSequence
@Test func asyncSequence() async {
    var received: [Int] = []
    for await value in sut.numberStream.prefix(3) {
        received.append(value)
    }
    #expect(received == [1, 2, 3])
}
```

## Mocks, Stubs, Spies, Fakes — las diferencias

| Tipo | Qué hace | Cuándo usarlo |
|------|---------|---------------|
| **Stub** | Devuelve valores predefinidos | Aislar el SUT de dependencias externas |
| **Mock** | Stub + verifica que fue llamado (spy incluido) | Cuando el comportamiento (no solo el resultado) importa |
| **Spy** | Registra las llamadas sin cambiar el comportamiento real | Verificar interacciones sin romper la implementación |
| **Fake** | Implementación real pero simplificada | Tests de integración (ej: base de datos en memoria) |

```swift
// Mock con Spy — verifica que se llamó y con qué argumentos
final class MockAnalytics: AnalyticsProtocol {
    private(set) var trackCallCount = 0
    private(set) var trackedEvents: [String] = []

    func track(_ event: String) {
        trackCallCount += 1
        trackedEvents.append(event)
    }
}

// En el test:
let analytics = MockAnalytics()
sut.userDidLogin()
#expect(analytics.trackCallCount == 1)
#expect(analytics.trackedEvents.first == "user_login")

// Closure mock — más ligero que protocolos para mocks simples
struct UserService {
    var fetchUser: (UUID) async throws -> User = { _ in fatalError("not implemented") }
}

// En el test:
var service = UserService()
service.fetchUser = { _ in User(name: "Test") }
```

## UI Testing con XCUITest

### Fundamento: accesibilidad primero

XCUITest encuentra elementos por `accessibilityIdentifier`. Si tu app es accesible → los tests son fáciles:

```swift
// En la View — añadir identifiers
TextField("Email", text: $email)
    .accessibilityIdentifier("email_field")       // para XCUITest
    .accessibilityLabel("Campo de email")          // para VoiceOver

Button("Iniciar sesión") { ... }
    .accessibilityIdentifier("login_button")
```

### Test básico

```swift
// En el target UITests
class LoginTests: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["UI_TESTING"]
        app.launch()
    }

    func testSuccessfulLogin() throws {
        app.textFields["email_field"].tap()
        app.textFields["email_field"].typeText("user@test.com")
        app.secureTextFields["password_field"].tap()
        app.secureTextFields["password_field"].typeText("1234")
        app.buttons["login_button"].tap()

        let welcome = app.staticTexts["welcome_text"]
        XCTAssertTrue(welcome.waitForExistence(timeout: 3))
    }
}
```

### launchArguments — estado inicial predecible

```swift
// En el test:
app.launchArguments = ["UI_TESTING", "SKIP_LOGIN"]
app.launchEnvironment["MOCK_USER_ID"] = "test-user-123"

// En la app (@main o RootView):
if ProcessInfo.processInfo.arguments.contains("SKIP_LOGIN") {
    // Navegar directamente al dashboard con usuario mock
}
```

### Page Object Pattern — tests mantenibles

```swift
struct LoginScreen {
    private let app: XCUIApplication
    init(app: XCUIApplication) { self.app = app }

    private var emailField:    XCUIElement { app.textFields["email_field"] }
    private var passwordField: XCUIElement { app.secureTextFields["password_field"] }
    private var loginButton:   XCUIElement { app.buttons["login_button"] }

    func typeEmail(_ email: String) -> Self { emailField.tap(); emailField.typeText(email); return self }
    func typePassword(_ pw: String) -> Self { passwordField.tap(); passwordField.typeText(pw); return self }
    func tapLogin() -> Self { loginButton.tap(); return self }

    var isLoginEnabled: Bool { loginButton.isEnabled }
}

// Uso — mucho más legible
LoginScreen(app: app)
    .typeEmail("user@test.com")
    .typePassword("1234")
    .tapLogin()
```

## La pirámide de tests

```
      /\
     /  \   UI Tests — flujos críticos del usuario (5-10%)
    /────\
   /      \  Integration Tests — repositorios, parsing (15%)
  /────────\
 /          \ Unit Tests — lógica, ViewModels, errores (80%)
/────────────\
```

**Regla práctica:** "80% de cobertura en unit tests, los UI tests cubren los 5-10 flujos más críticos."

## Cuándo NO escribir tests
- Código de UI puro (layout, colores, animaciones) — frágil y sin valor
- Código que simplemente delega a un framework (SwiftData, URLSession) — el framework ya está testeado
- Prototipos y código desechable

## Preguntas de entrevista

**¿Qué diferencia hay entre #expect y #require?**
`#expect` registra el fallo pero continúa el test. `#require` detiene la ejecución si falla — úsalo cuando los asserts posteriores no tienen sentido sin ese valor (ej: unwrapping un optional).

**¿Swift Testing vs XCTest — cuándo usas cada uno?**
Swift Testing para todo código nuevo: más expresivo, parametrizado, mejor output de errores. XCTest todavía necesario para: UI tests (XCUITest), tests de performance (`measure {}`), o targets que deben soportar iOS < 16.

**¿Cómo testeas un ViewModel que usa async?**
Marca el test como `async throws`, llama al método con `await`, verifica el estado con `#expect`. Si el ViewModel modifica `@Published` o `@Observable` properties, el test debe estar `@MainActor` también.

**¿Cuándo usas mocks con protocolo vs closures?**
Protocolo: cuando el mock se reutiliza en múltiples tests o necesita spy capabilities complejas. Closure: para mocks simples de un solo método que solo se usan en un test — menos boilerplate.

---

# Módulo 10 · Performance & Debug

## Instruments — las herramientas

| Instrumento | Para qué | Cuándo abrirlo |
|-------------|---------|----------------|
| **Time Profiler** | ¿Qué código consume más CPU? | Jank en scroll, lentitud general |
| **Allocations** | ¿Qué objetos se crean y cuántos? | Uso de memoria que crece sin parar |
| **Leaks** | ¿Hay objetos que no se liberan? | Memoria que nunca baja |
| **SwiftUI** | ¿Qué Views se re-renderizan? | Jank en SwiftUI específicamente |
| **Hangs** | ¿Hay hangs de >100ms? | App que se congela sin crashes |

### os_signpost — marcar código propio en Instruments

```swift
import os.log

let subsystem = "com.myapp"
let category = "networking"
let log = OSLog(subsystem: subsystem, category: category)

// Marcar inicio y fin de una operación
os_signpost(.begin, log: log, name: "fetchUsers")
let users = try await repository.fetchAll()
os_signpost(.end, log: log, name: "fetchUsers")

// Evento puntual (sin duración)
os_signpost(.event, log: log, name: "userLogin", "userID: %{public}@", userID.uuidString)
```

Los signposts aparecen en el timeline de Instruments como rangos coloreados — puedes ver exactamente cuánto tarda cada operación y si se solapan.

## Retain Cycles — los más comunes

### En closures

```swift
// ❌ Retain cycle: la clase retiene el closure, el closure retiene la clase
class ViewModel {
    var onUpdate: (() -> Void)?

    func setup() {
        onUpdate = {
            self.refresh()  // retiene self fuertemente
        }
    }
}

// ✅ [weak self] — si el objeto puede ser nil cuando se llama
onUpdate = { [weak self] in
    self?.refresh()
}

// ✅ [unowned self] — solo si GARANTIZAS que self vive más que el closure
// (si self es nil cuando se llama → crash)
onUpdate = { [unowned self] in
    self.refresh()
}
```

**Regla:** usa `[weak self]` por defecto. Usa `[unowned self]` solo si entiendes el ciclo de vida y estás seguro de que el objeto no puede ser nil.

### En delegates

```swift
// ❌ Delegate fuerte → retain cycle (especialmente si el delegate retiene al delegator)
class TableView {
    var delegate: SomeDelegate?  // ← fuerte
}

// ✅ Delegate siempre weak
class TableView {
    weak var delegate: AnyObject?
}
protocol MyDelegate: AnyObject { ... }  // AnyObject para permitir weak
class MyVC: MyDelegate {
    weak var tableView: TableView?
}
```

### En Combine

```swift
// ❌ Sin [weak self] en sink → closure retiene el subscriber fuertemente
cancellable = publisher.sink { self.update($0) }

// ✅ Con [weak self]
cancellable = publisher.sink { [weak self] value in
    self?.update(value)
}
```

### En Timer

```swift
// ❌ Timer retiene al target fuertemente
let timer = Timer.scheduledTimer(timeInterval: 1, target: self, selector: #selector(tick), userInfo: nil, repeats: true)

// ✅ Timer con closure (no retiene target)
let timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
    self?.tick()
}
// Y siempre invalidar en deinit:
deinit { timer.invalidate() }
```

## Main Thread — por qué no bloquearlo

El main thread tiene **dos responsabilidades sagradas**:
1. Renderizar la UI (60fps = 16ms por frame, 120fps = 8ms por frame)
2. Procesar eventos de usuario (toques, gestos, teclado)

Si lo bloqueas:
- **>16ms**: dropped frames (jank visible)
- **>~100ms**: el usuario percibe la app como "congelada"
- **>~8 segundos**: Watchdog de iOS mata la app → código `0x8badf00d` en el crash log

### Fuentes comunes de bloqueo

```swift
// ❌ Todos estos bloquean el main thread si se llaman en @MainActor:
Data(contentsOf: url)                    // I/O bloqueante
JSONDecoder().decode() para >500 items   // CPU intensivo
semaphore.wait()                         // NUNCA en main thread
allItems.filter { } sobre 100.000 items  // CPU en cada keystroke
```

### Mover trabajo pesado a background

```swift
// ✅ Task.detached para trabajo CPU o I/O intensivo
@MainActor
func loadFeed() async throws -> [Item] {
    let (data, _) = try await URLSession.shared.data(from: url)

    // El decode puede tardar 50ms para 1000 items → moverlo fuera de @MainActor
    return try await Task.detached(priority: .userInitiated) {
        try JSONDecoder().decode([Item].self, from: data)
    }.value
    // El resultado vuelve automáticamente al @MainActor del caller
}

// ✅ Filtrado de gran volumen de datos en background
@Observable @MainActor
final class SearchViewModel {
    var results: [String] = []
    private let allItems = Array(0..<100_000).map { "item_\($0)" }

    func search(query: String) async {
        let items = allItems  // capturar antes de salir del actor
        let filtered = await Task.detached(priority: .userInitiated) {
            items.filter { $0.localizedCaseInsensitiveContains(query) }
        }.value
        results = filtered  // vuelve a @MainActor para actualizar UI
    }
}
```

### MetricKit — datos reales de usuarios

```swift
import MetricKit

final class MetricsHandler: NSObject, MXMetricManagerSubscriber {
    static let shared = MetricsHandler()

    override init() {
        super.init()
        MXMetricManager.shared.add(self)
    }

    // Métricas diarias (hangs, lanzamiento, memoria)
    func didReceive(_ payloads: [MXMetricPayload]) {
        for payload in payloads {
            let hangs = payload.applicationResponsivenessMetrics
            // Número de hangs por duración en usuarios reales
        }
    }

    // Diagnósticos (callstack de cada hang/crash)
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads {
            payload.hangDiagnostics?.forEach { hang in
                // hang.callStackTree → el callstack exacto del hang
            }
        }
    }
}
```

## SwiftUI Performance

### Estado granular — no un ViewModel gigante

```swift
// ❌ Un @Observable enorme — cualquier cambio re-evalúa todo
@Observable final class AppState {
    var items: [Item] = []
    var notificationCount = 0
    var userProfile: UserProfile?
    // 20 propiedades más...
}

// ✅ Estado separado por dominio
@Observable final class ItemsViewModel { var items: [Item] = [] }
@Observable final class NotificationsViewModel { var count = 0 }
// Cada View solo observa lo que necesita → cambio aislado
```

### Equatable views — evitar re-renders

```swift
// ✅ Conformar a Equatable → SwiftUI puede saltarse body si el input es igual
struct ItemRow: View, Equatable {
    let item: ItemData  // ItemData debe ser Equatable

    static func == (lhs: ItemRow, rhs: ItemRow) -> Bool {
        lhs.item == rhs.item
    }

    var body: some View { ... }
}

// En el parent, añadir .equatable() para que SwiftUI compare antes de re-evaluar
List(items) { item in
    ItemRow(item: item).equatable()
}
```

### Identidad estable en ForEach

```swift
// ❌ Identidad inestable — el índice cambia con inserciones/borrados
ForEach(items.indices, id: \.self) { index in Text(items[index]) }

// ✅ Identidad estable — UUID que no cambia nunca
ForEach(items) { item in  // usa item.id (UUID) automáticamente
    ItemRow(item: item)
}
```

### VStack vs LazyVStack vs List

| | VStack | LazyVStack | List |
|--|--------|------------|------|
| **Renderiza** | Todo de golpe | Solo lo visible + buffer | Solo lo visible |
| **Cuándo** | <20 items, layout complejo | Items sin swipe/reorder | Listas largas, swipe-to-delete |
| **Performance** | O(n) al aparecer | Buena | La mejor (UITableView por dentro) |

### No hacer cálculos pesados en body

```swift
// ❌ O(n log n) en cada frame durante animaciones
var body: some View {
    let sorted = items.sorted()  // ← se ejecuta en cada re-render
    return List(sorted) { ... }
}

// ✅ Memoizar en el ViewModel
@Observable final class ViewModel {
    var items: [Item] = []
    lazy var sortedItems: [Item] = items.sorted()  // calculado una vez
}
```

## Cuándo NO optimizar prematuramente
- Sin datos de Instruments: nunca optimices por intuición. Mide primero.
- Sin un problema real de performance: código legible > código "optimizado" sin problema
- La regla: primero haz que funcione, luego mide, luego optimiza.

## Preguntas de entrevista

**¿Qué es 0x8badf00d?**
El código de terminación del Watchdog de iOS (se lee "ate bad food"). Aparece en crash logs cuando el main thread está bloqueado durante más de ~8 segundos. La causa más común: `DispatchSemaphore.wait()` o I/O síncrono en el main thread durante el launch o una transición de estado.

**¿Cuándo [weak self] vs [unowned self]?**
`[weak self]` siempre que el objeto podría haberse destruido antes de que se ejecute el closure (la mayoría de los casos). `[unowned self]` solo cuando el ciclo de vida del closure está garantizado dentro del del objeto — ej: un closure de animación que vive menos que `self`. En duda: `[weak self]`.

**¿Cómo diagnosticarías un jank al hacer scroll en una lista de 1000 items?**
1. Time Profiler → identificar qué método consume el 70%+ del tiempo en el main thread. 2. Si es `body` de las celdas: añadir `Equatable` a la celda y `.equatable()`. 3. Si es filtrado/ordenación: mover al ViewModel o a background. 4. Verificar que ForEach usa IDs estables. 5. Cambiar VStack por LazyVStack o List si no se había hecho.

**¿Para qué sirven los signposts en Instruments?**
Marcan regiones de código propias en el timeline de Instruments. Así puedes correlacionar "cuando se llama fetchUsers tarda X ms" directamente en la traza, en lugar de inferir qué función es qué barra en Time Profiler. Crítico para diagnosticar código asíncrono.

---

# Módulo 11 · Design System & Liquid Glass

## ¿Qué es Liquid Glass?
El nuevo lenguaje visual de Apple introducido en iOS 26. Reemplaza al diseño flat. Los elementos UI tienen **vidrio translúcido con física de luz**: reflejan el entorno, reaccionan al contenido detrás de ellos, y tienen propiedades ópticas que cambian según el fondo.

## Arquitectura de capas

iOS 26 tiene dos capas conceptuales:

```
┌─────────────────────────────────────┐
│  CAPA DE NAVEGACIÓN (Navigation)    │  ← Aquí SÍ va glass
│  TabBar, NavigationBar, Toolbar     │
├─────────────────────────────────────┤
│  CAPA DE CONTENIDO (Content)        │  ← Aquí NO va glass en elementos individuales
│  Listas, cards, celdas              │    (el fondo YA tiene glass del sistema)
└─────────────────────────────────────┘
```

**Regla fundamental:** no añades glass sobre glass. La capa de contenido ya tiene el efecto del sistema. Añadir `.glassEffect()` en celdas de List crea una acumulación visual incorrecta.

## .glassEffect() — la API principal

```swift
Text("Hola")
    .padding()
    .background(.blue)          // ← otros modificadores ANTES
    .clipShape(.capsule)
    .glassEffect()              // ← SIEMPRE el ÚLTIMO modificador visual
// Si no es el último, los modificadores posteriores rompen el efecto
```

### Parámetros

```swift
// Variante de vidrio
.glassEffect(.regular)   // refracción estándar — el default
.glassEffect(.clear)     // más transparente — para overlays sobre contenido importante
.glassEffect(.identity)  // sin efecto — útil para eliminar glass programáticamente

// Con forma personalizada
.glassEffect(.regular, in: .rect(cornerRadius: 16))
.glassEffect(.regular, in: .capsule)

// Condicional
.glassEffect(.regular, isEnabled: shouldShowGlass)
```

### Builder methods

```swift
.glassEffect(
    Glass.regular
        .tint(.blue)         // tinte de color — máximo UNO por pantalla
        .interactive()       // activa el efecto hover/press en macOS
)
```

## GlassEffectContainer — para elementos adyacentes

Dos elementos glass adyacentes sin container producen un artefacto visual (dos vidrios separados que se ven como uno). `GlassEffectContainer` los unifica visualmente como una sola superficie:

```swift
GlassEffectContainer(spacing: 8) {  // spacing = distancia entre elementos glass
    Button("Aceptar") { }
        .glassEffect()
    Button("Cancelar") { }
        .glassEffect()
}
// Resultado: parecen una sola pastilla de vidrio con separador interno
```

`spacing: 0` → fundidos completamente. `spacing: 8` → separados pero con superficie compartida.

## glassEffectID — morphing entre elementos

Para que un elemento glass haga una transición fluida de posición/tamaño a otro:

```swift
@Namespace private var glassNamespace

if isExpanded {
    BigCard()
        .glassEffect()
        .glassEffectID("card", in: glassNamespace)
} else {
    SmallButton()
        .glassEffect()
        .glassEffectID("card", in: glassNamespace)
}
// Animar el cambio:
withAnimation(.spring(duration: 0.4)) {
    isExpanded.toggle()
}
```

## Buttons con glass

```swift
Button("Guardar") { }
    .buttonStyle(.glass)           // glass normal

Button("Confirmar pago") { }
    .buttonStyle(.glassProminent)  // glass con más énfasis, usa tint color

// Diferencia con .glassEffect():
// .buttonStyle(.glass) → solo para Buttons, incluye comportamiento de botón (press state)
// .glassEffect() → para cualquier View, sin comportamiento interactivo por defecto
// Se pueden combinar: .buttonStyle(.glass) + .glassEffect() en casos específicos
```

## Componentes que tienen glass automáticamente
En iOS 26 estos componentes tienen glass por defecto, **no necesitas añadir .glassEffect()**:
- `TabView` (tab bar)
- `NavigationStack` (navigation bar)
- Sheets y modales
- Alerts
- `ToolbarItem`

Intentar añadir glass manualmente sobre estos crea doble efecto.

## Reglas de tint

```swift
// ✅ Un tint por pantalla — identidad visual clara
.glassEffect(Glass.regular.tint(.blue))    // en el elemento principal

// ❌ Múltiples tints en la misma pantalla — confuso visualmente
.glassEffect(Glass.regular.tint(.blue))    // en el header
.glassEffect(Glass.regular.tint(.red))     // en otro elemento — viola las guías de Apple
```

## Cuándo NO usar Liquid Glass

- En celdas de `List` o `ScrollView` individuales (ya tienen el fondo glass del sistema)
- En Views con mucho contenido de texto (glass oscurece la legibilidad)
- Como decoración sin semántica (glass implica que el elemento es parte de la chrome de navegación o un overlay flotante)
- En toda la pantalla indiscriminadamente — es un acento, no un estilo de fondo

## Adaptaciones de accesibilidad
El sistema adapta glass automáticamente cuando el usuario activa "Reduce Transparency" en Accesibilidad → el glass se convierte en un material sólido. No necesitas gestionar esto manualmente, pero tampoco hagas que la legibilidad del texto dependa del glass (el texto debe ser legible con el material sólido también).

## Preguntas de entrevista

**¿Cuál es la diferencia entre Glass.regular y Glass.clear?**
`.regular` tiene refracción estándar, es la opción por defecto para elementos flotantes. `.clear` es más transparente, deja pasar más el contenido de fondo — úsalo para overlays donde el contenido detrás es importante y no quieres que el vidrio lo opaque.

**¿Por qué dos elementos glass adyacentes sin GlassEffectContainer producen un artefacto visual?**
El efecto glass incluye un borde/contorno en cada elemento. Si dos elementos están tocándose, sus bordes se superponen creando una línea visual incorrecta. `GlassEffectContainer` los convierte en una sola superficie glass con geometría unificada.

**¿Qué hace el parámetro spacing de GlassEffectContainer?**
Define el espacio entre los elementos glass dentro del container. Con `spacing: 0` se funden en una sola forma. Con `spacing > 0` aparece una separación pero siguen compartiendo la misma superficie base de vidrio (comportamiento diferente a tener dos `.glassEffect()` separados).

**¿Puedes usar .glassEffect() en una celda de List?**
No deberías. Las celdas de List ya están sobre el fondo glass del sistema. Añadir otro `.glassEffect()` crea vidrio sobre vidrio — artefacto visual y comportamiento no definido por las guías de Apple.

**¿Cuántos tints puede tener una pantalla?**
Uno. Más de un tint distinto en la misma pantalla viola las guías de Apple y crea confusión visual — el tint se usa para indicar la identidad o el estado de la app, no como decoración.

**¿Qué diferencia hay entre .buttonStyle(.glass) y .glassEffect()?**
`.buttonStyle(.glass)` es específico para `Button`: incluye el efecto visual glass Y el comportamiento de botón (animación de press, hover en macOS, feedback háptico). `.glassEffect()` es para cualquier `View`, solo el efecto visual. Para botones: usa siempre `.buttonStyle(.glass)`.

---

# Módulo 12 · AI-Assisted Development

## Por qué importa en una entrevista senior
Los equipos de top-tier preguntan: "¿Cómo usas AI en tu flujo de trabajo?" La respuesta mediocre: "genero código". La respuesta senior: describir un sistema — contexto, validación, cuándo delegar y cuándo no.

## CLAUDE.md — el archivo más importante del proyecto

Un `CLAUDE.md` bien escrito elimina el 80% de las correcciones que harías a Claude.

```markdown
# MiApp — CLAUDE.md

## Stack
- Swift 6.2, iOS 18+ deployment target
- SwiftUI + SwiftData + Swift Testing
- Strict concurrency completo — cero GCD
- Sin librerías de terceros

## Arquitectura
- MVVM: Views pasivas, ViewModels @Observable @MainActor
- Features/ = módulos independientes, cada uno tiene View + ViewModel

## Convenciones
- Views: siempre acaban en "View" (HomeView, ProfileView)
- ViewModels: acaban en "ViewModel"
- Comentarios: en español, explicando el POR QUÉ no el QUÉ
- Colores/fuentes: siempre desde DesignSystem/, nunca hardcoded

## NUNCA hacer
- No DispatchQueue — siempre async/await
- No UserDefaults directamente — usar el servicio Settings
- No dependencias externas sin discutirlo
- Cero warnings de Swift 6 strict
```

### Jerarquía CLAUDE.md

```
~/.claude/CLAUDE.md           ← reglas globales (Apple Dev Guidelines)
    ↓
MiApp/CLAUDE.md               ← reglas del proyecto
    ↓
MiApp/Features/Auth/CLAUDE.md ← reglas de carpeta (más específico gana)
```

Cuando corriges a Claude dos veces por lo mismo → esa regla va al CLAUDE.md, no al chat.

## Dar contexto efectivo — la fórmula de los 3 elementos

```
QUÉ quieres  +  POR QUÉ  +  RESTRICCIONES
```

| ❌ Malo | ✅ Bueno |
|---------|---------|
| "añade autenticación" | "Apple Sign In, flujo: LoginView → auth → HomeView si ok / alert si error. Credenciales en Keychain/KeychainService. Sigue el patrón de Features/Home." |
| "el viewmodel no actualiza la vista" | "HomeViewModel.swift línea ~45, propiedad `items` no dispara re-render aunque cambie. @Observable está puesto. ProfileViewModel idéntico SÍ funciona. ¿Diferencia?" |
| "hazlo todo de golpe" | Una tarea por mensaje. Secuencialmente. |

## Cómo formular tareas por tipo

### Bug
```
Archivo: [nombre, línea aproximada]
Síntoma: [qué ves exactamente]
Comportamiento esperado: [qué debería pasar]
Lo que ya intenté: [para no repetir caminos]
Cuándo ocurre: [siempre / solo en X dispositivo / intermitente]
```

### Feature
```
Feature: [nombre]
Flujo: [paso a paso desde el tap hasta el resultado]
Datos: [modelo, de dónde vienen, cómo se persisten]
Referencia de patrón: [archivo similar que ya existe]
Lo que NO quiero: [restricciones explícitas]
```

### Arquitectura
```
"Dame 3 enfoques para [sistema]. Con pros, contras y trade-offs."
→ Nunca pidas "la mejor solución" directamente — pide opciones primero.
```

## Plan Mode — diseña antes de implementar

Actívalo con `/plan` (o Shift+Tab dos veces).

**Cuándo activarlo:**
- Feature que toca 5+ archivos
- Refactoring de arquitectura
- Debugging no obvio
- Decisión de diseño importante

**Cómo validar el plan:**
1. ¿El orden de pasos tiene sentido? ¿Puede el paso 3 bloquear al 2?
2. ¿Ha identificado los archivos correctos?
3. ¿El alcance es el que pedí o se está pasando?

No apruebes automáticamente. El plan es el documento de decisión — corrígelo antes de ejecutar.

## Specs-Driven Development

El ciclo más eficiente:
```
Idea → Spec → Claude critica el spec → spec mejorado → Claude implementa → Verifica vs spec
```

Corregir un spec cuesta 5 minutos. Corregir código mal arquitectado cuesta horas.

### Feature Spec — estructura mínima

```markdown
# Spec: [Nombre]
## Comportamiento esperado (flujo principal + alternativos)
## Casos edge (vacío, error, doble tap, sin conexión)
## Datos (modelo, fuente, persistencia)
## Criterios de aceptación (verificables, no deseos)
## Lo que esta feature NO hace (scope explícito)
## Preguntas abiertas (respóndelas antes de implementar)
```

### Architecture Spec (ADR)

```markdown
# ADR: [Nombre de la decisión]
## Contexto
## Opciones consideradas (pros/contras de cada una)
## Decisión y motivo
## Consecuencias (✅ gana / ⚠️ trade-off aceptado / ❌ lo que se cierra)
## Cuándo revisitar
```

Claude puede leer el ADR cuando trabaje en código relacionado y no te sugerirá revertir decisiones ya tomadas.

### La pregunta más poderosa sobre un spec

```
"¿Qué asumo en este spec que podría ser falso?"
```

Hace que Claude busque los supuestos implícitos que podrían derribar el diseño.

## Arquitectura según tamaño del proyecto

| Tier | Cuándo | Patrón |
|------|--------|--------|
| **Nano** | 1-4 pantallas | @State directo en View, sin ViewModel, sin protocolos |
| **Small** | 4-8 pantallas | MVVM con @Observable, servicios concretos (sin protocolos) |
| **Medium** | 8+ pantallas con tests | MVVM + protocolos + repositorios, @Environment para DI |
| **Large** | Equipo / empresa | Clean Architecture: Use Cases, DI container, módulos SPM |

**Regla de oro:** empieza un tier por debajo. Subir de tier es un refactor de horas. Sobre-arquitectar no se deshace fácil.

## Skills — automatizar tareas repetidas

Un Skill es un prompt reutilizable con `/nombre`. Crea uno cuando hagas el mismo tipo de tarea 3+ veces.

```yaml
# .claude/skills/new-screen/SKILL.md
---
name: new-screen
description: Crea pantalla SwiftUI + ViewModel con las convenciones del proyecto
---
Crea pantalla: $ARGUMENTS
1. Lee Features/Home/ como referencia de estructura
2. Crea Features/$ARGUMENTS/$ARGUMENTSView.swift — View pasiva
3. Crea Features/$ARGUMENTS/$ARGUMENTSViewModel.swift — @Observable
4. ViewModel recibe dependencias por init
```

Skills útiles para iOS: `new-screen`, `review` (code review antes de commit), `release-notes`.

## Hooks — automatización en respuesta a eventos

```json
{
  "hooks": {
    "PostToolUse": [{
      "matcher": "Edit|Write",
      "hooks": [{
        "type": "command",
        "command": "if [[ \"$CLAUDE_TOOL_INPUT_file_path\" == *.swift ]]; then swift-format format --in-place \"$CLAUDE_TOOL_INPUT_file_path\" 2>/dev/null; fi"
      }]
    }]
  }
}
```

Hook recomendado: formatear automáticamente con `swift-format` cada vez que Claude edita un `.swift`. Instalar con `brew install swift-format`.

## Errores comunes

| Error | Fix |
|-------|-----|
| Conversaciones muy largas | `/clear` al cambiar de tarea (el CLAUDE.md persiste, la conversación no) |
| Pedir demasiado en un mensaje | Una tarea = un mensaje |
| Aprobar código sin leerlo | Trátalo como un PR: confías en el autor pero lo revisas igual |
| No dar feedback cuando algo está mal | Corrige explícito + añade la regla al CLAUDE.md |
| Usar Claude como buscador | Claude es para razonamiento, no para facts. La doc oficial es más precisa. |

## El ciclo de trabajo diario

```
1. claude en la raíz del proyecto
2. Describe la tarea (QUÉ + POR QUÉ + restricciones)
3. Si es complejo → /plan antes de aprobar
4. Revisa el código generado
5. /review antes del commit
6. /commit con mensaje descriptivo
7. Al cambiar de contexto → /clear
```

## Preguntas de entrevista

**¿Cómo usas AI en tu flujo de trabajo?**
Describir: contexto estructurado (CLAUDE.md, specs), plan antes de implementar para cambios grandes, code review del output igual que un PR de compañero, `/review` antes de cada commit. No: "genero código y lo pego".

**¿Cómo garantizas la calidad del código generado por AI?**
Review sistemático del diff, comprensión del output (si no lo entiendes no lo aceptas), tests, el CLAUDE.md con convenciones claras que Claude debe seguir.

**¿Qué NO delegarías a AI sin revisión?**
Decisiones de arquitectura sin validación humana, código de autenticación/seguridad sin auditoría, lógica de negocio crítica sin tests, nada que no entiendas aunque "funcione".

**¿Cómo evitas que AI introduzca deuda técnica?**
CLAUDE.md con reglas absolutas de lo que no se permite, review activo del diff, rechazo de código que no sigue las convenciones, specs que definen el comportamiento antes de implementar.

---

# Tabla de Migraciones Swift 5 → 6.2

| Área | Swift 5 / iOS 16 | Swift 6.2 / iOS 18+ |
|------|-----------------|---------------------|
| **Concurrencia** | `DispatchQueue.global().async` | `Task { }` / `Task.detached` |
| **Main thread** | `DispatchQueue.main.async` | `@MainActor` / `MainActor.run { }` |
| **Observación** | `@Published` + `ObservableObject` | `@Observable` (macro) |
| **Binding observable** | `@ObservedObject` | `@Bindable` |
| **Data binding** | `@StateObject` | `@State` con `@Observable` |
| **Estado compartido** | `@EnvironmentObject` | `@Environment` con `@Observable` |
| **Persistencia** | CoreData + `NSManagedObject` | SwiftData + `@Model` |
| **Testing** | `XCTest` + `XCTAssert*` | `Swift Testing` + `#expect` / `#require` |
| **AsyncSequence** | Custom o Combine | `AsyncStream` / `for await in` |
| **Regex** | `NSRegularExpression` | `Regex` + `RegexBuilder` |
| **Strings formateados** | `NSAttributedString` | `AttributedString` |
| **Logging** | `print()` / `os_log` (C API) | `Logger` (Swift API) |
| **Strict concurrency** | Warning opcional | Error en Swift 6 (`-strict-concurrency=complete`) |

---

*Generado a partir de los módulos 00–12 del proyecto SwiftMastery*
*Stack: Swift 6.2 · Xcode 26 · iOS 18+ · SwiftUI · SwiftData*
