# Módulo 12 · AI-Assisted Development — Trabajar con Claude al máximo nivel

> **Premisa:** Claude no es un buscador mejorado ni un autocompletado glorificado.
> Es un senior engineer en tu equipo. La calidad del output depende directamente
> de la calidad del contexto que le das. Este módulo es sobre cómo hablar su idioma.

---

## 1. Estructura de proyecto para Claude (adaptada a Xcode)

La estructura que ves en proyectos web (con `src/`) no aplica directamente a Xcode.
Aquí está la adaptación correcta para proyectos iOS/Swift:

```
MiApp/
│
├── CLAUDE.md                          ← reglas de este proyecto concreto
├── MiApp.xcodeproj/
│
├── MiApp/                             ← código fuente principal
│   ├── Features/
│   │   ├── Auth/
│   │   │   └── CLAUDE.md             ← (opcional) reglas específicas de Auth
│   │   │                               útil si Auth tiene restricciones únicas
│   │   │                               (ej: "nunca logges tokens", "usa Keychain siempre")
│   │   ├── Home/
│   │   └── Settings/
│   ├── Shared/
│   │   └── DesignSystem/
│   └── PLAN.md                        ← roadmap vivo del proyecto
│
├── MiAppTests/
│   └── CLAUDE.md                      ← (opcional) "usa Swift Testing, no XCTest"
│
└── .claude/
    ├── settings.json                  ← permisos, hooks de automatización
    └── skills/
        ├── new-screen/
        │   └── SKILL.md              ← /new-screen NombreVista
        ├── review/
        │   └── SKILL.md              ← /review (code review de los cambios actuales)
        └── release-notes/
            └── SKILL.md              ← /release-notes
```

### Jerarquía de CLAUDE.md — cómo se aplican

Claude lee los CLAUDE.md en cascada: global → proyecto → carpeta actual.
Cada nivel puede añadir reglas o sobreescribir las del nivel superior.

```
~/.claude/CLAUDE.md                    ← reglas globales (tus Apple Dev Guidelines)
    ↓
MiApp/CLAUDE.md                        ← reglas de este proyecto
    ↓
MiApp/Features/Auth/CLAUDE.md          ← reglas de esta carpeta (más específico gana)
```

**Cuándo crear un CLAUDE.md por carpeta:**
- La carpeta tiene restricciones de seguridad específicas (Auth, Payments)
- Tiene convenciones distintas al resto del proyecto
- Es un módulo con su propio contrato de API interno

---

## 2. CLAUDE.md — el archivo más importante que puedes crear

Un CLAUDE.md de proyecto bien escrito elimina el 80% de las correcciones que harías.

### Qué INCLUIR siempre

```markdown
# MiApp — CLAUDE.md

## Stack
- Swift 6.2, iOS 18+ deployment target
- SwiftUI + SwiftData + Swift Testing
- Strict concurrency completo (no GCD, no callbacks)
- Sin librerías de terceros

## Arquitectura
- MVVM: Views son pasivas, ViewModels son @Observable
- Features/ = cada carpeta es un módulo independiente
- Shared/ = componentes reutilizables entre features

## Convenciones de código
- Nombres de Views: siempre acaban en "View" (HomeView, ProfileView)
- Nombres de ViewModels: acaban en "ViewModel" (HomeViewModel)
- Colores/fuentes: siempre desde el DesignSystem, nunca hardcoded
- Comentarios: en español, explicando el POR QUÉ no el QUÉ

## Lo que NUNCA hacer
- No usar DispatchQueue — siempre async/await
- No usar UserDefaults directamente — usar el wrapper AppStorage o el servicio Settings
- No añadir dependencias externas sin discutirlo primero
- No romper compilación en Swift 6 strict — cero warnings

## Contexto de negocio
- La app es [descripción breve]
- Los usuarios son [quién los usa]
- El flujo crítico es [flujo que nunca puede fallar]
```

### Qué NO poner en CLAUDE.md

