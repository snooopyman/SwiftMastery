// =============================================================================
// MÓDULO 09 · Testing — Swift Testing Framework
// =============================================================================
// Prerequisito: cualquier módulo anterior (necesitas código que testear)
// Nivel: Intermedio → Senior
// =============================================================================

import Testing
import Foundation


// MARK: - ¿QUÉ ES SWIFT TESTING?
//
// Swift Testing es el framework de tests moderno de Apple, introducido en Swift 6.
// Reemplaza XCTest con una API más expresiva y macros del compilador.
//
// Diferencias clave con XCTest:
//
//   XCTest                          Swift Testing
//   ──────────────────────────────────────────────────────
//   class TestCase: XCTestCase {}   struct o class libre, con @Suite
//   func testSomething() {}         @Test func cualquierNombre() {}
//   XCTAssertEqual(a, b)            #expect(a == b)
//   XCTAssertNotNil(x)              #expect(x != nil)
//   XCTAssertThrowsError { }        #expect(throws: ErrorType.self) { }
//   setUp / tearDown                init() / deinit
//   measure { }                     no existe aún (usar XCTest para benchmarks)
//
// Ventajas de Swift Testing:
//   · Los mensajes de error muestran los VALORES reales, no solo "falló"
//   · Tests parametrizados nativos con @Test(arguments:)
//   · Organización con @Suite y estructura de tipos
//   · Mejor integración con async/await
//   · Traits: condiciones, tags, timeouts


// MARK: - CONCEPTO 1: @Test y #expect

// El mínimo viable: una función con @Test y aserciones con #expect.
// No necesitas heredar de ninguna clase ni seguir ninguna convención de nombres.

// Modelo que vamos a testear en los ejemplos:
struct ShoppingCart {
    private(set) var items: [CartItem2] = []
    var totalPrice: Double { items.reduce(0) { $0 + $1.price * Double($1.quantity) } }
    var itemCount: Int { items.reduce(0) { $0 + $1.quantity } }
    var isEmpty: Bool { items.isEmpty }

    mutating func add(_ item: CartItem2) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].quantity += item.quantity
        } else {
            items.append(item)
        }
    }

    mutating func remove(id: UUID) {
        items.removeAll { $0.id == id }
    }

    mutating func clear() { items.removeAll() }
}

struct CartItem2: Identifiable {
    let id: UUID
    let name: String
    let price: Double
    var quantity: Int
}

// Tests básicos — #expect acepta cualquier expresión Bool
@Suite("ShoppingCart — operaciones básicas")
struct ShoppingCartTests {

    @Test("Carrito vacío al inicializar")
    func emptyOnInit() {
        let cart = ShoppingCart()
        #expect(cart.isEmpty)
        #expect(cart.totalPrice == 0)
        #expect(cart.itemCount == 0)
    }

    @Test("Añadir item incrementa el precio total")
    func addItemIncreasesTotal() {
        var cart = ShoppingCart()
        let item = CartItem2(id: UUID(), name: "iPhone", price: 999.0, quantity: 1)
        cart.add(item)

        // #expect muestra los valores reales si falla: "999.0 == 0.0 → false"
        #expect(cart.totalPrice == 999.0)
        #expect(cart.itemCount == 1)
        #expect(!cart.isEmpty)
    }

    @Test("Añadir el mismo item acumula la cantidad")
    func addSameItemAccumulatesQuantity() {
        var cart = ShoppingCart()
        let id = UUID()
        let item = CartItem2(id: id, name: "AirPods", price: 179.0, quantity: 1)

        cart.add(item)
        cart.add(item)  // añadir otra vez el mismo

        #expect(cart.items.count == 1)       // sigue siendo 1 item único
        #expect(cart.itemCount == 2)          // pero 2 unidades
        #expect(cart.totalPrice == 358.0)
    }

    @Test("Eliminar item reduce el total")
    func removeItemReducesTotal() {
        var cart = ShoppingCart()
        let id = UUID()
        cart.add(CartItem2(id: id, name: "iPad", price: 799.0, quantity: 1))
        cart.remove(id: id)

        #expect(cart.isEmpty)
        #expect(cart.totalPrice == 0)
    }
}


// MARK: - CONCEPTO 2: #require — fallo inmediato si nil

