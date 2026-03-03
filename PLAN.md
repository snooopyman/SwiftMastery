# SwiftMastery — Plan de Módulos
> Objetivo: nivel experto en Swift para entrevistas senior en scale-ups / startups
> Stack: Swift 6.2 · iOS 26+ · SwiftUI · SwiftData · strict concurrency completo
> Formato: teoría comentada en código + ejercicios "tú explicas, yo corrijo"

---

## Progreso general
- 🔴 Pendiente · 🟡 En progreso · 🟢 Completado

| Módulo | Estado | Ficheros |
|--------|--------|---------|
| 01 · Concurrencia Moderna | 🟡 En progreso | `Modules/01_Concurrency/` |
| 02 · Swift Language Internals | 🔴 Pendiente | `Modules/02_Language/` |
| 03 · SwiftUI Avanzado | 🔴 Pendiente | `Modules/03_SwiftUI/` |
| 04 · SwiftData | 🔴 Pendiente | `Modules/04_SwiftData/` |
| 05 · Combine | 🔴 Pendiente | `Modules/05_Combine/` |
| 06 · Networking | 🔴 Pendiente | `Modules/06_Networking/` |
| 07 · Arquitectura | 🔴 Pendiente | `Modules/07_Architecture/` |
| 08 · Testing | 🔴 Pendiente | `Modules/08_Testing/` |
| 09 · Performance & Debug | 🔴 Pendiente | `Modules/09_Performance/` |

---

## Módulo 01 · Concurrencia Moderna
> Área más evaluada en entrevistas senior. Cambios radicales de GCD → Swift 6.

- [ ] `01_AsyncAwait.swift` — Suspension points · cooperative thread pool · ejecución secuencial por defecto
- [ ] `02_Tasks.swift` — Task.init vs Task.detached · herencia de actor · prioridades · task locals
- [ ] `03_TaskCancellation.swift` — Cancelación cooperativa · checkCancellation · withTaskCancellationHandler
- [ ] `04_Actors.swift` — Actor isolation · @MainActor · actor reentrancy (trampa clásica)
- [ ] `05_StructuredConcurrency.swift` — async let · TaskGroup · withThrowingTaskGroup
- [ ] `06_Sendable.swift` — Sendable · @Sendable · @unchecked Sendable · qué verifica Swift 6
- [ ] `07_AsyncSequence.swift` — AsyncStream · AsyncSequence · for await · backpressure

**Preguntas clave de entrevista:**
- ¿Cuántos threads usa el cooperative thread pool?
- ¿Qué diferencia hay entre Task.init y Task.detached?
- ¿Qué es actor reentrancy y cuándo es un bug?
- ¿Por qué Swift 6 convierte warnings de concurrencia en errores?
- ¿Cuándo async let vs TaskGroup?

---

## Módulo 02 · Swift Language Internals
> "Explícame cómo funciona ARC" — pregunta garantizada en cualquier entrevista senior.

- [ ] `01_ValueVsReference.swift` — Stack vs heap · copy-on-write · cuándo usar struct vs class
- [ ] `02_ARC.swift` — Retain/release · retain cycles · weak vs unowned · cuándo usar cada uno
- [ ] `03_Protocols.swift` — Protocol witnesses · associated types · PAT · existentials (any) vs generics (some)
- [ ] `04_Generics.swift` — Generics avanzados · where clauses · primary associated types · type erasure
- [ ] `05_PropertyWrappers.swift` — Implementar property wrappers desde cero · @State por dentro
- [ ] `06_ResultBuilders.swift` — ViewBuilder · result builders custom · cómo funciona SwiftUI body
- [ ] `07_Macros.swift` — Swift macros · @Observable por dentro · cuándo crear macros custom

**Preguntas clave:**
- ¿Qué es copy-on-write y cómo lo implementarías?
- ¿Cuándo usas `any Protocol` vs `some Protocol`?
- ¿Qué problema resuelven los generics que los protocolos solos no resuelven?
- ¿Cómo funciona @Observable internamente?

---

## Módulo 03 · SwiftUI Avanzado
> No basta con hacer vistas. Un senior sabe cómo el diff engine de SwiftUI funciona.