- Cosas obvias que Claude ya sabe (Swift básico, SwiftUI básico)
- Información que cambia frecuentemente (versiones de dependencies, estado de features)
  → eso va en PLAN.md o comentarios en código
- Reglas que ya están en tu CLAUDE.md global (no duplicar)
- Documentación de la app para usuarios — eso es README.md

### Señal de que tu CLAUDE.md necesita una regla nueva

Cada vez que corrijas a Claude dos veces por el mismo error → añade esa regla al CLAUDE.md.
Si dices "te he dicho que no uses UserDefaults directamente" más de una vez,
esa instrucción debe estar en el archivo, no en la conversación.

---

## 3. Cómo dar contexto efectivo — la fórmula de los 3 elementos

El output de Claude es proporcional a la calidad del contexto que recibes.
Todo buen contexto tiene 3 elementos:

```
QUÉ quieres  +  POR QUÉ  +  RESTRICCIONES
```

### Ejemplos: malo vs bueno

**❌ Mal contexto — vago, sin propósito, sin restricciones:**
```
"añade autenticación a la app"
```
Claude asume, improvisa, y probablemente te da algo que no quieres.

**✅ Buen contexto:**
```
"Quiero añadir autenticación con Apple Sign In (no email/password).
El flujo es: LoginView → Apple auth → si ok, HomeView; si error, mostrar alert.
Las credenciales van a Keychain usando nuestro wrapper existente en Shared/Keychain.
Sigue el patrón MVVM que usamos en Features/Home como referencia."
```

---

**❌ Mal contexto — pide demasiado de golpe:**
```
"rediseña toda la app con el nuevo design system y además arregla los bugs de concurrencia"
```
Dos tareas distintas, contexto mezclado, resultado mediocre en ambas.

**✅ Buen contexto — una tarea a la vez:**
```
"Primero: quiero migrar el DesignSystem a tokens de color propios
(tengo los colores definidos en el PLAN.md sección 4.2).
Empecemos solo con los colores de fondo, sin tocar tipografía ni spacing todavía."
```

---

**❌ Mal contexto — sin referencia al código real:**
```
"el viewmodel no actualiza la vista"
```

**✅ Buen contexto — con archivo + síntoma + lo que ya intentaste:**
```
"En HomeViewModel.swift (línea ~45), la propiedad `items` no dispara re-render
en HomeView aunque el array cambia. Ya verifiqué que el ViewModel está marcado
con @Observable. El patrón es idéntico al de ProfileViewModel que SÍ funciona.
¿Qué diferencia puede haber?"
```

### La técnica del "archivo como contexto"

Antes de pedir algo complejo, dale el archivo relevante a Claude:

```
"Lee HomeViewModel.swift y ProfileView.swift.
Ahora quiero añadir paginación al listado de la HomeView siguiendo exactamente
el mismo patrón que ProfileView usa para su listado."
```

Esto es mucho más efectivo que explicar el patrón de palabra.

---

## 4. Cómo formular tareas según su tipo

### Bug — el formato diagnóstico

```
Archivo: [NombreArchivo.swift, línea aproximada si la sabes]
Síntoma: [qué ves que está mal, exactamente]
Comportamiento esperado: [qué debería pasar]
Lo que ya intenté: [para no repetir caminos muertos]
Contexto: [cuándo ocurre — solo en ciertos dispositivos, solo en iOS 18, etc.]
```

### Feature nueva — el formato de contrato

```
Feature: [nombre]
Pantallas afectadas: [lista]
Flujo de usuario: [paso a paso desde el tap inicial hasta el resultado]
Datos: [qué modelo, de dónde vienen, cómo se persisten]
Referencia de patrón: [file.swift que ya hace algo similar]
Lo que NO quiero: [restricciones explícitas]
```

### Refactoring — el formato de objetivo