// #require lanza un error si la expresión falla, deteniendo el test en ese punto.
// Útil cuando los tests siguientes no tienen sentido si esta condición no se cumple.

@Suite("ShoppingCart — require")
struct RequireExamples {

    @Test("Primer item añadido existe")
    func firstItemExists() throws {
        var cart = ShoppingCart()
        cart.add(CartItem2(id: UUID(), name: "MacBook", price: 1299.0, quantity: 1))

        // #require(try) — si items.first es nil, el test falla aquí con mensaje claro
        // A diferencia de #expect, detiene el test en este punto
        let firstItem = try #require(cart.items.first)
        #expect(firstItem.name == "MacBook")
        #expect(firstItem.price == 1299.0)
    }
}


// MARK: - CONCEPTO 3: Tests de errores

// #expect(throws:) valida que una función lanza el error esperado.

enum CartError: Error, Equatable {
    case itemNotFound(UUID)
    case insufficientStock
}

struct StrictCart {
    var items: [CartItem2] = []

    func item(id: UUID) throws -> CartItem2 {
        guard let item = items.first(where: { $0.id == id }) else {
            throw CartError.itemNotFound(id)
        }
        return item
    }
}

@Suite("StrictCart — manejo de errores")
struct CartErrorTests {

    @Test("Buscar item que no existe lanza itemNotFound")
    func itemNotFoundThrows() {
        let cart = StrictCart()
        let nonExistentID = UUID()

        // Verifica que se lanza el tipo de error correcto
        #expect(throws: CartError.self) {
            try cart.item(id: nonExistentID)
        }
    }

    @Test("Buscar item que no existe lanza error específico")
    func itemNotFoundThrowsSpecificError() {
        let cart = StrictCart()
        let id = UUID()

        // Verificar el error EXACTO con su valor asociado
        #expect(throws: CartError.itemNotFound(id)) {
            try cart.item(id: id)
        }
    }

    @Test("Buscar item que SÍ existe no lanza error")
    func existingItemDoesNotThrow() throws {
        var cart = StrictCart()
        let id = UUID()
        cart.items.append(CartItem2(id: id, name: "Watch", price: 399.0, quantity: 1))

        // #expect(throws: Never.self) → verifica que NO lanza
        #expect(throws: Never.self) {
            try cart.item(id: id)
        }
    }
}


// MARK: - CONCEPTO 4: Tests parametrizados

// Una de las mejores características de Swift Testing:
// ejecutar el mismo test con múltiples inputs sin duplicar código.

@Suite("Cálculo de precio — parametrizado")
struct ParameterizedTests {

    // Ejecuta el test para cada par (cantidad, precio esperado)
    @Test("Total con distintas cantidades",
          arguments: [(1, 999.0), (2, 1998.0), (5, 4995.0), (0, 0.0)])
    func totalWithQuantity(quantity: Int, expectedTotal: Double) {
        var cart = ShoppingCart()
        if quantity > 0 {
            cart.add(CartItem2(id: UUID(), name: "iPhone", price: 999.0, quantity: quantity))
        }
        #expect(cart.totalPrice == expectedTotal)
    }

    // Parametrizar con un enum
    enum Discount: CaseIterable {
        case none, ten, twenty, fifty
        var factor: Double {
            switch self { case .none: 1.0; case .ten: 0.9; case .twenty: 0.8; case .fifty: 0.5 }
        }
    }

    @Test("Precio con descuento", arguments: Discount.allCases)
    func priceWithDiscount(discount: Discount) {
        let basePrice = 100.0
        let expected = basePrice * discount.factor
        let result = basePrice * discount.factor
        #expect(result == expected)
    }
}


// MARK: - CONCEPTO 5: @Suite con setup y traits

// @Suite organiza tests relacionados.
// init() y deinit reemplazan setUp/tearDown de XCTest.

@Suite("ShoppingCart — suite con setup")
struct CartSuiteWithSetup {
    // Estado compartido inicializado antes de cada test
    var cart: ShoppingCart
    let product1 = CartItem2(id: UUID(), name: "MacBook", price: 1299.0, quantity: 1)
    let product2 = CartItem2(id: UUID(), name: "iPad",    price: 799.0,  quantity: 2)

