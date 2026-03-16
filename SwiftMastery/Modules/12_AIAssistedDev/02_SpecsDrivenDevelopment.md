# Specs-Driven Development con Claude

> **La idea central:**
> Si le das a Claude un spec claro, Claude implementa exactamente lo que quieres.
> Si le das a Claude una descripción vaga, Claude implementa lo que *él interpreta*.
> Los bugs de interpretación son los más caros de arreglar.

---

## Por qué los specs son lo más importante

Existe un malentendido común sobre trabajar con Claude:
la gente cree que el valor está en que Claude escriba código rápido.

El valor real está en que Claude puede **razonar sobre tu spec antes de escribir una sola línea**.

Imagina contratar a un arquitecto. No le dices "construye una casa" y te vas.
Le das los planos, él los revisa, te señala los problemas, y solo entonces construye.

Claude es ese arquitecto. Pero solo funciona así si le das los planos.

### El ciclo sin specs (lo que hace la mayoría)

```
Idea vaga → Claude implementa → no es lo que querías → corriges → ciclos infinitos
```

### El ciclo con specs

```
Idea → Spec → Claude critica el spec → spec mejorado → Claude implementa → ✅
```

La diferencia crítica: **los problemas se encuentran en el spec, no en el código.**
Corregir un spec cuesta 5 minutos. Corregir código mal arquitectado cuesta horas.

---

## Los 4 tipos de specs en desarrollo iOS

### 1. Feature Spec — qué hace la feature

El más común. Define el comportamiento de una feature antes de implementarla.

### 2. Architecture Spec — cómo está construida

Documenta decisiones de diseño: qué patrón, por qué, qué trade-offs se aceptaron.
Es el documento que responde "¿por qué hicimos esto así?" en 6 meses.

### 3. Interface Spec — el contrato de una API interna

Para protocolos, servicios, o módulos que otros van a consumir.
Define la interfaz pública antes de implementar los detalles internos.

### 4. Test Spec — qué se verifica y cómo

Lista de casos a probar antes de escribir los tests.
Equivalente a TDD pero a nivel de razonamiento, no de código.

---

## Plantilla universal de Feature Spec

Copia esta plantilla en `.claude/specs/nombre-feature.md` antes de implementar:

```markdown
# Spec: [Nombre de la Feature]

## Resumen
[Una frase que cualquier persona del equipo entiende]

## Problema que resuelve
[Por qué existe esta feature. Sin esto, ¿qué no puede hacer el usuario?]

## Comportamiento esperado

### Flujo principal (happy path)
1. El usuario hace X
2. El sistema responde con Y
3. El usuario ve Z

### Flujos alternativos
- Si el usuario no tiene conexión → [comportamiento]
- Si el servidor devuelve error → [comportamiento]
- Si el usuario cancela a medias → [comportamiento]

## Casos edge
- [ ] ¿Qué pasa si el array está vacío?
- [ ] ¿Qué pasa si hay 10.000 elementos?
- [ ] ¿Qué pasa si el usuario repite la acción mientras está en curso?
- [ ] ¿Qué pasa si el usuario rota el dispositivo a mitad?
- [ ] ¿Funciona sin conexión? ¿Qué estado se muestra?

## Datos

### Modelo
```swift
// Qué structs/classes necesita esta feature
struct NombreModelo {
    // campos
}
```

### Fuente de datos
- ¿De dónde vienen? (API, SwiftData, memoria)
- ¿Con qué frecuencia se actualizan?
- ¿Se persisten? ¿Cuánto tiempo?

### Navegación
- Entry points: ¿desde dónde se llega a esta pantalla?
- Exit points: ¿a dónde puede ir el usuario desde aquí?

## Restricciones técnicas
- [ ] ¿Hay límites de performance? (ej: debe cargar en < 1s)
- [ ] ¿Hay requisitos de accesibilidad específicos?
- [ ] ¿Hay restricciones de privacidad? (datos que no pueden loguearse)
- [ ] ¿Debe funcionar en iOS 18 mínimo o hay algo más reciente?

## Criterios de aceptación
- [ ] [Condición verificable 1] — ¿cómo lo compruebo?
- [ ] [Condición verificable 2]
- [ ] [Condición verificable 3]

## Lo que esta feature NO hace
[Explícito es mejor que implícito. Lista lo que queda fuera del alcance.]

## Preguntas abiertas
- [ ] [Duda 1 que necesita respuesta antes de implementar]
- [ ] [Duda 2]
```