```
Objetivo: [por qué refactorizar — no es cosmético, tiene un motivo]
Alcance: [qué archivos tocar, qué NO tocar]
Contrato a mantener: [qué interfaz pública no puede cambiar]
Tests existentes: [hay tests que deben seguir pasando]
```

### Explicación de concepto — el formato de nivel

```
"Explícame [concepto] como si supiera [X pero no Y].
Concretamente no entiendo [aspecto específico].
¿Puedes usar nuestro código en [archivo] como ejemplo real?"
```

Usar código propio del proyecto como ejemplo es mucho más efectivo
que ejemplos abstractos — ancla el concepto a algo concreto que ya conoces.

### Diseño de arquitectura — el formato de constraints

```
"Necesito diseñar [sistema].
Constraints: [limitaciones técnicas o de negocio]
No quiero usar: [tecnologías o patrones a evitar]
Escala esperada: [usuarios, datos, equipos]
Dame tres opciones con pros/contras antes de recomendar una."
```

Pedir múltiples opciones antes de la recomendación te da comprensión real
de las trade-offs, no solo la solución final.

---

## 5. Plan Mode — cuándo y cómo usarlo

Plan Mode (`/plan` o Shift+Tab dos veces) hace que Claude piense y planifique
antes de escribir código. Es el equivalente a "diseña antes de implementar".

### Cuándo ACTIVAR Plan Mode

| Situación | Por qué |
|-----------|---------|
| Feature que toca 5+ archivos | Sin plan, Claude puede tomar decisiones inconsistentes entre archivos |
| Refactoring de arquitectura | El orden importa — un plan te permite validarlo antes |
| Debugging de un problema no obvio | Claude puede explorar varias hipótesis sin escribir código prematuro |
| Decisión de diseño importante | El plan es el documento de decisión |
| No estás seguro de cómo atacar algo | El plan te enseña el enfoque antes de comprometerte |

### Cuándo NO necesitas Plan Mode

- Cambio en un solo archivo (<30 líneas)
- Bug con causa obvia
- Añadir un test
- Cambios de UI menores

### Cómo leer y validar un plan

Claude te presentará el plan antes de ejecutar. **No lo apruebes automáticamente.**
Pregúntate:

1. ¿El orden de los pasos tiene sentido? ¿Podría el paso 3 bloquear al 2?
2. ¿Ha identificado los archivos correctos? ¿Se está perdiendo alguno?
3. ¿Las trade-offs que menciona son las que me importan a mí?
4. ¿El alcance es el que pedí o se está pasando?

Si algo no cuadra, corrígelo ANTES de aprobar. Un buen plan ejecutado mal
es mejor que un plan ejecutado literalmente pero incorrecto en el diseño.

---

## 6. Extended Thinking — cuándo necesitas más reflexión

Extended Thinking activa un "chain of thought" más profundo antes de responder.
Útil para problemas donde la primera respuesta obvia puede ser incorrecta.

### Cuándo activarlo

- **Debugging de concurrencia:** data races, actor reentrancy, deadlocks ocultos
- **Decisiones de arquitectura con consecuencias a largo plazo**
- **Optimización de performance compleja** (Instruments, allocation patterns)
- **Problemas con múltiples causas posibles** donde necesitas descartar hipótesis
- **Trade-offs entre approaches** donde los detalles importan

### Cómo pedirlo en tu prompt

```
"Piensa detenidamente en todas las implicaciones antes de responder.
[tu pregunta]"
```

o simplemente activar el modo "extended thinking" en la UI de Claude Code.

### Cuándo NO vale la pena

- Preguntas con respuesta directa y conocida
- Implementaciones de patrones estándar (no hay trade-off real)
- Tareas mecánicas (renombrar, reformatear)

Extended thinking tiene coste en latencia. Úsalo cuando el problema lo merece.

---

## 7. Comandos útiles en Claude Code

