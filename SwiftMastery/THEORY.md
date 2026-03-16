# Swift Theory Reference
> Referencia rápida: Qué · Cómo · Por qué · Cuándo
> Cada sección tiene el fichero de código correspondiente para práctica

---

## 00 · Foundations — Cómo funciona iOS

### Proceso vs Thread

| | |
|---|---|
| **Proceso** | Programa en ejecución con sus propios recursos (memoria, ficheros, threads). Tu app = un proceso |
| **Thread** | Unidad mínima de ejecución dentro de un proceso. El OS decide qué thread corre en qué core |
| **Cores** | Un iPhone 16 tiene 6 cores → 6 threads en verdadero paralelismo simultáneo. Más threads → context switching |
| **Context switch** | El OS guarda el estado de un thread y carga otro. Coste: ~1-10µs. Con cientos de threads → overhead brutal |

### Stack vs Heap

| | Stack | Heap |
|---|---|---|
| **Quién lo tiene** | Cada thread tiene el suyo (privado) | Compartido entre todos los threads del proceso |
| **Gestión** | Automática (LIFO, mueve un puntero) | Manual / ARC (malloc, retain, release) |
| **Velocidad** | Muy rápida | Más lenta (sincronización necesaria) |
| **Qué vive aquí** | Structs, parámetros, variables locales | Clases, closures, arrays, strings |
| **Thread-safe** | Sí — nadie más puede acceder | No — requiere sincronización explícita |

### Main Thread y Run Loop

| | |
|---|---|
| **Main thread** | El único thread autorizado para modificar la UI. Decisión de diseño de UIKit (sus objetos no son thread-safe) |
| **Run Loop** | Bucle infinito en el main thread: procesa touches, timers, bloques pendientes, callbacks de render. Mantiene la app viva |
| **Bloquear main thread** | Si tardas >16ms (60fps) o >8ms (120fps ProMotion) procesando en el main thread → lag visible para el usuario |
| **@MainActor** | Abstracción moderna del main thread. El compilador garantiza en Swift 6 que el código corre ahí |

### GCD vs Swift Concurrency

| | GCD | Swift async/await |
|---|---|---|
| **Threads** | Crea threads del OS bajo demanda (hasta ~64) | Pool fijo de N threads (N ≈ cores de CPU) |
| **Espera** | Thread bloqueado consumiendo recursos | Task suspendida, thread libre para otro trabajo |
| **Thread explosion** | Posible con muchas operaciones simultáneas | Imposible por diseño |
| **Verificación** | Ninguna — el compilador es ciego al threading | Swift 6: data races son errores de compilación |
| **Código** | `Modules/00_Foundations/01_HowIOSWorks.swift` | `Modules/02_Concurrency/` |

---

## 01 · Swift Type System

### struct (Value type)

| | |
|---|---|
| **Qué** | Tipo por valor: cada asignación crea una copia independiente |
| **Cómo** | Vive normalmente en el **stack** (rápido, sin ARC). Excepción: si lo captura una closure que escapa o es propiedad de una clase, puede ir al heap |
| **Por qué** | Elimina bugs de estado compartido. Thread-safe por naturaleza (sin ARC = sin race conditions en el contador de referencias) |
| **Cuándo** | Por defecto. Modelos de datos, configuración, respuestas de API, cualquier cosa sin identidad ni herencia |
| **Código** | `Modules/01_TypeSystem/01_StructVsClass.swift` |

### class (Reference type)

| | |
|---|---|
| **Qué** | Tipo por referencia: las variables guardan un puntero. Copiar la variable copia el puntero, no el objeto |
| **Cómo** | Vive en el **heap**. Gestionado por ARC (retain/release que el compilador inserta automáticamente) |
| **Por qué** | Cuando varios sitios necesitan compartir y ver el mismo estado (identidad), o cuando necesitas herencia |
| **Cuándo** | ViewModels, singletons, interop con UIKit/ObjC, tipos que necesiten `deinit` para liberar recursos externos |

