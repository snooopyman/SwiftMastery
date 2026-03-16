// =============================================================================
// MÓDULO 09 · Testing — UI Testing con XCUITest
// =============================================================================
// Prerequisito: 01_SwiftTesting.swift
// Nivel: Senior
// NOTA: Los tests de XCUITest van en un target separado (UITests).
//       Este archivo es una guía de referencia y conceptos.
// =============================================================================

import Foundation
import SwiftUI

// XCUITest se importa en el target de UITests, no aquí.
// Los ejemplos de código están como comentarios para poder compilar este archivo.


// MARK: - ¿QUÉ ES XCUITEST?
//
// XCUITest es el framework de Apple para UI testing.
// A diferencia de los unit tests, los UI tests:
//   · Lanzan la app completa en un simulador o dispositivo real
//   · Interactúan con la UI como un usuario real (tap, swipe, type)
//   · Verifican que los elementos existen, son accesibles y tienen el texto correcto
//
// Por qué la accesibilidad es la BASE de los UI tests:
//   · XCUITest encuentra elementos por su accessibilityIdentifier o accessibilityLabel
//   · Si tu app es accesible → los UI tests funcionan
//   · Si los UI tests son fáciles de escribir → tu app es accesible
//   · Son dos beneficios del mismo trabajo


// MARK: - CONCEPTO 1: Accesibilidad como fundamento

// Cada elemento interactivo debe tener accessibilityIdentifier o accessibilityLabel.
// Sin estos, XCUITest no puede encontrar los elementos.

struct LoginView2: View {
    @State private var email = ""
    @State private var password = ""
    @State private var isLoggedIn = false

    var body: some View {
        if isLoggedIn {
            Text("Bienvenido")
                .accessibilityIdentifier("welcome_text")
        } else {
            VStack {
                TextField("Email", text: $email)
                    .accessibilityIdentifier("email_field")        // ← para XCUITest
                    .accessibilityLabel("Campo de email")          // ← para VoiceOver

                SecureField("Contraseña", text: $password)
                    .accessibilityIdentifier("password_field")

                Button("Iniciar sesión") {
                    isLoggedIn = (email == "user@test.com" && password == "1234")
                }
                .accessibilityIdentifier("login_button")
                .disabled(email.isEmpty || password.isEmpty)

                if !isLoggedIn && !email.isEmpty {
                    Text("Credenciales incorrectas")
                        .accessibilityIdentifier("error_message")
                }
            }
            .padding()
        }
    }
}


// MARK: - CONCEPTO 2: Estructura de un test de XCUITest

/*
import XCTest

class LoginUITests: XCTestCase {

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false  // detiene el test en el primer fallo
        app = XCUIApplication()

        // Pasar argumentos de lanzamiento para configurar la app en modo test
        app.launchArguments = ["UI_TESTING"]
        app.launchEnvironment = ["AUTH_BYPASS": "true"]

        app.launch()
    }

    // MARK: Test 1: Login exitoso

    func testSuccessfulLogin() throws {
        // 1. Encontrar elementos por accessibilityIdentifier
        let emailField    = app.textFields["email_field"]
        let passwordField = app.secureTextFields["password_field"]
        let loginButton   = app.buttons["login_button"]

        // 2. Verificar estado inicial
        XCTAssertTrue(emailField.exists)
        XCTAssertTrue(loginButton.exists)
        XCTAssertFalse(loginButton.isEnabled)  // desactivado sin texto

        // 3. Interactuar
        emailField.tap()
        emailField.typeText("user@test.com")

        passwordField.tap()
        passwordField.typeText("1234")

        // 4. Verificar que el botón se habilitó
        XCTAssertTrue(loginButton.isEnabled)

        // 5. Pulsar y verificar resultado
        loginButton.tap()

        let welcome = app.staticTexts["welcome_text"]
        XCTAssertTrue(welcome.waitForExistence(timeout: 3))
    }


    // MARK: Test 2: Login fallido muestra error

    func testFailedLoginShowsError() {
        let emailField    = app.textFields["email_field"]
        let passwordField = app.secureTextFields["password_field"]
        let loginButton   = app.buttons["login_button"]

        emailField.tap()
        emailField.typeText("wrong@email.com")

        passwordField.tap()
        passwordField.typeText("wrongpassword")

        loginButton.tap()

        // waitForExistence espera hasta N segundos — para operaciones async
        let errorMessage = app.staticTexts["error_message"]
        XCTAssertTrue(errorMessage.waitForExistence(timeout: 2))
    }
}
*/


// MARK: - CONCEPTO 3: launchArguments para controlar el estado inicial

// Los UI tests necesitan un estado inicial predecible.
// La app debe reaccionar a launchArguments/launchEnvironment para:
//   · Usar un backend falso (no llamar a la API real)
//   · Empezar con un usuario ya autenticado (o no)
//   · Rellenar la base de datos con datos de prueba
//   · Desactivar animaciones (hacen los tests más rápidos y estables)

// En tu @main App:
struct MockableApp: App {
    var body: some Scene {
        WindowGroup {
            RootViewSelector()
        }
    }
}