| Comando | Qué hace | Cuándo usarlo |
|---------|----------|---------------|
| `/clear` | Resetea el contexto de la conversación | Cuando cambias de tarea completamente — contexto viejo puede contaminar |
| `/compact` | Comprime la conversación larga manteniendo lo esencial | Conversaciones largas que empiezan a ralentizarse |
| `/review` | Code review de los cambios actuales | Antes de hacer commit |
| `/commit` | Crea un commit con mensaje generado | Cuando terminas una unidad de trabajo |
| `/plan` | Entra en Plan Mode | Ver sección 5 |
| `/cost` | Muestra el coste de tokens de la sesión | Para entender qué conversaciones son más costosas |
| `/help` | Muestra todos los comandos disponibles | — |

### El ciclo de trabajo recomendado

```
1. Abre Claude Code en la raíz del proyecto Xcode
2. Describe la tarea con el formato correcto (sección 4)
3. Si es compleja → /plan antes de aprobar
4. Revisa el código generado (no lo aceptes ciego)
5. /review antes del commit
6. /commit con mensaje descriptivo
7. Si cambias de contexto → /clear
```

---

## 8. Skills — automatizar tareas que repites

Un Skill es un prompt reutilizable que puedes invocar con `/nombre-skill`.
Es como crear un "comando custom" para tareas recurrentes.

### Estructura

```
.claude/skills/
└── new-screen/
    ├── SKILL.md          ← las instrucciones (obligatorio)
    └── template.swift    ← (opcional) template de referencia
```

### Skill sugerido para Xcode: new-screen

`.claude/skills/new-screen/SKILL.md`:
```yaml
---
name: new-screen
description: Crea una nueva pantalla SwiftUI con su ViewModel siguiendo las convenciones del proyecto. Invocar con /new-screen NombrePantalla
disable-model-invocation: true
---

Crea una nueva pantalla SwiftUI para: $ARGUMENTS

1. Lee Features/Home/ como referencia de estructura y convenciones
2. Crea Features/$ARGUMENTS/$ARGUMENTSView.swift — View pasiva, sin lógica
3. Crea Features/$ARGUMENTS/$ARGUMENTSViewModel.swift — @Observable, lógica aquí
4. El ViewModel recibe dependencias por init (no crea sus propias)
5. Sigue exactamente las convenciones de nombrado del CLAUDE.md del proyecto
6. No añadas navegación — eso lo gestiona quien llama a esta pantalla
```

### Skill sugerido: review

`.claude/skills/review/SKILL.md`:
```yaml
---
name: review
description: Code review de los cambios actuales contra las convenciones del proyecto
disable-model-invocation: true
---

## Cambios actuales
- Diff: !`git diff HEAD`
- Archivos modificados: !`git status --short`

Haz code review de estos cambios verificando:

1. ¿Hay violaciones de concurrencia? (GCD, callbacks @escaping sin justificación)
2. ¿El ViewModel es @Observable y no ObservableObject?
3. ¿Las Views son pasivas? (sin lógica de negocio)
4. ¿Algún color/fuente hardcodeado en lugar del DesignSystem?
5. ¿Hay warnings de Swift 6 strict concurrency?
6. ¿Los nombres siguen las convenciones (View, ViewModel, suffixes)?
7. ¿Se puede simplificar sin perder claridad?

Para cada problema: archivo, línea, qué está mal, cómo corregirlo.
```

### Skill sugerido: release-notes

`.claude/skills/release-notes/SKILL.md`:
```yaml
---
name: release-notes
description: Genera release notes desde el último tag para App Store Connect
disable-model-invocation: true
---

## Commits desde el último release
- Último tag: !`git describe --tags --abbrev=0`
- Commits: !`git log $(git describe --tags --abbrev=0)..HEAD --oneline`

Genera release notes para App Store Connect:
1. Agrupa por tipo: Novedades / Mejoras / Correcciones
2. Lenguaje para usuarios finales (no técnico)
3. Máximo 4000 caracteres
4. Formato: texto plano, sin markdown (App Store no lo renderiza)
5. Tono: conciso, orientado al usuario, positivo
```

### Cuándo crear un Skill