**Trampas de entrevista:**
- `let` en una clase NO hace el objeto inmutable — solo congela el puntero
- Un struct dentro de una clase no te da value semantics — vive en el heap del objeto contenedor
- Un struct puede ir al heap (si lo captura una closure que escapa, o es propiedad de una clase)

### ARC (Automatic Reference Counting)

| | |
|---|---|
| **Qué** | El compilador inserta `retain`/`release` automáticamente para gestionar el ciclo de vida de objetos en el heap |
| **Cómo** | Cada objeto tiene un contador de referencias. Llega a 0 → `deinit` + memoria liberada. Determinístico, sin GC pauses |
| **Por qué** | Sin ARC necesitarías `malloc`/`free` manual. A diferencia del GC, la memoria se libera exactamente cuando el último owner desaparece |
| **Cuándo (weak)** | La referencia puede ser `nil`: el objeto puede desaparecer antes. Siempre `var Optional`. Típico en delegate pattern |
| **Cuándo (unowned)** | Garantizas que el objeto siempre vive mientras exista el referenciador. Nunca Optional. Crash si te equivocas |
| **Código** | `Modules/01_TypeSystem/02_ARC.swift` |

**Trampa: retain cycles en closures**
```swift
// ❌ ciclo: self → closure → self
onComplete = { print(self) }

// ✅ roto con [weak self]
onComplete = { [weak self] in guard let self else { return }; print(self) }
```

### Enum

| | |
|---|---|
| **Qué** | Tipo de primera clase en Swift. No solo nombres para enteros — puede tener associated values, métodos, conformar protocolos |
| **Cómo** | Value type. Cada caso puede llevar datos de cualquier tipo (associated values). El compilador garantiza exhaustividad en switch |
| **Por qué** | Modelar estados y resultados de forma type-safe. El compilador te obliga a manejar todos los casos — imposible olvidar uno |
| **Cuándo** | Estados de UI/red, resultados (Result<T,E>), configuración con variantes, máquinas de estado. En lugar de subclases cuando no necesitas herencia |
| **Código** | `Modules/01_TypeSystem/03_Enums.swift` |

**Raw values vs Associated values:**
- `Raw value` → constante fija de compilación, igual para todos (`:String`, `:Int`)
- `Associated value` → dato dinámico por instancia (`.success(data: Data)`)
- Son **mutuamente excluyentes** — no pueden coexistir en el mismo enum

**Optional es un enum:**
```swift
enum Optional<Wrapped> { case none; case some(Wrapped) }
// nil == .none / valor == .some(x)
```

### Copy-on-Write (COW)

| | |
|---|---|
| **Qué** | Optimización de los tipos de la stdlib (Array, Dictionary, String): comparten buffer hasta que uno se muta |
| **Cómo** | El struct contiene una referencia a un buffer en el heap. Al mutar, `isKnownUniquelyReferenced` comprueba si hay más owners. Si los hay → copia del buffer. Si no → mutación in-place |
| **Por qué** | Da semántica de valor (copias independientes) sin el coste de copiar buffers grandes en cada asignación |
| **Cuándo** | Automático para Array, Dictionary, String, Set. Para tus propios tipos: wrapping con clase interna + `isKnownUniquelyReferenced` |
| **Código** | `Modules/01_TypeSystem/04_CopyOnWrite.swift` |

**Coste real de pasar un Array a una función:**
- Sin mutación → O(1): solo se copia el struct (puntero), buffer compartido
- Con mutación → O(n): COW fuerza copia del buffer completo

---

## 02 · Concurrencia

### async / await

| | |
|---|---|
| **Qué** | Mecanismo del lenguaje para escribir código asíncrono de forma lineal |
| **Cómo** | El compilador transforma la función en una máquina de estados. En cada `await`, la función **se suspende** (guarda su estado en el heap) y libera el thread. Cuando el valor está listo, la función **se reanuda** — no necesariamente en el mismo thread |
| **Por qué** | GCD crea un thread por tarea (thread explosion, memory pressure, context switches). async/await usa un **cooperative thread pool** con exactamente N threads (N = cores disponibles). Además, el compilador puede verificar el uso correcto |
| **Cuándo** | Siempre que necesites esperar un resultado (red, disco, sensor). Es el reemplazo directo de completion handlers y GCD |
| **Código** | `Modules/02_Concurrency/01_AsyncAwait.swift` |