struct RootViewSelector: View {
    var body: some View {
        let isUITesting = ProcessInfo.processInfo.arguments.contains("UI_TESTING")
        let skipAuth    = ProcessInfo.processInfo.environment["AUTH_BYPASS"] == "true"

        if isUITesting {
            // Usa dependencias falsas — nunca llama a la red real
            LoginView2()
                // .environment(\.authService, MockAuthServiceForUITests())
        } else if skipAuth {
            Text("Dashboard (bypassed)")
        } else {
            LoginView2()
        }
    }
}

// Desactivar animaciones en tests — hacen los asserts más fiables:
// En setUp(): app.launchArguments += ["-UIAnimationsDisabled", "YES"]
// O en la app: Transaction.disablesAnimations = isUITesting


// MARK: - CONCEPTO 4: Page Object Pattern

// Los UI tests se vuelven frágiles cuando referencian accessibilityIdentifiers
// directamente en todos los tests. Si cambia un identifier, falla todo.
//
// Page Object: encapsula los elementos y acciones de una pantalla en un objeto.
// Es el patrón más recomendado para UI tests mantenibles.

/*
// Objeto que encapsula la pantalla de login
struct LoginScreen {
    private let app: XCUIApplication

    init(app: XCUIApplication) { self.app = app }

    // Elementos — si cambia el identifier, solo cambias aquí
    private var emailField:    XCUIElement { app.textFields["email_field"] }
    private var passwordField: XCUIElement { app.secureTextFields["password_field"] }
    private var loginButton:   XCUIElement { app.buttons["login_button"] }
    private var errorMessage:  XCUIElement { app.staticTexts["error_message"] }

    // Acciones — encapsulan la interacción
    func typeEmail(_ email: String) -> LoginScreen {
        emailField.tap(); emailField.typeText(email)
        return self  // fluent interface para encadenar
    }

    func typePassword(_ password: String) -> LoginScreen {
        passwordField.tap(); passwordField.typeText(password)
        return self
    }

    func tapLogin() -> LoginScreen {
        loginButton.tap()
        return self
    }

    // Verificaciones
    var isLoginEnabled: Bool { loginButton.isEnabled }
    var hasErrorMessage: Bool { errorMessage.waitForExistence(timeout: 2) }
}

// Uso en tests — mucho más legible:
class CleanLoginTests: XCTestCase {
    func testSuccessfulLogin() {
        let screen = LoginScreen(app: XCUIApplication())
        screen
            .typeEmail("user@test.com")
            .typePassword("1234")
            .tapLogin()
        // verificar resultado...
    }
}
*/


// MARK: - CONCEPTO 5: Cuándo usar UI Tests vs Unit Tests

// La "pirámide de tests":
//
//         /\
//        /  \   UI Tests (pocos, lentos, frágiles pero prueban flujos reales)
//       /────\
//      /      \  Integration Tests (moderados)
//     /────────\
//    /          \ Unit Tests (muchos, rápidos, estables)
//   /────────────\
//
// Principio: testea en el nivel más bajo posible.
//
// Unit Test cuando:
//   · Lógica de negocio (validaciones, cálculos, transformaciones)
//   · Comportamiento del ViewModel
//   · Manejo de errores
//   · Casos edge y boundary conditions
//
// UI Test cuando:
//   · Flujos críticos del usuario (login, pago, onboarding)
//   · Accesibilidad
//   · Navegación entre pantallas
//   · Smoke tests de la app completa
//
// Regla práctica para entrevistas:
//   "Tengo el 80% de cobertura en unit tests, los UI tests cubren
//    los 5-10 flujos más críticos que no quiero que se rompan nunca."


// MARK: - CONCEPTO 6: Accesibilidad como primera clase

// Añadir accesibilidad no es "trabajo extra para tests" —
// es una responsabilidad de calidad y una ventaja para todos los usuarios.

struct AccessibleProductCard: View {
    let product: AccessibleProduct

    var body: some View {
        VStack(alignment: .leading) {
            Text(product.name)
                .font(.headline)
            Text(product.formattedPrice)
                .foregroundStyle(.secondary)
            Button("Añadir al carrito") {
                // acción
            }
        }
        // accessibilityElement agrupa todos los hijos como un solo elemento
        .accessibilityElement(children: .combine)
        // Label que VoiceOver lee para toda la tarjeta
        .accessibilityLabel("\(product.name), \(product.formattedPrice)")
        // Hint describe qué hace pulsar el elemento
        .accessibilityHint("Doble toque para añadir al carrito")
        // Identifier para XCUITest
        .accessibilityIdentifier("product_card_\(product.id)")
    }
}

struct AccessibleProduct: Identifiable {
    let id: UUID
    let name: String
    let price: Double
    var formattedPrice: String { price.formatted(.currency(code: "EUR")) }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// =============================================================================

// MARK: EJ 1 — ⭐⭐ Añadir accesibilidad
// Esta View no tiene accessibility identifiers. Añádeselos para que sea testeable.

struct PoorlyAccessibleView: View {
    @State private var text = ""
    @State private var submitted = false