    init() {
        // Se llama antes de CADA test — el estado es fresco para cada uno
        var c = ShoppingCart()
        c.add(CartItem2(id: UUID(), name: "MacBook", price: 1299.0, quantity: 1))
        c.add(CartItem2(id: UUID(), name: "iPad",    price: 799.0,  quantity: 2))
        cart = c
    }

    @Test("Total inicial es correcto")
    func initialTotal() {
        // 1299 + (799 * 2) = 2897
        #expect(cart.totalPrice == 2897.0)
    }

    @Test("Clear vacía el carrito")
    func clearEmptiesCart() {
        var mutableCart = cart
        mutableCart.clear()
        #expect(mutableCart.isEmpty)
    }
}


// MARK: - CONCEPTO 6: Traits — condiciones y tags

// Los Traits permiten condicionar, etiquetar y controlar la ejecución de tests.

extension Tag {
    @Tag static var networking: Self
    @Tag static var performance: Self
    @Tag static var regression: Self
}

@Suite("Tests con traits")
struct TraitExamples {

    // Solo ejecuta este test en macOS y iOS (no en tvOS ni watchOS)
    @Test("Solo plataformas principales",
          .enabled(if: ProcessInfo.processInfo.environment["CI"] == nil))
    func onlyOutsideCI() {
        #expect(true)
    }

    // Test con tag — puedes filtrar por tag en Xcode o xcodebuild
    @Test("Test de regresión importante", .tags(.regression))
    func regressionTest() {
        var cart = ShoppingCart()
        let item = CartItem2(id: UUID(), name: "Test", price: 10.0, quantity: 3)
        cart.add(item)
        #expect(cart.totalPrice == 30.0)
    }

    // Test desactivado temporalmente con motivo
    @Test("Pendiente de implementar", .disabled("Feature no implementada aún"))
    func pendingTest() {
        // Este test no se ejecuta
        #expect(false)
    }
}


// =============================================================================
// MARK: - E J E R C I C I O S
// Namespace: struct SwiftTestingExercises (debe ser struct para usar @Test)
// NOTA: Los ejercicios aquí son templates — cópialos a un archivo de test
// en el target de testing para ejecutarlos.
// =============================================================================

// MARK: EJ 1 — ⭐⭐ Tests básicos con #expect
// Dado este modelo, escribe tests para los casos indicados:

struct BankAccount {
    private(set) var balance: Double
    private(set) var transactions: [Double] = []

    init(initialBalance: Double) {
        balance = initialBalance
    }

    mutating func deposit(_ amount: Double) throws {
        guard amount > 0 else { throw BankError.invalidAmount }
        balance += amount
        transactions.append(amount)
    }

    mutating func withdraw(_ amount: Double) throws {
        guard amount > 0 else { throw BankError.invalidAmount }
        guard amount <= balance else { throw BankError.insufficientFunds }
        balance -= amount
        transactions.append(-amount)
    }
}

enum BankError: Error, Equatable {
    case insufficientFunds
    case invalidAmount
}

// Escribe @Suite con tests para:
//   · Saldo inicial correcto
//   · Depósito aumenta el saldo
//   · Retiro reduce el saldo
//   · Retiro mayor al saldo lanza insufficientFunds
//   · Depósito negativo lanza invalidAmount
//   · Múltiples transacciones se registran correctamente


// MARK: EJ 2 — ⭐⭐⭐ Tests parametrizados
// Crea tests parametrizados para validar estos casos de una función de descuento:

func applyDiscount(price: Double, coupon: String) throws -> Double {
    guard price > 0 else { throw DiscountError.invalidPrice }
    switch coupon.uppercased() {
    case "SAVE10": return price * 0.9
    case "SAVE20": return price * 0.8
    case "FREESHIP": return price  // mismo precio, envío gratis (no afecta al precio)
    default: throw DiscountError.invalidCoupon
    }
}

enum DiscountError: Error { case invalidPrice, invalidCoupon }

// Escribe @Test parametrizado con al menos 5 combinaciones de (precio, cupón, resultado esperado)
// y otro test que verifique que los cupones inválidos lanzan error.