---

## El flujo completo: Spec → Critique → Implement → Verify

### Paso 1: Escribe el spec (tú)

Abre `.claude/specs/feature-X.md` y rellena la plantilla.
No tiene que ser perfecto — tiene que ser honesto sobre lo que sabes y lo que no.

**Las preguntas abiertas y los casos edge incompletos son información valiosa.**
No finjas que lo tienes todo resuelto.

### Paso 2: Pide a Claude que critique el spec (Claude)

```
Lee este spec: [ruta al spec]

Actúa como un senior iOS engineer revisando este spec antes de implementarlo.
Identifica:
1. Casos edge que no he considerado
2. Ambigüedades que llevarían a implementaciones distintas según quien lo lea
3. Conflictos con la arquitectura existente (lee CLAUDE.md y [archivos relevantes])
4. Preguntas que deberías responder antes de escribir código
5. Dependencias con otras partes del sistema que no he mencionado

NO implementes nada todavía. Solo analiza el spec.
```

### Paso 3: Itera el spec con las observaciones (tú + Claude)

Claude señalará problemas. Algunas serán decisiones tuyas ("sí, acepto ese trade-off").
Otras revelarán huecos reales que necesitas rellenar.

Actualiza el spec hasta que esté limpio.

**Señal de que el spec está listo:** Claude ya no tiene preguntas críticas sobre él.

### Paso 4: Implementa desde el spec (Claude)

```
El spec está en [ruta]. Impleméntalo.
Arquitectura de referencia: [archivo similar que ya existe]
Si encuentras algo en el spec que sea ambiguo o incompleto, para y pregunta
antes de asumir.
```

La instrucción "para y pregunta" es crítica. Sin ella, Claude asume.
Con ella, Claude te devuelve el control en los puntos de decisión.

### Paso 5: Verifica contra el spec (Claude)

```
Revisa la implementación en [archivos] contra el spec en [ruta].
Para cada criterio de aceptación del spec, dime:
- ✅ Implementado correctamente
- ⚠️ Implementado parcialmente (qué falta)
- ❌ No implementado (dónde está el gap)
```

Esto convierte el spec en un test de aceptación informal.

---

## Ejemplo real: Spec de una feature de favoritos