**Trampas de entrevista:**
- Los `await` son **secuenciales por defecto** — no paralelos
- Una función `async` no significa que siempre sea asíncrona: puede retornar sincrónicamente si el valor ya está disponible
- No hay garantía de en qué thread se reanuda (a menos que estés en un actor)

---

### Task

| | |
|---|---|
| **Qué** | Unidad de trabajo concurrente. Equivalente a un "hilo lógico" gestionado por el runtime |
| **Cómo** | `Task.init` hereda el **actor context** y la **prioridad** del contexto desde donde se crea. `Task.detached` no hereda nada — contexto completamente limpio |
| **Por qué** | Necesitas lanzar trabajo asíncrono desde código síncrono (ej: desde un handler de botón) sin bloquear el thread actual |
| **Cuándo** | `Task.init` para trabajo que lógicamente pertenece al contexto actual. `Task.detached` para trabajo completamente independiente (background processing sin relación con la UI) |
| **Código** | `Modules/02_Concurrency/02_Tasks.swift` |

**Diferencia crítica — pregunta de entrevista garantizada:**
```
Task.init     → hereda actor (si estás en @MainActor, la tarea corre en @MainActor)
Task.detached → sin actor, sin prioridad heredada, completamente aislado
```

---

### Cancelación cooperativa

| | |
|---|---|
| **Qué** | Modelo en el que las tareas deben **comprobar activamente** si han sido canceladas |
| **Cómo** | `task.cancel()` activa un flag. La tarea debe llamar `try Task.checkCancellation()` o revisar `Task.isCancelled`. Las APIs del sistema (URLSession, Task.sleep) ya lo hacen automáticamente |
| **Por qué** | No se puede forzar la cancelación desde fuera (no hay `Thread.kill()`). La tarea tiene que tener la oportunidad de limpiar recursos antes de terminar |
| **Cuándo** | Siempre que hagas operaciones largas: bucles de procesamiento, descarga de datos, búsquedas |
| **Código** | `Modules/02_Concurrency/03_TaskCancellation.swift` |

---

### Actor

| | |
|---|---|
| **Qué** | Tipo de referencia que serializa el acceso a su estado — solo una tarea puede ejecutar código dentro del actor a la vez |
| **Cómo** | El compilador genera una "mailbox" implícita. Las llamadas desde fuera del actor hacen `await` para esperar su turno. Internamente, el acceso es siempre sincrónico |
| **Por qué** | Elimina data races sin locks manuales. El compilador verifica el aislamiento en tiempo de compilación (Swift 6) en lugar de explotar en runtime |
| **Cuándo** | Estado compartido entre tareas: caché, contador, gestor de sesión. NO para estado que solo usa una tarea — usar struct o función async normal |
| **Código** | `Modules/02_Concurrency/04_Actors.swift` |

**Trampa crítica — Actor Reentrancy:**
Un actor puede interleave trabajo entre suspension points (`await`). Si lees estado, haces `await`, y luego escribes basándote en lo leído — otro task puede haber modificado el estado en medio. Ver código para ejemplo.

---

### @MainActor

| | |
|---|---|
| **Qué** | Actor global singleton que representa el main thread |
| **Cómo** | Es un `global actor` — un actor especial del que existe exactamente una instancia en toda la app. `@MainActor` en una clase/función garantiza que todo su código corre en el main thread |
| **Por qué** | UIKit y SwiftUI requieren que las actualizaciones de UI sucedan en el main thread. @MainActor hace que el compilador lo garantice, en lugar de ser responsabilidad del programador |
| **Cuándo** | ViewModels, código de UI, cualquier tipo que actualice vistas. Con `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` (Swift 6.2 Approachable Concurrency), es el default del proyecto |

---

### Tipos de Task — cuándo usar cada uno