Regla práctica: si ejecutas el mismo tipo de tarea 3+ veces en el mismo proyecto,
merece un Skill.

---

## 9. Hooks — automatización en respuesta a eventos

Los hooks corren comandos de shell automáticamente cuando Claude hace algo.
Para Xcode/Swift, hay dos hooks especialmente útiles.

Los hooks van en `.claude/settings.json`:

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          {
            "type": "command",
            "command": "if [[ \"$CLAUDE_TOOL_INPUT_file_path\" == *.swift ]]; then swift-format format --in-place \"$CLAUDE_TOOL_INPUT_file_path\" 2>/dev/null; fi"
          }
        ]
      }
    ],
    "Notification": [
      {
        "matcher": "idle_prompt",
        "hooks": [
          {
            "type": "command",
            "command": "afplay /System/Library/Sounds/Glass.aiff"
          }
        ]
      }
    ]
  }
}
```

### Hook 1: auto-format con swift-format

**Qué hace:** cada vez que Claude edita un .swift, lo formatea automáticamente.
**Prerequisito:** `brew install swift-format`
**Valor:** nunca más "oye, no sigues el estilo del proyecto" — se fuerza automáticamente.

### Hook 2: notificación sonora cuando Claude termina

**Qué hace:** reproduce un sonido cuando Claude está esperando tu input.
**Valor:** puedes hacer otras cosas mientras Claude trabaja — el sonido te avisa.
macOS tiene estos sonidos en `/System/Library/Sounds/`: Glass, Ping, Pop, etc.

### Tipos de eventos disponibles

| Evento | Cuándo ocurre |
|--------|---------------|
| `PreToolUse` | Antes de que Claude use una herramienta (puede bloquearlo) |
| `PostToolUse` | Después de que Claude use una herramienta |
| `Notification` | Cuando Claude envía una notificación (idle, permission, etc.) |

**PreToolUse útil para protección:**
```json
{
  "matcher": "Edit",
  "hooks": [
    {
      "type": "command",
      "command": "if [[ \"$CLAUDE_TOOL_INPUT_file_path\" == *\"*.xcodeproj/*\"* ]]; then echo 'BLOCK: no editar archivos xcodeproj directamente'; exit 1; fi"
    }
  ]
}
```

---

## 10. Preguntas para proyectos NUEVOS

Antes de escribir una sola línea de código en un proyecto nuevo con Claude,
responde estas preguntas en el CLAUDE.md. Cuantas más respondas, mejor el output.

### Sobre el producto
1. ¿Qué hace la app en una frase? ¿Para quién es?
2. ¿Cuál es el flujo crítico que nunca puede fallar?
3. ¿Cuántos usuarios esperamos? ¿Online-first o offline-first?

### Sobre el stack técnico
4. ¿iOS mínimo? ¿Solo iPhone o también iPad/Mac?
5. ¿Persistencia: SwiftData, CoreData, o solo en memoria?
6. ¿Autenticación? ¿Qué método (Apple, email, biometría)?
7. ¿Networking: REST, GraphQL, WebSockets?
8. ¿Notificaciones push?

### Sobre la arquitectura
9. ¿MVVM, TCA, o algo propio? ¿Por qué ese, no otro?
10. ¿Cómo fluyen los datos? ¿Dónde vive el estado global?
11. ¿Cómo se inyectan las dependencias?
12. ¿Cómo se estructura por features o por capas (layers)?

### Sobre las convenciones
13. ¿Qué nombrado de archivos y tipos? ¿Qué sufijos?
14. ¿Comentarios en qué idioma?
15. ¿Qué NO debe entrar nunca en el código? (hardcodes, ciertos patrones)

### La pregunta más importante de todas
16. "¿Qué decisiones de arquitectura ya tomaste que NO están abiertas a debate?"
    Esto le dice a Claude qué puede sugerir cambiar y qué debe respetar.

---

## 11. Preguntas para proyectos AVANZADOS (en marcha)

### Para debugging de un bug difícil
```
1. ¿En qué condición exacta ocurre? ¿Siempre o intermitente?
2. ¿En qué dispositivo/OS/versión se reproduce?
3. ¿Hay un crash log o solo comportamiento inesperado?
4. ¿Cuándo empezó? ¿Qué cambió en ese commit?
5. ¿Qué ya descartaste como causa?
```
→ Dale estas respuestas a Claude antes de mostrarle el código.
   Ahorras 3 rondas de "y ¿cuándo ocurre exactamente?"

### Para una refactorización
```
1. ¿Por qué ahora? ¿Qué problema concreto resuelve?
2. ¿Qué contrato público debe mantenerse igual?
3. ¿Hay tests que sirvan como red de seguridad?
4. ¿Cuál es el alcance? ¿Hasta dónde llega el cambio?
```

### Para optimización de performance
```
1. ¿Qué métrica exacta quieres mejorar? (tiempo de launch, FPS, memoria)
2. ¿Tienes datos de Instruments? (adjunta la traza si puedes)
3. ¿En qué dispositivo se nota más el problema?
4. ¿Cuál es la mejora mínima aceptable? ("el launch debe bajar de 2s a 1.5s")
```

### Para diseño de una feature compleja
```
1. "Dame 3 enfoques distintos para implementar X. Con pros, contras y trade-offs."
   → No pidas "la mejor solución" — pide opciones primero.