- [ ] `01_ViewIdentity.swift` — Identidad estructural vs explícita · cómo SwiftUI decide qué re-renderizar
- [ ] `02_StateAndBinding.swift` — @State · @Binding · @Environment · @Bindable · por qué son property wrappers
- [ ] `03_Observable.swift` — @Observable vs ObservableObject · cómo observation tracking funciona
- [ ] `04_Layout.swift` — Layout protocol · ViewThatFits · containerRelativeFrame · GeometryReader
- [ ] `05_Navigation.swift` — NavigationStack · NavigationPath · programmatic navigation · deep links
- [ ] `06_Performance.swift` — Equatable views · draw regions · qué re-renderiza y por qué
- [ ] `07_CustomModifiers.swift` — ViewModifier · ButtonStyle · custom containers con @ViewBuilder

**Preguntas clave:**
- ¿Cuándo se recrea una View vs cuándo se actualiza?
- ¿Por qué `AnyView` es problemático para performance?
- ¿Qué diferencia hay entre @State y @Observable?
- ¿Cómo evitarías renders innecesarios en una lista grande?

---

## Módulo 04 · SwiftData
> Reemplaza CoreData. Un senior debe saber ambos y explicar cuándo migrar.

- [ ] `01_Model.swift` — @Model · @Attribute · @Relationship · cómo funciona la macro
- [ ] `02_Context.swift` — ModelContainer · ModelContext · autosave · contexts en background
- [ ] `03_Queries.swift` — @Query · FetchDescriptor · Predicate · SortDescriptor
- [ ] `04_Migrations.swift` — VersionedSchema · SchemaMigrationPlan · migraciones ligeras vs pesadas
- [ ] `05_SwiftDataVsCoreData.swift` — Comparativa · cuándo usar cada uno · interop

---

## Módulo 05 · Combine
> Muchos proyectos aún usan Combine. Un senior debe leerlo y entenderlo aunque prefiera async/await.

- [ ] `01_Publishers.swift` — Publisher · Subscriber · operadores esenciales
- [ ] `02_Operators.swift` — map · flatMap · combineLatest · merge · switchToLatest
- [ ] `03_Subjects.swift` — PassthroughSubject · CurrentValueSubject · cuándo usarlos
- [ ] `04_CombineVsAsync.swift` — Cuándo Combine sigue siendo mejor que async/await

---

## Módulo 06 · Networking
> URLSession async/await · Codable avanzado · manejo de errores en red.

- [ ] `01_URLSession.swift` — URLSession con async/await · data(from:) · download · upload
- [ ] `02_Codable.swift` — Codable custom · CodingKeys · encode/decode manual · snake_case
- [ ] `03_ErrorHandling.swift` — Estrategias de retry · timeout · error mapping
- [ ] `04_Caching.swift` — URLCache · estrategias de caché · offline first

---

## Módulo 07 · Arquitectura
> El senior no solo escribe código — diseña sistemas mantenibles.

- [ ] `01_MVVM.swift` — MVVM moderno con @Observable · separación de responsabilidades
- [ ] `02_DependencyInjection.swift` — DI sin frameworks · @Environment para DI en SwiftUI
- [ ] `03_CleanArchitecture.swift` — Use cases · repository pattern · cuándo es overkill
- [ ] `04_ErrorPropagation.swift` — Domain errors · mapping · Result vs throws

---

## Módulo 08 · Testing
> Un senior que no sabe testear no es senior.

- [ ] `01_SwiftTesting.swift` — @Test · @Suite · #expect · #require · diferencias con XCTest
- [ ] `02_AsyncTesting.swift` — Testear código async · confirmaciones · timeouts
- [ ] `03_Mocking.swift` — Mocking con protocolos vs closures · sin frameworks
- [ ] `04_UITesting.swift` — XCUITest · accesibilidad para tests

---

## Módulo 09 · Performance & Debug
> Instruments es el arma secreta del senior. Saber leer un trace es diferenciador.

- [ ] `01_Instruments.swift` — Time Profiler · Allocations · Leaks · cómo leer resultados
- [ ] `02_MemoryLeaks.swift` — Retain cycles en closures · [weak self] · cuándo es necesario
- [ ] `03_MainThreadHangs.swift` — Detectar trabajo en main thread · Main Thread Checker
- [ ] `04_SwiftUIPerformance.swift` — Rendering performance · overdraw · animaciones eficientes

---

## Recursos de referencia
- `THEORY.md` — Qué · Cómo · Por qué · Cuándo (referencia rápida)
- `INTERVIEWS.md` — Preguntas reales de entrevista con respuestas técnicas detalladas _(próximamente)_
