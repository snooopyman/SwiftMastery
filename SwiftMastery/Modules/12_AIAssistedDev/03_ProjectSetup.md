# Setup de Proyecto con Claude — El Flujo Completo

> **Este es el fichero de entrada.** Lee esto primero.
> Los módulos 01 y 02 son la referencia detallada.
> Este módulo es el "¿por dónde empiezo?" con flujos concretos y preguntas reales.

---

## Flujo A — Proyecto NUEVO (solo tienes la idea)

```
┌─────────────────────────────────────────────────────────┐
│  FASE 0 · Antes de abrir Xcode                          │
│                                                         │
│  1. Responde el Cuestionario de Proyecto (sección 3)    │
│  2. Crea CLAUDE.md con las respuestas                   │
│  3. Decide arquitectura (sección 4 — no over-engineeres)│
│                                                         │
├─────────────────────────────────────────────────────────┤
│  FASE 1 · Primer día con Claude                         │
│                                                         │
│  4. `claude` en la raíz del proyecto                    │
│  5. "Critica mi CLAUDE.md. ¿Qué falta o es ambiguo?"   │
│  6. Corrige el CLAUDE.md con el feedback                │
│  7. Escribe el spec de la feature 1 (plantilla módulo 2)│
│  8. "Critica este spec antes de implementar"            │
│  9. Itera el spec hasta que no haya preguntas abiertas  │
│                                                         │
├─────────────────────────────────────────────────────────┤
│  FASE 2 · Implementación                                │
│                                                         │
│  10. "Impleméntalo. Si algo es ambiguo, para y pregunta"│
│  11. /review antes de cualquier commit                  │
│  12. /commit                                            │
│                                                         │
├─────────────────────────────────────────────────────────┤
│  FASE 3 · Cada feature siguiente                        │
│                                                         │
│  → Vuelve al paso 7 para cada feature nueva            │
│  → El CLAUDE.md se actualiza si cambia algo de base     │
└─────────────────────────────────────────────────────────┘
```

---

## Flujo B — Proyecto EXISTENTE (app que ya tienes)

```
┌─────────────────────────────────────────────────────────┐
│  FASE 0 · Dar contexto del proyecto                     │
│                                                         │
│  1. Responde el Cuestionario de Proyecto Existente      │
│     (sección 5 — es distinto al de proyecto nuevo)      │
│  2. Crea CLAUDE.md con las respuestas                   │
│  3. Documenta decisiones ya tomadas en                  │
│     .claude/specs/decisions/ (ver módulo 2)             │
│                                                         │
├─────────────────────────────────────────────────────────┤
│  FASE 1 · Calibración inicial (una sola vez)            │
│                                                         │
│  4. `claude` en la raíz del proyecto                    │
│  5. "Lee el proyecto. Dime cómo entiendes:              │
│      · La arquitectura general                          │
│      · El flujo de datos                                │
│      · Las convenciones de código"                      │
│  6. Corriges lo que malinterprete → actualizas CLAUDE.md│
│                                                         │
├─────────────────────────────────────────────────────────┤
│  FASE 2 · Trabajo normal desde aquí                     │
│                                                         │
│  7. Cada tarea nueva → mini spec (aunque sea 10 líneas) │
│  8. "Critica este spec" → itera                         │
│  9. Implementa → /review → /commit                      │
│                                                         │
│  El CLAUDE.md evoluciona: cada decisión nueva que       │
│  tomes, añádela. Claude la respetará en la próxima      │
│  sesión automáticamente.                                │
└─────────────────────────────────────────────────────────┘
```

---

## Flujo C — Cada sesión diaria (proyecto en marcha)

```
`claude` en la raíz
    ↓
Claude lee automáticamente:
  · ~/.claude/CLAUDE.md        (Apple Dev Guidelines globales)
  · ./CLAUDE.md                (reglas de este proyecto)
  · ~/.claude/memory/MEMORY.md (memoria de conversaciones anteriores)
  · .claude/settings.json      (hooks, permisos)
  · .claude/skills/            (tus comandos custom disponibles)
    ↓
TÚ defines la tarea del día:
  "Hoy quiero implementar [X]. El contexto es [Y]."
    ↓
Si es algo no trivial → spec antes de implementar
Si es algo pequeño   → directamente con buen contexto
```

**No necesitas decirle a Claude que lea nada. Es automático al arrancar.**

---

## Sección 3 · Cuestionario para Proyecto NUEVO

Copia estas preguntas, respóndelas tú, y pégalas a Claude con:
> "Con estas respuestas, genera el CLAUDE.md del proyecto y dime qué información falta."

### Bloque A — El producto