2. "¿Qué casos edge no estoy considerando en este diseño?"
   → Claude identifica los huecos antes de que sean bugs.

3. "¿Qué asumo en este diseño que podría ser falso?"
   → La pregunta más poderosa para validar arquitectura.
```

---

## 12. El contrato de conversación — cómo colaboramos mejor

### El formato "yo explico, tú corriges"

El formato que usamos en este proyecto de estudio es deliberado:
tú explicas con tus propias palabras → yo corrijo y completo.

**Por qué es superior a "explícame X":**
- Te fuerza a intentar articular el concepto → revela exactamente dónde está el gap
- La corrección es quirúrgica — solo lo que está mal, no todo desde cero
- El esfuerzo activo fija el conocimiento mejor que leer una explicación pasiva
- En entrevistas te pedirán exactamente esto: explicar con tus palabras

**Cómo usarlo en proyectos reales:**
```
"Creo que el problema es X porque Y. ¿Es correcto? ¿Me falta algo?"
"Mi plan es hacer A → B → C. ¿Ves algún problema con este enfoque?"
"Entiendo que @Observable funciona así: [tu explicación]. ¿Correcto?"
```

### Cuándo pedir validación vs cuándo pedir la solución

**Pide validación cuando:**
- Ya tienes una hipótesis o solución parcial
- Quieres asegurarte de que no te estás perdiendo algo
- Estás aprendiendo y quieres verificar tu comprensión

**Pide la solución cuando:**
- El problema está fuera de tu conocimiento actual (no tendrías cómo empezar)
- Estás bajo presión de tiempo y el aprendizaje no es el objetivo ahora
- Es una tarea mecánica sin valor de aprendizaje

### La regla del "por qué antes del cómo"

Siempre que Claude te dé una solución, pregunta:
```
"¿Por qué este enfoque y no [alternativa obvia]?"
```

Esto tiene dos beneficios:
1. Te da la comprensión real, no solo el código
2. A veces Claude reconsiderará y dará una respuesta mejor

---

## 13. Errores comunes que degradan los resultados

### ❌ Error 1: Conversaciones demasiado largas sin /clear

Después de ~50 mensajes, el contexto se llena y Claude empieza a "olvidar"
las instrucciones anteriores o a hacer referencias incorrectas.

**Fix:** `/clear` cuando cambias de tarea. El CLAUDE.md persiste entre sesiones,
la conversación no.

### ❌ Error 2: Pedir demasiado en un mensaje

```
"arregla los bugs, añade tests, refactoriza el ViewModel, y actualiza el README"
```
Claude lo hará todo pero ninguna parte con el nivel de atención que merece.

**Fix:** una tarea = un mensaje. Si necesitas varias cosas, hazlas en secuencia.

### ❌ Error 3: Aprobar código sin leerlo

Claude puede cometer errores. No son frecuentes, pero ocurren — especialmente
en código que involucra concurrencia, lógica de negocio compleja, o edge cases.

**Fix:** Siempre lee el diff antes de aceptar. En Plan Mode, lee el plan completo.
Trátalo como un PR de un compañero: confías en él, pero lo revisas igual.

### ❌ Error 4: No dar feedback cuando algo está mal

Si Claude hace algo incorrecto y simplemente vuelves a pedir sin corregirlo,
cometerá el mismo error en el siguiente intento.

**Fix:** Corrige explícito y añade la regla al CLAUDE.md si va a volver a ocurrir.
```
"Eso no es correcto porque [razón]. La restricción es [regla].
En el futuro, cuando veas X, debes hacer Y."
```

### ❌ Error 5: Usar Claude como buscador

"¿Cómo se usa NavigationStack?" es una búsqueda. La documentación oficial
es más precisa y Claude puede tener información desactualizada.

Claude es poderoso para **razonamiento**: "¿Por qué mi NavigationPath no actualiza
la vista aunque lo modifico correctamente?" — eso es un problema, no una búsqueda.

### ❌ Error 6: No anclar al código real del proyecto

```
❌ "¿Cuál es la mejor forma de implementar paginación en SwiftUI?"
✅ "Mira cómo HomeViewModel carga los items. Quiero añadir paginación.
    ¿Cuál es la forma más limpia de hacerlo manteniendo el patrón actual?"
