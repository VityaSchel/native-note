import SwiftUI
import Testing
import UIKit

@testable import NativeNote
@testable import NativeNoteKit

@MainActor @Suite(.serialized, .scratch, .timeLimit(.minutes(1)))
struct LibraryUndoTests {
	private func shown(_ model: AppModel) throws -> UIWindow {
		let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
		let window = UIWindow(windowScene: scene)
		window.rootViewController = UIHostingController(rootView: RootView(model: model, isActive: true))
		window.makeKeyAndVisible()
		window.layoutIfNeeded()
		return window
	}

	@Test func lockingLeavesNoDeleteToUndo() async throws {
		let (model, _) = try await unlockedModel { .testing(in: $0) }
		try await fill(model, with: ["kept", "deleted"])
		let window = try shown(model)
		defer { window.isHidden = true }
		try await Task.sleep(for: .milliseconds(300))
		let undo = try #require(window.undoManager)
		let id = try #require(model.notes.first { $0.body == "deleted" }?.id)
		DeleteUndo.delete(id, in: model, undoManager: undo)
		try await settle { undo.canUndo }

		await model.lock()
		try await Task.sleep(for: .milliseconds(300))

		let canUndo = undo.canUndo
		#expect(model.screen == .locked)
		#expect(!canUndo)
		#expect(model.restore(id) == nil)
	}
}