    var body: some View {
        VStack {
            TextField("Escribe algo", text: $text)  // ← sin identifier
            Button("Enviar") { submitted = true }    // ← sin identifier
            if submitted {
                Text("Enviado")                      // ← sin identifier
            }
        }
    }
}

// Añade .accessibilityIdentifier() a los elementos que necesiten XCUITest


// MARK: EJ 2 — ⭐⭐⭐ Page Object
// Diseña un Page Object para la pantalla de registro de usuario con:
//   · nameField, emailField, passwordField, confirmPasswordField
//   · registerButton (desactivado hasta que todos los campos tengan valor)
//   · errorBanner (aparece si el email ya existe)
//   · successMessage (aparece tras registro exitoso)
// Escribe el Page Object struct con elementos, acciones y verificaciones.


// MARK: EJ 3 — ⭐⭐⭐ launchArguments strategy
// Tu app tiene login. ¿Cómo escribirías un UI test para la pantalla de "Mi Perfil"
// sin tener que hacer login en cada test?
// ¿Qué launchArgument usarías? ¿Cómo reaccionaría la app a ese argumento?


// MARK: EJ 4 — ⭐⭐⭐⭐ Senior: pirámide de tests en un feature real
// Para un feature de "Checkout con tarjeta de crédito", diseña la estrategia completa:
//   · ¿Qué cubres con unit tests?
//   · ¿Qué cubres con integration tests?
//   · ¿Qué cubres con UI tests?
//   · ¿Qué NO testearías y por qué?
// Responde en comentario.


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//    TextField("Escribe algo", text: $text)
//        .accessibilityIdentifier("input_field")
//    Button("Enviar") { submitted = true }
//        .accessibilityIdentifier("submit_button")
//    if submitted {
//        Text("Enviado")
//            .accessibilityIdentifier("success_label")
//    }
//
// EJ 2:
//    struct RegistrationScreen {
//        let app: XCUIApplication
//        private var nameField:            XCUIElement { app.textFields["name_field"] }
//        private var emailField:           XCUIElement { app.textFields["email_field"] }
//        private var passwordField:        XCUIElement { app.secureTextFields["password_field"] }
//        private var confirmPasswordField: XCUIElement { app.secureTextFields["confirm_password_field"] }
//        private var registerButton:       XCUIElement { app.buttons["register_button"] }
//        private var errorBanner:          XCUIElement { app.staticTexts["error_banner"] }
//        private var successMessage:       XCUIElement { app.staticTexts["success_message"] }
//
//        func fillForm(name: String, email: String, password: String) -> Self {
//            nameField.tap(); nameField.typeText(name)
//            emailField.tap(); emailField.typeText(email)
//            passwordField.tap(); passwordField.typeText(password)
//            confirmPasswordField.tap(); confirmPasswordField.typeText(password)
//            return self
//        }
//        func tapRegister() -> Self { registerButton.tap(); return self }
//        var isRegisterEnabled: Bool { registerButton.isEnabled }
//        var hasError: Bool { errorBanner.waitForExistence(timeout: 2) }
//        var isSuccess: Bool { successMessage.waitForExistence(timeout: 3) }
//    }
//
// EJ 3:
//    // En setUp del UITest:
//    app.launchArguments = ["UI_TESTING", "SKIP_LOGIN"]
//    app.launchEnvironment["MOCK_USER_ID"] = "test-user-123"
//    // En la app (SceneDelegate o @main):
//    if ProcessInfo.processInfo.arguments.contains("SKIP_LOGIN") {
//        let mockUserID = ProcessInfo.processInfo.environment["MOCK_USER_ID"]!
//        // Inyectar sesión falsa y navegar directamente a perfil
//        rootView = ProfileView(userID: UUID(uuidString: mockUserID)!)
//    }
//    // Esto evita hacer login en cada test de perfil — 10x más rápido.
//
// EJ 4: Estrategia de checkout:
//    Unit tests (~80%):
//      · CartViewModel: añadir/quitar items, calcular total, aplicar descuento
//      · PaymentViewModel: estados (idle, processing, success, error)
//      · ValidateCreditCard: número Luhn, fecha expiración, CVV
//      · ApplyDiscountUseCase: todas las combinaciones de cupones
//      · Mapeo de errores: networkError → userMessage
//
//    Integration tests (~15%):
//      · PaymentRepository con MockURLSession (no red real, pero código de parsing real)
//      · CartPersistence: guardar/restaurar carrito en SwiftData con base de datos in-memory
//
//    UI tests (~5%):
//      · Flujo completo happy path: añadir item → checkout → pago exitoso → confirmación
//      · Pago fallido muestra error y permite reintentar
//      · Accesibilidad del formulario de tarjeta (VoiceOver puede completar el pago)
//
//    NO testear:
//      · El SDK de Stripe/Braintree — es código de terceros, ya tiene sus propios tests
//      · Animaciones específicas — frágiles y no añaden valor de negocio
//      · Estilos visuales exactos (colores, fuentes) — cambian con el diseño
