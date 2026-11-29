import XCTest

final class AppJourneyUITests: XCTestCase {
	private let password = "correct horse battery staple"

	@MainActor
	func testOnboardingLockingAndAutoLock() throws {
		let app = XCUIApplication()
		app.launch()

		if app.staticTexts["Welcome to Native Note"].waitForExistence(timeout: 15) {
			app.buttons["Next"].tap()
			type(password, into: app.secureTextFields["Password"])
			type(password + "\n", into: app.secureTextFields["Confirm Password"])
		} else {
			unlock(app)
		}
		dismissSavePasswordPrompt()
		XCTAssertTrue(app.buttons["Lock"].waitForExistence(timeout: 30), "the library never opened")

		app.buttons["Lock"].tap()
		let field = app.secureTextFields["Password"]
		XCTAssertTrue(field.waitForExistence(timeout: 10), "locking did not show the password field")
		type("wrong password\n", into: field)
		XCTAssertFalse(app.buttons["Lock"].waitForExistence(timeout: 5), "a wrong password opened the library")
		unlock(app)
		XCTAssertTrue(app.buttons["Lock"].waitForExistence(timeout: 30), "the right password did not open the library")

		XCUIDevice.shared.press(.home)
		sleep(3)
		app.activate()
		XCTAssertTrue(app.buttons["Lock"].waitForExistence(timeout: 10), "a short trip away locked the library")

		XCUIDevice.shared.press(.home)
		sleep(65)
		app.activate()
		XCTAssertTrue(app.secureTextFields["Password"].waitForExistence(timeout: 10), "a minute away did not lock the library")
		XCTAssertFalse(app.buttons["Lock"].exists)
	}

	@MainActor
	private func unlock(_ app: XCUIApplication) {
		let field = app.secureTextFields["Password"]
		XCTAssertTrue(field.waitForExistence(timeout: 15), "no password field")
		field.tap()
		if let typed = field.value as? String, !typed.isEmpty, typed != "Password" {
			field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: typed.count + 4))
		}
		field.typeText(password + "\n")
	}

	@MainActor
	private func type(_ text: String, into field: XCUIElement) {
		XCTAssertTrue(field.waitForExistence(timeout: 10))
		field.tap()
		field.typeText(text)
	}

	@MainActor
	private func dismissSavePasswordPrompt() {
		let notNow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Not Now"]
		if notNow.waitForExistence(timeout: 3) { notNow.tap() }
	}
}