// MARK: EJ 3 — ⭐⭐⭐ XCTest vs Swift Testing
// Convierte este test de XCTest a Swift Testing moderno:
//
// class OldCartTests: XCTestCase {
//     var cart: ShoppingCart!
//     override func setUp() { cart = ShoppingCart() }
//     func testAddItem() {
//         cart.add(CartItem2(id: UUID(), name: "X", price: 10, quantity: 1))
//         XCTAssertFalse(cart.isEmpty)
//         XCTAssertEqual(cart.totalPrice, 10.0)
//     }
//     func testRemoveNonExistentItem() {
//         cart.remove(id: UUID())
//         XCTAssertTrue(cart.isEmpty)  // no debería crashear
//     }
// }
// Escribe el equivalente con @Suite, @Test, #expect y sin XCTestCase.


// MARK: EJ 4 — ⭐⭐⭐⭐ Senior: diseño de tests como documentación
// Un compañero dice: "los tests son documentación viva del comportamiento".
// Dado ShoppingCart, escribe los tests que documentarían TODOS los edge cases
// relevantes para un revisor de código que no conoce la implementación.
// ¿Qué casos cubrirías que no están en los ejemplos de arriba?


// =============================================================================
// MARK: - Respuestas
// =============================================================================
//
// EJ 1:
//    @Suite("BankAccount") struct BankAccountTests {
//        @Test func initialBalance() {
//            let account = BankAccount(initialBalance: 100.0)
//            #expect(account.balance == 100.0)
//            #expect(account.transactions.isEmpty)
//        }
//        @Test func depositIncreasesBalance() throws {
//            var account = BankAccount(initialBalance: 0)
//            try account.deposit(50.0)
//            #expect(account.balance == 50.0)
//            #expect(account.transactions == [50.0])
//        }
//        @Test func withdrawReducesBalance() throws {
//            var account = BankAccount(initialBalance: 100.0)
//            try account.withdraw(30.0)
//            #expect(account.balance == 70.0)
//        }
//        @Test func withdrawOverBalanceThrows() {
//            var account = BankAccount(initialBalance: 10.0)
//            #expect(throws: BankError.insufficientFunds) {
//                try account.withdraw(20.0)
//            }
//        }
//        @Test func negativeDepositThrows() {
//            var account = BankAccount(initialBalance: 0)
//            #expect(throws: BankError.invalidAmount) {
//                try account.deposit(-5.0)
//            }
//        }
//        @Test func multipleTransactionsRecorded() throws {
//            var account = BankAccount(initialBalance: 100.0)
//            try account.deposit(50.0)
//            try account.withdraw(30.0)
//            #expect(account.transactions == [50.0, -30.0])
//            #expect(account.balance == 120.0)
//        }
//    }
//
// EJ 2:
//    @Test("Descuentos válidos",
//          arguments: [("SAVE10", 100.0, 90.0), ("SAVE20", 100.0, 80.0),
//                      ("SAVE10", 50.0, 45.0), ("FREESHIP", 100.0, 100.0),
//                      ("save20", 200.0, 160.0)])  // minúsculas también funciona
//    func validCoupons(coupon: String, price: Double, expected: Double) throws {
//        let result = try applyDiscount(price: price, coupon: coupon)
//        #expect(result == expected)
//    }
//    @Test("Cupones inválidos lanzan error", arguments: ["FAKE", "", "SAVE50"])
//    func invalidCoupons(coupon: String) {
//        #expect(throws: DiscountError.invalidCoupon) {
//            try applyDiscount(price: 100.0, coupon: coupon)
//        }
//    }
//
// EJ 3:
//    @Suite("Cart — migrado de XCTest") struct MigratedCartTests {
//        var cart = ShoppingCart()  // init() equivale a setUp — fresco para cada test
//        @Test func addItem() {
//            var c = cart
//            c.add(CartItem2(id: UUID(), name: "X", price: 10, quantity: 1))
//            #expect(!c.isEmpty)
//            #expect(c.totalPrice == 10.0)
//        }
//        @Test func removeNonExistentItem() {
//            var c = cart
//            c.remove(id: UUID())
//            #expect(c.isEmpty)
//        }
//    }
//
// EJ 4: Edge cases a cubrir:
//   · add item con quantity 0 (¿se añade o no?)
//   · add item con price negativo (¿se permite?)
//   · totalPrice con muchos items (precisión de Double)
//   · remove del mismo id dos veces (idempotente)
//   · clear en carrito ya vacío (no crash)
//   · add después de clear (funciona correctamente)
//   · itemCount vs items.count (diferencia entre unidades y productos únicos)