```
¿Necesitas lanzar trabajo async desde código síncrono?
         │
         ▼
  ¿Pertenece al contexto actual? (UI, actor)
    │ SÍ                    │ NO
    ▼                       ▼
Task { }              Task.detached { }
(hereda actor         (sin actor, sin prioridad,
 y prioridad)          trabajo completamente aislado)

¿Necesitas N tareas en paralelo con resultado?
         │
         ▼
  ¿Conoces el número en tiempo de compilación?
    │ SÍ (2-3 tareas fijas)      │ NO (array, loop)
    ▼                            ▼
async let                   TaskGroup /
                        withThrowingTaskGroup
```

| Tipo               | Hereda actor | Hereda prioridad | Estructurado | Cuándo |
|------|-------------|-----------------|--------------|--------|
| `Task { }`         | ✅ sí | ✅ sí | ❌ no (unstructured) | Lanzar trabajo desde handler de botón, init, etc. |
| `Task.detached { }`| ❌ no | ❌ no | ❌ no | Background processing sin relación con UI ni actor |
| `async let`        | ✅ sí | ✅ sí | ✅ sí | 2-3 operaciones independientes en paralelo, resultado fijo |
| `TaskGroup`        | ✅ sí | ✅ sí | ✅ sí | N operaciones en paralelo (array, número dinámico) |

**`Task { }` vs `Task.detached { }` — la pregunta de entrevista más frecuente:**

```swift
// Desde @MainActor:
Task { }            // corre en @MainActor — puede actualizar UI directamente
Task.detached { }   // corre en el cooperative pool — necesita await MainActor.run { } para UI
```

**`async let` — cuándo:**
```swift
// ✅ Úsalo cuando: sabes exactamente qué operaciones paralelas necesitas
async let user    = fetchUser(id: 1)
async let posts   = fetchPosts(for: 1)
let (u, p) = try await (user, posts)  // espera ambas a la vez
```

**`TaskGroup` — cuándo:**
```swift
// ✅ Úsalo cuando: el número de tareas es dinámico (viene de un array, BD, etc.)
await withThrowingTaskGroup(of: Image.self) { group in
    for url in urls {           // urls puede tener 3 o 3000 elementos
        group.addTask { try await downloadImage(from: url) }
    }
    for try await image in group { images.append(image) }
}
```

**`TaskGroup` vs 500x `Task { }` — por qué importa:**
- 500x `Task { }` → 500 tareas no estructuradas, sin parent, difíciles de cancelar
- `TaskGroup` → estructura: si una falla, el grupo cancela las demás automáticamente.
  El scope garantiza que ninguna tarea vive más que la función que la creó.

| **Código** | `Modules/02_Concurrency/05_StructuredConcurrency.swift` |
|---|---|

---

### Sendable

| | |
|---|---|
| **Qué** | Protocolo que marca un tipo como seguro para cruzar boundaries de concurrencia (pasar entre actores/tasks) |
| **Cómo** | Value types con propiedades Sendable son automáticamente Sendable. Las clases necesitan conformance explícita (generalmente como actor o con `@unchecked Sendable` + lock manual) |
| **Por qué** | En Swift 6 strict concurrency, pasar datos no-Sendable entre actores es un **error de compilación**. Previene data races en tiempo de compilación |
| **Cuándo** | Cualquier tipo que pase entre Tasks o actores. Si ves "error: sending non-Sendable type" en Swift 6, este es el concepto a aplicar |
| **Código** | `Modules/02_Concurrency/06_Sendable.swift` |

**Automáticamente Sendable:** structs y enums cuyos miembros son Sendable · actores · tipos primitivos
**NO Sendable por defecto:** clases (usan `actor`, `struct`, o `@unchecked Sendable` + lock manual)

### AsyncSequence / AsyncStream

