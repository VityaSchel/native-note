import SwiftUI
import Testing
import UIKit

@testable import NativeNote

@MainActor @Observable
private final class Page {
	var text: String
	var focused = false

	init(_ text: String) {
		self.text = text
	}
}

private struct Host: View {
	@Bindable var page: Page

	var body: some View {
		NoteEditor(text: $page.text, takesFocus: page.focused, tookFocus: { page.focused = false }, dateLine: "2026.11.30 at 10:00", spokenDateLine: "30 November 2026 at 10:00")
	}
}

@MainActor @Suite(.serialized)
struct NoteEditorTests {
	@MainActor private final class Window {
		let window: UIWindow

		init(_ view: some View) throws {
			let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
			window = UIWindow(windowScene: scene)
			window.frame = CGRect(x: 0, y: 0, width: 390, height: 600)
			window.rootViewController = UIHostingController(rootView: view)
			window.makeKeyAndVisible()
		}

		func pump(for duration: Duration = .milliseconds(150)) async throws {
			window.layoutIfNeeded()
			try await Task.sleep(for: duration)
			window.layoutIfNeeded()
		}

		func find<View: UIView>(_ type: View.Type) -> View? {
			func search(_ view: UIView) -> View? {
				if let found = view as? View { return found }
				for subview in view.subviews { if let found = search(subview) { return found } }
				return nil
			}
			return search(window)
		}

		func close() {
			window.isHidden = true
		}
	}

	private func open(_ page: Page) async throws -> (Window, UITextView) {
		let window = try Window(Host(page: page))
		try await window.pump()
		return (window, try #require(window.find(UITextView.self)))
	}

	private func font(_ textView: UITextView, at index: Int) -> UIFont? {
		textView.textStorage.attribute(.font, at: index, effectiveRange: nil) as? UIFont
	}

	@Test func theFirstLineIsABoldTitleAndTheRestIsBody() async throws {
		let (window, textView) = try await open(Page("Title\nbody"))
		defer { window.close() }

		let title = try #require(font(textView, at: 0))
		let body = try #require(font(textView, at: 6))

		let titleIsBold = title.fontDescriptor.symbolicTraits.contains(.traitBold)
		let bodyMatches = body == .preferredFont(forTextStyle: .body, compatibleWith: window.window.traitCollection)
		#expect(titleIsBold)
		#expect(title.pointSize > body.pointSize)
		#expect(bodyMatches)
	}

	@Test func typingReachesTheNote() async throws {
		let page = Page("Title\n")
		let (window, textView) = try await open(page)
		defer { window.close() }

		textView.selectedRange = NSRange(location: textView.text.utf16.count, length: 0)
		textView.insertText("milk")
		try await window.pump()

		#expect(page.text == "Title\nmilk")
	}

	@Test func typingOnTheTitleLineIsBoldAndBelowItIsBody() async throws {
		let (window, textView) = try await open(Page("Title\nbody"))
		defer { window.close() }

		textView.selectedRange = NSRange(location: 5, length: 0)
		try await window.pump()
		func typesBold() -> Bool { (textView.typingAttributes[.font] as? UIFont)?.fontDescriptor.symbolicTraits.contains(.traitBold) ?? false }
		let boldOnTitle = typesBold()
		textView.selectedRange = NSRange(location: 8, length: 0)
		try await window.pump()
		let boldInBody = typesBold()
		#expect(boldOnTitle)
		#expect(!boldInBody)
	}

	@Test(arguments: [false, true])
	func anOutsideChangeReplacesTheTextAndForgetsUndo(undone: Bool) async throws {
		let page = Page("Title\nbody")
		let (window, textView) = try await open(page)
		defer { window.close() }
		textView.becomeFirstResponder()
		try await window.pump()
		textView.insertText("typed")
		try await window.pump()
		let canUndoTyping = textView.undoManager?.canUndo ?? false
		try #require(canUndoTyping)
		let ownHistory = textView.undoManager !== window.window.undoManager
		#expect(ownHistory)

		if undone { textView.undoManager?.undo() }
		try await window.pump()
		let canRedoTyping = textView.undoManager?.canRedo ?? false
		try #require(canRedoTyping == undone)

		page.text = "From another device"
		try await window.pump()

		let canUndoAfter = textView.undoManager?.canUndo ?? false
		let canRedoAfter = textView.undoManager?.canRedo ?? false
		let shown = textView.text
		#expect(shown == "From another device")
		#expect(!canUndoAfter)
		#expect(!canRedoAfter)
	}

	@Test func composedInputReachesTheNoteOnlyOnceItIsCommitted() async throws {
		let page = Page("")
		let (window, textView) = try await open(page)
		defer { window.close() }

		textView.setMarkedText("に", selectedRange: NSRange(location: 1, length: 0))
		try await window.pump()
		#expect(page.text == "")

		textView.unmarkText()
		textView.insertText("ほん")
		try await window.pump()
		#expect(page.text.contains("ほん"))
	}

	@Test func aNewNoteTakesTheKeyboard() async throws {
		let page = Page("")
		page.focused = true
		let (window, textView) = try await open(page)
		defer { window.close() }
		try await window.pump(for: .milliseconds(400))

		let focused = textView.isFirstResponder
		#expect(focused)
		#expect(!page.focused)
	}
}