```markdown
# Spec: Favoritos de vocabulario

## Resumen
El usuario puede marcar palabras como favoritas y acceder a ellas en una lista dedicada.

## Problema que resuelve
El usuario aprende 50 palabras pero quiere repasar solo las 10 que se le olvidan.
Actualmente no hay forma de filtrar por "las que más necesito repasar".

## Comportamiento esperado

### Flujo principal
1. En cualquier WordCard, el usuario pulsa el icono de corazón
2. El icono cambia a estado "lleno" instantáneamente (optimistic update)
3. La palabra aparece en la pestaña "Favoritos"
4. Si el usuario vuelve a pulsar, se quita de favoritos (toggle)

### Flujos alternativos
- Sin conexión: el toggle funciona localmente. Al volver online, sincroniza.
- Error de persistencia: el icono vuelve al estado anterior, se muestra toast de error.

## Casos edge
- [ ] ¿Qué pasa si el usuario marca favorito muy rápido dos veces? → debe quedar en el estado final, no hacer doble toggle
- [ ] ¿Qué pasa si tiene 0 favoritos? → pantalla de empty state con CTA para explorar
- [ ] ¿Se sincronizan entre dispositivos? → sí, vía iCloud (SwiftData + CloudKit)
- [ ] ¿Se borran los favoritos al hacer logout? → no, son del dispositivo

## Datos

### Modelo
```swift
// Añadir al modelo Word existente en Shared/Models/Word.swift
extension Word {
    var isFavorite: Bool  // persistido en SwiftData
    var favoritedAt: Date?
}
```

### Fuente de datos
- SwiftData con CloudKit sync
- La lista de favoritos se obtiene via @Query con predicado `isFavorite == true`
- Ordenado por `favoritedAt` descendente

### Navegación
- Entry: desde cualquier WordCard (in-context)
- Entry: desde HomeView → tab "Favoritos"
- No hay exit específico — es una lista, navega igual que el resto

## Restricciones técnicas
- El toggle debe ser instantáneo visualmente (<16ms) — no puede esperar a SwiftData
- La pantalla de favoritos debe soportar listas de hasta 500 palabras sin lag

## Criterios de aceptación
- [ ] El toggle es instantáneo y persiste entre reinicios de app
- [ ] La lista de favoritos se ordena por fecha de marcado (más reciente primero)
- [ ] El empty state aparece cuando no hay favoritos
- [ ] Funciona offline y sincroniza al volver online

## Lo que esta feature NO hace
- No hay "colecciones" ni carpetas de favoritos (eso es v2)
- No hay stats de cuántas veces se marcó como favorito
- No se pueden exportar favoritos

## Preguntas abiertas
- [ ] ¿El límite de favoritos es infinito o hay un máximo?
- [ ] ¿El widget de home debe mostrar favoritos o palabras aleatorias?
```

---

## Architecture Spec — para decisiones que importan

Cuando tomas una decisión de arquitectura que afecta a todo el proyecto,
documéntala en `.claude/specs/decisions/NombreDecision.md`.

Estas son las ADRs (Architecture Decision Records) adaptadas a nuestro stack.

```markdown
# ADR: [Nombre de la decisión]
Fecha: [fecha]
Estado: Aceptada / En revisión / Reemplazada por [otra]

## Contexto
¿Qué problema nos llevó a tomar esta decisión?

## Opciones consideradas

### Opción A: [nombre]
**Pros:** ...
**Contras:** ...

### Opción B: [nombre]
**Pros:** ...
**Contras:** ...

## Decisión
Elegimos [opción] porque [razones concretas].

## Consecuencias
- ✅ [qué se gana]
- ⚠️ [qué se acepta como trade-off]
- ❌ [qué se cierra con esta decisión]

## Cuándo revisitar esta decisión
[condiciones que harían que esta decisión ya no sea válida]
```

**Por qué esto importa con Claude:**
Cuando Claude trabaje en código relacionado con esta decisión, puede leer el ADR
y no sugerirte que "migres a CoreData" o que "uses Combine aquí" —
porque el ADR explica por qué tomaste la decisión opuesta.

---

## Interface Spec — el contrato antes del código

Para cualquier protocolo o servicio que expongas a otros módulos,
define el contrato antes de implementarlo.

```markdown
# Interface Spec: WordRepository

## Responsabilidad
Acceso a los datos de palabras. Oculta si vienen de red, SwiftData, o caché.

## Interfaz pública

```swift
protocol WordRepository {
    func fetchAll() async throws -> [Word]
    func fetch(id: UUID) async throws -> Word
    func save(_ word: Word) async throws
    func delete(id: UUID) async throws
    func search(query: String) async throws -> [Word]
}
```

## Contratos implícitos
- `fetchAll()` devuelve palabras ordenadas por `createdAt` descendente
- `search()` con query vacío equivale a `fetchAll()`
- `delete()` falla silenciosamente si el id no existe (no lanza error)
- Todas las operaciones son thread-safe — pueden llamarse desde cualquier contexto

## Lo que NO hace
- No gestiona favoritos (eso es FavoriteRepository)
- No hace network directamente (eso es WordAPIService)
- No cachea — eso lo decide el caller

## Implementaciones previstas
- `SwiftDataWordRepository` (producción)
- `InMemoryWordRepository` (tests)
```