| | |
|---|---|
| **Qué** | Versión asíncrona de Sequence: entrega valores uno a uno conforme están disponibles |
| **Cómo** | `for await value in stream { }` — se suspende entre valores, no bloquea. `AsyncStream` es la forma de crear el tuyo propio desde callbacks/delegates |
| **Por qué** | Para streams de datos: bytes de red, notificaciones, sensores. Sin cargar todo en memoria. Alternativa moderna a Combine para streams simples |
| **Cuándo** | Descargas en streaming, WebSockets, sensores, búsqueda en tiempo real. Un solo consumer. Si necesitas múltiples subscribers → Combine |
| **Código** | `Modules/02_Concurrency/07_AsyncSequence.swift` |

---

## 03 · Swift Language Internals

### Value types vs Reference types

| | |
|---|---|
| **Qué** | `struct`/`enum` son value types (copiados en asignación). `class`/`actor` son reference types (compartidos por referencia) |
| **Cómo** | Value types viven en el **stack** (o inline en otros tipos) — sin ARC overhead. Reference types viven en el **heap** — requieren ARC (retain/release) |
| **Por qué** | Value types eliminan bugs de estado compartido (son implícitamente thread-safe para lecturas). Reference types permiten compartir y mutar estado |
| **Cuándo** | `struct` por defecto. `class` cuando necesitas identidad (misma instancia en varios lugares), herencia, o interop con ObjC |

**Truco de entrevista — Copy-on-Write:**
Los tipos de la stdlib (Array, Dictionary, String) son structs pero NO se copian al asignar — comparten el buffer interno hasta que uno de los dos se muta. Entonces se hace la copia. Puedes implementarlo tú mismo con `isKnownUniquelyReferenced`.

---

### ARC (Automatic Reference Counting)

| | |
|---|---|
| **Qué** | Mecanismo del compilador para gestionar la memoria de reference types |
| **Cómo** | El compilador inserta `retain` (incrementa contador) y `release` (decrementa). Cuando el contador llega a 0, se llama `deinit` y se libera memoria |
| **Por qué** | Sin ARC necesitarías `malloc`/`free` manual. ARC es determinístico (a diferencia de GC) — la memoria se libera exactamente cuando el último owner desaparece |
| **Cuándo (weak vs unowned)** | `weak` → la referencia puede ser nil (ciclos donde el target puede desaparecer primero, ej: delegate). `unowned` → garantizas que el target vive al menos tanto como el owner (ej: closure que captura self en un objeto que se destruye al cerrar la vista) |

---

### Protocols — some vs any

| | |
|---|---|
| **Qué** | `some Protocol` = tipo concreto desconocido pero fijo (opaque type). `any Protocol` = cualquier tipo que conforme (existential) |
| **Cómo** | `some` → el compilador conoce el tipo concreto, puede optimizar (static dispatch). `any` → se usa una "existential box" en el heap, dynamic dispatch |
| **Por qué** | `some` es más eficiente y type-safe. `any` permite heterogeneidad en colecciones (`[any Shape]`) |
| **Cuándo** | `some` en return types de funciones/propiedades (SwiftUI `body`). `any` cuando necesitas una colección de tipos heterogéneos o almacenar el protocolo como tipo |

---

## 03 · SwiftUI

### Identidad de Vistas

| | |
|---|---|
| **Qué** | Cómo SwiftUI decide si una vista es la "misma" entre renders o una nueva |
| **Cómo** | **Identidad estructural**: posición en la jerarquía del `body`. **Identidad explícita**: modificador `.id()`. Si la identidad cambia, SwiftUI destruye la vista y crea una nueva (pierde estado) |
| **Por qué** | Es lo que determina si SwiftUI hace una animación de transición o simplemente actualiza propiedades |
| **Cuándo** | Usar `.id()` cuando quieras forzar reconstrucción (ej: resetear un form). Evitar `.id()` innecesario o perderás estado y animaciones |

---

### @Observable vs ObservableObject

| | |
|---|---|
| **Qué** | Dos sistemas de observación de cambios para actualizar vistas |
| **Cómo** | `ObservableObject` (Combine): publica cambios a nivel de objeto — cualquier `@Published` dispara un re-render de toda la vista. `@Observable` (macro): tracking a nivel de **propiedad** — solo re-renderiza las vistas que leen la propiedad que cambió |
| **Por qué** | `@Observable` es más eficiente: granularidad fina, sin Combine, sin `@Published` en cada propiedad |
| **Cuándo** | `@Observable` siempre en proyectos iOS 17+. `ObservableObject` solo en código legacy o si necesitas soporte iOS 16 |

