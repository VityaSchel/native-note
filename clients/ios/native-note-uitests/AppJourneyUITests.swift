import XCTest

final class AppJourneyUITests: XCTestCase {
	@MainActor private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
	private let password = "correct horse battery staple"

	override func setUpWithError() throws {
		#if !targetEnvironment(simulator)
			throw XCTSkip("these journeys erase the library, so they never run on a device")
		#endif
	}

	@MainActor
	func testOnboardingLockingAndAutoLock() throws {
		let app = launchedIntoANewLibrary()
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
	func testARelaunchAsksForThePasswordOfTheSameLibraryAndOpensItsList() throws {
		let app = launchedIntoANewLibrary()
		write("First note", in: app)
		write("Second note", in: app)

		app.terminate()
		app.launch()

		XCTAssertTrue(app.secureTextFields["Password"].waitForExistence(timeout: 15), "a relaunch did not find the library")
		XCTAssertFalse(app.staticTexts["Welcome to Native Note"].exists)
		unlock(app)
		XCTAssertTrue(app.staticTexts["First note"].waitForExistence(timeout: 30), "the notes did not survive a relaunch")
		XCTAssertTrue(app.staticTexts["Second note"].exists)
		XCTAssertEqual(app.textViews["Note"].exists, isPad, "an iPad shows a note beside the list, an iPhone only the list")

		app.staticTexts["Second note"].tap()
		XCTAssertTrue(app.textViews["Note"].waitForExistence(timeout: 10))
		app.navigationBars.buttons["Delete"].tap()

		XCTAssertTrue(app.buttons["New Note"].waitForExistence(timeout: 10), "deleting the open note did not return to the list")
		XCTAssertTrue(waitForDisappearance(of: app.staticTexts["Second note"]))
		XCTAssertTrue(app.staticTexts["First note"].exists)
		XCTAssertEqual(app.textViews["Note"].exists, isPad, "deleting a note opens the next one on an iPad only")
	}

	@MainActor
	private func write(_ text: String, in app: XCUIApplication) {
		XCTAssertTrue(app.buttons["New Note"].isHittable, "New Note is out of reach")
		app.buttons["New Note"].tap()
		let editor = app.textViews["Note"]
		XCTAssertTrue(editor.waitForExistence(timeout: 10))
		editor.typeText(text)
		backToTheList(app)
		XCTAssertTrue(app.staticTexts[text].waitForExistence(timeout: 10))
	}

	@MainActor
	private func launchedIntoANewLibrary() -> XCUIApplication {
		let app = XCUIApplication()
		app.launch()
		let welcome = app.staticTexts["Welcome to Native Note"]
		if !welcome.waitForExistence(timeout: 8) {
			app.buttons["Forgot Password?"].tap()
			app.buttons["Erase Notes"].tap()
		}
		XCTAssertTrue(welcome.waitForExistence(timeout: 15), "erasing did not return to setup")
		app.buttons["Next"].tap()
		type(password, into: app.secureTextFields["Password"])
		type(password + "\n", into: app.secureTextFields["Confirm Password"])
		dismissSavePasswordPrompt()
		XCTAssertTrue(app.buttons["Lock"].waitForExistence(timeout: 30), "the library never opened")
		return app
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

	@MainActor
	func testWritingSearchingAndDeletingANote() throws {
		let app = launchedIntoANewLibrary()
		XCTAssertTrue(app.buttons["New Note"].waitForExistence(timeout: 30), "the library never opened")
		let title = "Groceries \(UUID().uuidString.prefix(6))"

		app.buttons["New Note"].tap()
		let editor = app.textViews["Note"]
		XCTAssertTrue(editor.waitForExistence(timeout: 10), "New Note did not open the editor")
		editor.typeText(title + "\nmilk and eggs")
		backToTheList(app)
		let row = app.staticTexts[title]
		XCTAssertTrue(row.waitForExistence(timeout: 10), "the note is not in the list")

		row.tap()
		XCTAssertTrue(app.textViews["Note"].waitForExistence(timeout: 10))
		XCTAssertTrue((app.textViews["Note"].value as? String ?? "").contains("milk and eggs"), "the note lost its text")
		backToTheList(app)

		let search = app.searchFields.firstMatch
		XCTAssertTrue(search.waitForExistence(timeout: 10))
		search.tap()
		search.typeText("eggs")
		XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 10), "search lost the note")
		search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "eggs".count))
		search.typeText("nothing matches this")
		let nothingFound = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'No Results'")).firstMatch
		XCTAssertTrue(nothingFound.waitForExistence(timeout: 10), "a search without matches says nothing")
		XCTAssertFalse(app.staticTexts[title].exists, "a search for nonsense found the note")
		endSearch(app)

		let item = app.staticTexts[title]
		XCTAssertTrue(item.waitForExistence(timeout: 10))
		item.swipeLeft()
		app.buttons["Delete"].firstMatch.tap()
		XCTAssertTrue(waitForDisappearance(of: app.staticTexts[title]), "the note was not deleted")

		app.typeKey("z", modifierFlags: .command)
		XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 10) || app.textViews["Note"].exists, "undo did not bring the note back")
	}

	@MainActor
	private func backToTheList(_ app: XCUIApplication) {
		let back = app.navigationBars.buttons["All Notes"]
		if back.exists { back.tap() } else if app.navigationBars.buttons["Back"].exists { app.navigationBars.buttons["Back"].tap() }
	}

	@MainActor
	private func endSearch(_ app: XCUIApplication) {
		for label in ["Cancel", "Close", "Done", "Clear text"] {
			let button = app.buttons[label]
			if button.exists { button.tap(); return }
		}
	}

	@MainActor
	private func waitForDisappearance(of element: XCUIElement) -> Bool {
		let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
		return XCTWaiter().wait(for: [gone], timeout: 10) == .completed
	}
}