```

La segunda pregunta obtiene una respuesta 10x más útil porque está contextualizada.

---

## 14. Cheatsheet rápida — la tarjeta de referencia

```
ANTES DE PEDIR:
  · ¿Tengo el contexto mínimo? (QUÉ + POR QUÉ + restricciones)
  · ¿Es complejo? → /plan primero
  · ¿Cambié de tarea? → /clear

AL FORMULAR:
  · Una tarea por mensaje
  · Menciona el archivo y línea si sabes
  · Di qué ya intentaste (en bugs)
  · Referencia código existente como ejemplo de patrón

AL RECIBIR:
  · Lee el código — no lo aceptes ciego
  · Si no entiendes algo, pregunta "¿por qué no alternativa X?"
  · Si está mal, corrígelo y añade la regla al CLAUDE.md

COMANDOS FRECUENTES:
  /plan   → antes de cambios grandes
  /review → antes de commit
  /commit → para commits descriptivos
  /clear  → al cambiar de contexto

SEÑALES DE QUE TU CLAUDE.MD NECESITA ACTUALIZACIÓN:
  · Has corregido el mismo error 2 veces
  · Claude hace algo que "obviamente no debería hacer"
  · Onboardeaste una decisión de arquitectura nueva
```

---

## 15. Preguntas de entrevista — AI-assisted development

Las empresas senior preguntan cada vez más sobre esto:

- **"¿Cómo usas AI en tu flujo de trabajo de desarrollo?"**
  → La respuesta buena: describe cómo das contexto, cómo validas el output,
    cuándo lo usas y cuándo no. No "genero código con IA".

- **"¿Cómo garantizas la calidad del código generado por AI?"**
  → Code review igual que cualquier PR, tests, comprensión del output.
    El hecho de que lo generó AI no exime de revisión.

- **"¿Qué no delegarías a AI?"**
  → Decisiones de arquitectura sin revisión, código de seguridad/auth sin auditoría,
    lógica de negocio crítica sin tests, nada que no entiendas.

- **"¿Cómo evitas que AI introduzca deuda técnica?"**
  → CLAUDE.md con convenciones claras, review sistemático, /review antes de commit,
    rechazo activo de código que no entiendes aunque "funcione".
```