---

## 04 · SwiftData

### @Model

| | |
|---|---|
| **Qué** | Macro que convierte una clase en un modelo persistente de SwiftData |
| **Cómo** | La macro añade conformance a `PersistentModel`, genera un `SchemaProperty` para cada propiedad almacenada, y envuelve los accesos con observation tracking |
| **Por qué** | Elimina el boilerplate de CoreData (NSManagedObject, .xcdatamodel, fetchRequest manual) |
| **Cuándo** | Cualquier tipo que necesite persistencia local. Limitación: solo clases (no structs), herencia limitada |

---

## 05 · Combine

### Publisher / Subscriber

| | |
|---|---|
| **Qué** | Framework reactivo de Apple: los valores fluyen de Publishers a Subscribers a través de operadores |
| **Cómo** | Un `Publisher` emite valores/errores. Un `Subscriber` los recibe. Los operadores (map, filter, flatMap) transforman el stream |
| **Por qué** | Para encadenar transformaciones complejas de streams de datos. Útil cuando async/await se complica (múltiples fuentes, merge, debounce) |
| **Cuándo** | Streams de UI (searchField → debounce → fetch), notificaciones del sistema, KVO wrapping. Para operaciones one-shot prefiere async/await |

---

## 06 · Networking

### URLSession async/await

| | |
|---|---|
| **Qué** | API de red de Apple con soporte nativo async/await desde iOS 15 |
| **Cómo** | `let (data, response) = try await URLSession.shared.data(from: url)` — se suspende hasta tener respuesta, respeta cancelación automáticamente |
| **Por qué** | No necesitas Alamofire ni AFNetworking. URLSession ya hace todo: caché, cookies, auth challenges, redirect handling |
| **Cuándo** | Siempre. Es el único networking que deberías usar en código nuevo |

---

## 07 · Arquitectura

### MVVM moderno (SwiftUI + @Observable)

| | |
|---|---|
| **Qué** | Model-View-ViewModel: la View observa el ViewModel, el ViewModel transforma datos del Model |
| **Cómo** | ViewModel es `@Observable`, la View lee sus propiedades directamente. No hay `@Published`, no hay `sink`. El ViewModel no importa SwiftUI |
| **Por qué** | Separación de responsabilidades: la lógica de negocio es testeable sin UI. La View es declarativa y tonta |
| **Cuándo** | Siempre. La discusión es cuándo añadir más capas (repositorios, use cases) — solo si el proyecto lo justifica |

---

## 08 · Testing

### Swift Testing vs XCTest

| | |
|---|---|
| **Qué** | Swift Testing es el framework moderno de Apple (iOS 16+, Xcode 16+) basado en macros |
| **Cómo** | `@Test func miTest() { #expect(resultado == esperado) }` — sin herencia, sin setUp/tearDown, sin XCTAssert |
| **Por qué** | Sintaxis más clara, mejor reporte de errores, soporte nativo para async, parametrización con `@Test(arguments:)` |
| **Cuándo** | Siempre en proyectos nuevos. XCTest solo para UI tests y proyectos legacy |

---

## 09 · Performance

### Retain cycles

| | |
|---|---|
| **Qué** | Dos objetos se retienen mutuamente → ninguno llega a 0 retains → memory leak |
| **Cómo** | ClassA tiene una closure que captura ClassA → ciclo. Romper con `[weak self]` en la capture list |
| **Por qué** | ARC no puede detectar ciclos (a diferencia de GC con mark-and-sweep). Son memory leaks permanentes |
| **Cuándo usar weak vs unowned** | `weak` cuando `self` puede ser nil cuando la closure se ejecute. `unowned` cuando garantizas que `self` vive al menos tanto como la closure (más raro, más peligroso) |

---

> Este documento es una referencia viva — se actualiza con cada módulo completado.
> Para práctica real, ver el fichero de código de cada concepto.
