# SwiftMastery

Proyecto de estudio para alcanzar nivel **senior en Swift / iOS** — orientado a entrevistas en scale-ups y startups.

## Stack

- Swift 6.2 · Xcode 26 · iOS 18+
- SwiftUI · SwiftData · Swift Testing
- Strict Concurrency completo (cero GCD)
- Sin librerías de terceros

## Estructura

```
SwiftMastery/
├── Modules/
│   ├── 00_Foundations/        — Proceso, threads, stack vs heap, Run Loop
│   ├── 01_TypeSystem/         — Struct vs Class, ARC, Enums, Copy-on-Write
│   ├── 02_Concurrency/        — async/await, Tasks, Actors, Sendable, AsyncSequence
│   ├── 03_ProtocolsGenerics/  — Protocols, Generics, some vs any, Property Wrappers, Macros
│   ├── 04_SwiftUI/            — View Identity, State, Observable, Layout, Navigation, Performance
│   ├── 05_SwiftData/          — Model, Context, Queries, Migrations
│   ├── 06_Combine/            — Publishers, Operators, Subjects, Combine vs async
│   ├── 07_Networking/         — URLSession, Codable, Error Handling, Caching
│   ├── 08_Architecture/       — MVVM, DI, Clean Architecture, Error Propagation
│   ├── 09_Testing/            — Swift Testing, Async Testing, Mocking, UI Testing
│   ├── 10_Performance/        — Instruments, Memory Leaks, Main Thread, SwiftUI perf
│   ├── 11_DesignSystem/       — Liquid Glass (iOS 26)
│   └── 12_AIAssistedDev/      — Claude Code, Specs-Driven Development, Project Setup
├── PLAN.md                    — Roadmap completo con checklist de progreso
├── THEORY.md                  — Referencia teórica de todos los conceptos
└── SWIFT_REFERENCE.md         — Tutorial completo módulos 00–12 (junior + entrevistas senior)
```

## Formato de estudio

Cada archivo de módulo contiene:
1. **Teoría comentada** — qué es, cómo funciona, por qué existe
2. **Ejercicios** — del nivel ⭐⭐ al ⭐⭐⭐⭐
3. **Respuestas** — al final del archivo como comentarios

El formato de trabajo es **"yo explico, tú corriges"**: el estudiante explica el concepto con sus propias palabras y se corrige lo que esté incompleto o incorrecto.