Cuando le pidas a Claude implementar `SwiftDataWordRepository`,
le das este spec y obtiene exactamente el contrato correcto.

---

## Estructura de carpetas para specs

```
.claude/
└── specs/
    ├── features/
    │   ├── favoritos.md
    │   ├── onboarding.md
    │   └── notificaciones.md
    ├── decisions/
    │   ├── 001-swiftdata-vs-coredata.md
    │   ├── 002-mvvm-vs-tca.md
    │   └── 003-single-repo-vs-monorepo.md
    └── interfaces/
        ├── WordRepository.md
        └── AuthService.md
```

Los specs en `.claude/` son visibles para Claude automáticamente cuando trabaja
en el proyecto. No necesitas mencionarlos explícitamente en cada mensaje.

---

## Cuándo escribir un spec (y cuándo no)

### ✅ Escribe un spec cuando:
- La feature toca más de 3 archivos
- Hay trade-offs de diseño que necesitan ser explícitos
- Otro developer (o tú en 3 meses) necesitará entender la decisión
- Hay casos edge que no tienes todos claros
- Es una feature con lógica de negocio no trivial

### ❌ No necesitas spec para:
- Cambios de UI menores (ajusta este padding, cambia este color)
- Bugs con causa y solución obvia
- Refactors mecánicos sin cambio de comportamiento
- Añadir un test a algo que ya existe

La regla práctica: **si Claude podría implementarlo de 3 formas distintas
y todas serían "correctas" — necesitas un spec que cierre esa ambigüedad.**

---

## Errores comunes en specs

### ❌ El spec describe la implementación, no el comportamiento

```markdown
# MAL
"Usar un LazyVStack con ForEach para renderizar los items..."

# BIEN
"La lista debe renderizar hasta 500 items sin lag perceptible.
La implementación concreta queda a criterio del implementador."
```

El spec describe **qué** y los criterios de aceptación. El **cómo** lo decide
la implementación (que puede ser Claude).

### ❌ Los criterios de aceptación no son verificables

```markdown
# MAL
- [ ] La app debe ser rápida
- [ ] El diseño debe ser bonito

# BIEN
- [ ] La lista carga en menos de 500ms en un iPhone 12
- [ ] Los colores siguen el sistema de tokens definido en DesignSystem/Colors.swift
```

Si no puedes comprobar si un criterio se cumple, no es un criterio — es un deseo.

### ❌ Las preguntas abiertas se dejan como preguntas abiertas

Un spec con preguntas sin responder es un spec incompleto.
Si no sabes la respuesta, esa es tu tarea antes de implementar — no durante.

**El spec es el contrato. Un contrato con cláusulas abiertas no es un contrato.**

### ❌ El spec no se actualiza cuando cambia la implementación

El spec es documentación viva. Si durante la implementación descubres que
un caso edge tiene una solución mejor que la especificada, actualiza el spec.

**Al final, el spec debe reflejar lo que se construyó, no lo que se planeó construir.**

---

## La pregunta más poderosa que puedes hacerle a Claude sobre un spec

```
"¿Qué asumo en este spec que podría ser falso?"
```

Esta pregunta hace que Claude piense como un adversario del spec —
buscando los supuestos implícitos que podrían derribar el diseño.

Ejemplos de lo que podría encontrar:
- "Asumes que el usuario solo puede estar en una pantalla a la vez,
  pero con Stage Manager en iPad pueden tener dos instancias abiertas"
- "Asumes que la sync de iCloud es instantánea, pero puede tardar segundos o minutos"
- "Asumes que `fetchAll()` devuelve pocas palabras, pero en un año puede ser 10.000"

Estos supuestos ocultos son los bugs del futuro. Mejor encontrarlos en el spec.