```
1. ¿Qué hace la app en una frase? (sin tecnicismos)

2. ¿Para quién es? Describe al usuario real.
   (no "usuarios en general" — sé específico)

3. ¿Cuál es EL flujo más importante?
   El flujo que si falla, la app no sirve para nada.

4. ¿Es un proyecto personal/side project, una startup, o trabajo para cliente?

5. ¿Hay deadline real o es open-ended?
```

### Bloque B — El alcance

```
6. ¿Cuántas pantallas/features tiene la v1?
   (lista aproximada)

7. ¿Hay backend propio, API de terceros, o es todo local?

8. ¿Necesita autenticación? ¿Qué método?
   (Apple Sign In / email / biometría / ninguna)

9. ¿Hay datos que persisten entre sesiones?
   Si sí: ¿qué tipo y cuánto volumen aproximado?

10. ¿Notificaciones push? ¿Widgets? ¿Apple Watch?
    ¿iPad? ¿Mac (Catalyst o nativa)?
```

### Bloque C — El equipo y el tiempo

```
11. ¿Trabajas solo o hay más developers?

12. ¿Cuánto tiempo puedes dedicarle por semana?

13. ¿Es un proyecto para aprender, para lanzar, o para monetizar?
    (afecta a cuánta arquitectura necesitas realmente)
```

### Bloque D — Lo que ya sabes

```
14. ¿Qué parte técnica te da más respeto o incertidumbre?

15. ¿Hay alguna decisión de arquitectura que ya tienes clara?
    ¿Y alguna que estés dudando?
```

---

## Sección 4 · Arquitectura según tamaño — no over-engineeres

El error más común: usar Clean Architecture en una app de 3 pantallas.
El resultado: más boilerplate que producto, y no aprendes nada de negocio.

### Tier 1 — Nano (prototipo / side project simple)

**Cuándo:** 1-4 pantallas, solo tú, objetivo de aprender o validar una idea rápido.

```swift
// Sin ViewModel separado. La View tiene @State local y llama servicios directamente.
// Sin protocolos. Sin repositorios. Sin capas.

struct WordListView: View {
    @State private var words: [Word] = []
    @Query private var savedWords: [Word]  // SwiftData directo en View

    var body: some View { ... }
}
```

**Carpetas:**
```
MiApp/
├── Models/
├── Views/
└── Services/      ← networking, si lo hay
```

**No uses:** ViewModels, repositorios, protocolos de DI, coordinators.
**Usa:** `@State`, `@Query`, `@Environment`, llamadas directas a servicios.

---

### Tier 2 — Small (app real pero simple)

**Cuándo:** 4-8 pantallas, solo tú o máximo 2 devs, lanzar algo real.

```swift
// ViewModel por pantalla, @Observable, sin protocolos todavía.
// Servicios concretos, no abstraídos con protocolo.

@Observable
final class WordListViewModel {
    var words: [Word] = []
    private let apiService = WordAPIService()  // concreto, no protocolo

    func loadWords() async { ... }
}
```

**Carpetas:**
```
MiApp/
├── Features/
│   ├── WordList/
│   │   ├── WordListView.swift
│   │   └── WordListViewModel.swift
│   └── Settings/
├── Models/
├── Services/
└── DesignSystem/
```

**No uses:** Clean Architecture, Use Cases, repositorios abstractos, DI container.
**Usa:** MVVM simple, `@Observable`, servicios concretos, `@Environment` para DI básica.

---

### Tier 3 — Medium (app con equipo o con tests serios)

**Cuándo:** 8+ pantallas, 2+ devs, necesitas tests unitarios reales, el proyecto durará meses.

```swift
// ViewModel depende de protocolos → testeable con mocks.
// Repositorios para abstraer persistencia/red.

@Observable
final class WordListViewModel {
    private let repository: WordRepositoryProtocol  // protocolo → inyectable

    init(repository: WordRepositoryProtocol = WordRepository()) { ... }
}
```

**Carpetas:**
```
MiApp/
├── Features/
│   └── WordList/
│       ├── WordListView.swift
│       └── WordListViewModel.swift
├── Domain/
│   ├── Models/
│   └── Repositories/     ← protocolos aquí
├── Data/
│   ├── Repositories/     ← implementaciones aquí
│   └── Services/
└── Shared/
    └── DesignSystem/
```

**No uses:** Use Cases como capa separada (a menos que la lógica de negocio sea compleja), Coordinators si NavigationStack es suficiente.
**Usa:** MVVM + protocolos, repositorios, `@Environment` para DI, Swift Testing.

---

### Tier 4 — Large (producto de empresa / equipo grande)

**Cuándo:** equipo de 3+ devs, módulos independientes, CI/CD, compliance, largo plazo.

Full Clean Architecture: Use Cases, Repositories con protocolo, DI container, módulos SPM separados, coordinators, etc.

