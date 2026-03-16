// =============================================================================
// MÓDULO 03 · Protocolos & Generics — Property Wrappers
// =============================================================================
// THEORY.md → sección "Property Wrappers"
// Prerequisito: 04_Generics.swift
// Nivel: Intermedio → Senior
// =============================================================================

import Foundation


// MARK: - ¿QUÉ ES UN PROPERTY WRAPPER?
//
// Un property wrapper añade comportamiento automático a una propiedad.
// En lugar de repetir la misma lógica en cada propiedad que la necesita,
// la encapsulas una vez y la reutilizas con @NombreWrapper.
//
// @State, @Binding, @Published, @AppStorage, @UserDefault — todos son
// property wrappers. Cuando los usas en SwiftUI, no es magia:
// es exactamente el mecanismo que vamos a implementar desde cero aquí.


// MARK: - CONCEPTO 1: Property wrapper básico

@propertyWrapper
struct Clamped<T: Comparable> {
    private var value: T
    private let range: ClosedRange<T>

    // wrappedValue es OBLIGATORIO — es el valor que se lee/escribe al usar la propiedad
    var wrappedValue: T {
        get { value }
        set { value = min(max(newValue, range.lowerBound), range.upperBound) }
    }

    init(wrappedValue: T, _ range: ClosedRange<T>) {
        self.range = range
        self.value = min(max(wrappedValue, range.lowerBound), range.upperBound)
    }
}

struct Player {
    @Clamped(0...100) var health: Int = 100
    @Clamped(0...10)  var level: Int = 1
}

func demoPropertyWrapper() {
    var player = Player()
    player.health = 150  // se clampea a 100
    player.health = -10  // se clampea a 0
    print(player.health) // 0
}

// El compilador transforma @Clamped en:
//   private var _health = Clamped(wrappedValue: 100, 0...100)
//   var health: Int {
//       get { _health.wrappedValue }
//       set { _health.wrappedValue = newValue }
//   }


// MARK: - CONCEPTO 2: projectedValue — el $ de los property wrappers

// projectedValue es OPCIONAL. Se accede con $ delante del nombre de la propiedad.
// @State usa $state para devolver un Binding.
// @Published usa $publisher para devolver un Publisher.

@propertyWrapper
struct Logged<T> {
    private var value: T
    private(set) var history: [T] = []  // esto será el projectedValue

    var wrappedValue: T {
        get { value }
        set {
            history.append(value)  // guarda el valor anterior
            value = newValue
        }
    }

    // projectedValue — accesible con $nombrePropiedad
    var projectedValue: [T] { history }

    init(wrappedValue: T) {
        self.value = wrappedValue
    }
}

struct Settings {
    @Logged var theme: String = "light"
}

func demoProjectedValue() {
    var settings = Settings()
    settings.theme = "dark"
    settings.theme = "system"

    print(settings.theme)   // "system" — wrappedValue
    print(settings.$theme)  // ["light", "dark"] — projectedValue (history)
}


// MARK: - CONCEPTO 3: @UserDefault — property wrapper práctico

// Uno de los property wrappers más útiles en apps reales:

@propertyWrapper
struct UserDefault<T> {
    let key: String
    let defaultValue: T