**Señal de que necesitas este tier:** si lees "Use Cases" y "DI container" y te parece razonable, no excesivo. Si te parece excesivo, probablemente no lo necesitas.

---

### El árbol de decisión

```
¿Cuántas pantallas tiene la v1?
│
├─ 1-4 → Tier 1 (Nano) — ni ViewModels
│
├─ 4-8 → Tier 2 (Small) — MVVM sin protocolos
│
├─ 8-15 → ¿Hay tests serios o equipo?
│          ├─ No → Tier 2
│          └─ Sí → Tier 3 (Medium)
│
└─ 15+ → Tier 3 o 4 según equipo y complejidad de negocio
```

**Regla de oro:** empieza un tier por debajo de lo que crees necesitar.
Subir de Tier 2 a Tier 3 es un refactor de horas. Haber sobre-arquitectado desde el principio
es deuda que no puedes devolver fácilmente.

---

## Sección 5 · Cuestionario para Proyecto EXISTENTE

Diferente al de proyecto nuevo — aquí ya hay decisiones tomadas que hay que documentar.

Copia y responde, luego:
> "Con estas respuestas, genera el CLAUDE.md del proyecto y las ADRs de las decisiones ya tomadas."

### Bloque A — Lo que ya existe

```
1. ¿Cuántas pantallas/features tiene la app ahora?

2. ¿Cuál es la arquitectura actual?
   (aunque sea "no tengo arquitectura clara" — eso es información útil)

3. ¿Qué stack de persistencia usas?
   (SwiftData / CoreData / UserDefaults / Keychain / otro)

4. ¿Hay networking? ¿Qué API y con qué librería o patrón?

5. ¿Hay tests? ¿Qué framework? ¿Cuánta cobertura aproximada?
```

### Bloque B — Las decisiones ya tomadas

```
6. ¿Qué decisiones de arquitectura tomaste que NO están abiertas a debate?
   (ej: "usamos SwiftData y no volvemos a CoreData")

7. ¿Hay librerías de terceros? ¿Cuáles y por qué están ahí?
   (para que no te sugiera eliminarlas sin saber por qué están)

8. ¿Hay partes del código que sabes que están mal pero no vas a tocar ahora?
   (para que no te las refactorice sin pedirlo)

9. ¿Hay deuda técnica conocida? ¿Cuál es la más urgente?
```

### Bloque C — El estado actual del proyecto

```
10. ¿Qué quieres mejorar/añadir primero?

11. ¿Hay algo que no funciona bien y no has podido arreglar?

12. ¿El proyecto tiene CLAUDE.md ya? ¿Y tests? ¿Y specs?
    (para saber el punto de partida real)
```

---

## Template de CLAUDE.md generado (para copiar y rellenar)

```markdown
# [NombreApp] — CLAUDE.md

## El producto
[Una frase. Qué hace. Para quién.]

## Stack
- Swift 6.2, iOS [X]+ deployment target
- SwiftUI + [SwiftData / CoreData / ninguno]
- [Con / Sin] networking ([URLSession con async/await / ninguno])
- Concurrencia: async/await siempre. Nunca GCD ni callbacks.
- Sin librerías de terceros [o: excepto [X] porque [razón]]

## Arquitectura — Tier [1/2/3]
[Descripción en 2-3 líneas de cómo fluyen los datos y quién tiene qué responsabilidad]

## Convenciones
- Views: siempre terminan en "View"
- ViewModels: siempre terminan en "ViewModel" [o: no hay ViewModels (Tier 1)]
- Comentarios en español, explicando el POR QUÉ
- Colores/fuentes: siempre desde DesignSystem/, nunca hardcoded [si aplica]

## Reglas absolutas (NUNCA hacer)
- No usar DispatchQueue — siempre async/await
- [regla específica del proyecto]
- [regla específica del proyecto]

## Contexto de negocio
- Flujo crítico: [el flujo que no puede fallar nunca]
- Usuarios: [quiénes son]
- [cualquier restricción de negocio relevante]

## Lo que está fuera de alcance ahora
[Features o refactors que existen pero no se tocan en esta fase]
```

---

## Cuándo actualizar el CLAUDE.md

El CLAUDE.md no es un documento que escribes una vez. Es vivo.

**Actualízalo cuando:**
- Tomas una decisión de arquitectura nueva
- Adoptas o eliminas una convención
- Descubres una "zona prohibida" (código que no se toca sin discutir)
- Corriges a Claude dos veces por lo mismo → esa corrección va al CLAUDE.md

**Señal de CLAUDE.md desactualizado:**
Claude sugiere algo que ya decidiste no hacer.
Cuando pase: corrígelo y añade la regla. No lo corrijas solo en el chat.