    var wrappedValue: T {
        get { UserDefaults.standard.object(forKey: key) as? T ?? defaultValue }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

struct AppPreferences {
    @UserDefault(key: "isDarkMode", defaultValue: false)
    var isDarkMode: Bool

    @UserDefault(key: "fontSize", defaultValue: 14)
    var fontSize: Int

    @UserDefault(key: "username", defaultValue: "")
    var username: String
}

// Sin el wrapper, cada propiedad necesitaría su propio get/set con UserDefaults.
// Con el wrapper: una línea por propiedad, sin repetición.


// MARK: - CONCEPTO 4: @State por dentro (simplificado)

// @State en SwiftUI funciona así internamente:

@propertyWrapper
struct SimpleState<T> {
    private var value: T
    private let onChange: ((T) -> Void)?  // notifica a SwiftUI del cambio

    var wrappedValue: T {
        get { value }
        nonmutating set {
            // nonmutating porque el almacenamiento real está en el heap de SwiftUI
            // (no en el struct de la View)
            onChange?(newValue)
        }
    }

    // projectedValue devuelve un Binding — accesible con $property
    var projectedValue: SimpleState<T> { self }

    init(wrappedValue: T, onChange: ((T) -> Void)? = nil) {
        self.value = wrappedValue
        self.onChange = onChange
    }
}

// La razón de `nonmutating set` es que la View en SwiftUI es un struct,
// y @State NO almacena el valor en el struct — lo almacena en el heap
// gestionado por SwiftUI. Por eso mutar @State no requiere mutating.


// MARK: - CONCEPTO 5: Property wrappers con init personalizado

// Puedes controlar el init para admitir diferentes formas de uso:

@propertyWrapper
struct Trimmed {
    private var value: String

    var wrappedValue: String {
        get { value }
        set { value = newValue.trimmingCharacters(in: .whitespaces) }
    }

    init(wrappedValue: String) {
        self.value = wrappedValue.trimmingCharacters(in: .whitespaces)
    }
}

struct Form {
    @Trimmed var name: String = "  Juan  "  // se guarda como "Juan"
    @Trimmed var email: String = ""
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: enum PropWrappers
// =============================================================================

enum PropWrappers {

    // MARK: EJ 1 — ⭐⭐ ¿Qué hace el compilador?
    // Escribe la expansión manual de este código (sin @Clamped):

    struct Enemy {
        @Clamped(0...100) var shield: Int = 50
    }

    // ¿Cómo lo generaría el compilador sin el property wrapper?


    // MARK: EJ 2 — ⭐⭐⭐ Implementa @Validated
    // Crea un property wrapper que rechace valores que no pasen una validación.
    // Si el nuevo valor no es válido, mantiene el valor anterior.

    @propertyWrapper
    struct Validated<T> {
        private var value: T
        let validate: (T) -> Bool

        var wrappedValue: T {
            get { value }
            set { if validate(newValue) { value = newValue } }
        }

        init(wrappedValue: T, validate: @escaping (T) -> Bool) {
            self.value = wrappedValue
            self.validate = validate
        }
    }


    // MARK: EJ 3 — ⭐⭐⭐ projectedValue
    // ¿Qué imprime este código?

    @propertyWrapper
    struct Doubled {
        var wrappedValue: Int
        var projectedValue: Int { wrappedValue * 2 }
    }

    struct Model {
        @Doubled var count: Int = 5
    }

    static func ej3() {
        let m = Model()
        print(m.count)   // ¿?
        print(m.$count)  // ¿?
    }


    // MARK: EJ 4 — ⭐⭐⭐ @Published simplificado
    // @Published en Combine notifica a los suscriptores cuando el valor cambia.
    // Implementa una versión simplificada con un closure de notificación.

    @propertyWrapper
    struct Observable<T> {
        private var value: T
        var onChange: ((T) -> Void)?

        var wrappedValue: T {
            get { value }
            set {
                value = newValue
                onChange?(newValue)
            }
        }

        var projectedValue: Self { self }  // para acceder con $

        init(wrappedValue: T) {
            self.value = wrappedValue
        }
    }


    // MARK: EJ 5 — ⭐⭐⭐⭐ Senior: limitaciones de property wrappers
    // ¿En qué situaciones NO puedes usar un property wrapper?
    // Menciona al menos 3 limitaciones reales.

}


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1: Expansión manual de @Clamped(0...100) var shield: Int = 50:
//
//   private var _shield = Clamped<Int>(wrappedValue: 50, 0...100)
//   var shield: Int {
//       get { _shield.wrappedValue }
//       set { _shield.wrappedValue = newValue }
//   }
//
// EJ 2: Validated implementado arriba.
//        Uso: @Validated(validate: { $0.count > 3 }) var password: String = ""
//        Si el nuevo password tiene ≤ 3 caracteres, se ignora el cambio.
//
// EJ 3: m.count   → 5  (wrappedValue)
//        m.$count  → 10 (projectedValue = wrappedValue * 2)
//
// EJ 4: Observable implementado arriba.
//        Para usar onChange necesitarías acceso al projectedValue (var mutable).
//        Esta es una simplificación — @Published real usa Combine internamente.
//
// EJ 5: Limitaciones de property wrappers:
//   1. No en let stored properties de protocolos
//      (los protocolos no pueden tener stored properties)
//   2. No en propiedades locales de funciones en versiones anteriores a Swift 5.5
//   3. No pueden conformar protocolos directamente (el wrapper, no el wrappedValue)
//   4. Composición limitada: no puedes aplicar dos wrappers que ambos necesiten
//      personalizar el init de la misma forma sin conflictos
//   5. No puedes usar un wrapper si el tipo lo impide (ej: clase final ajena)
//   6. El projectedValue no puede ser async — no puedes `await $myProperty`
