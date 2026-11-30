import NativeNoteKit
import SwiftUI

struct RootView: View {
	let model: AppModel
	let isActive: Bool

	@Environment(\.undoManager) private var undoManager

	var body: some View {
		Group {
			switch model.screen {
			case .loading:
				Color.clear
			case .onboarding:
				OnboardingView(submit: model.submit(password:), finish: model.finishOnboarding)
			case .locked:
				UnlockView(submit: model.submit(password:), eraseLibrary: { Task { await model.eraseLibrary() } })
			case .library:
				LibraryView(model: model)
			}
		}
		.overlay {
			if !isActive, model.screen == .library { PrivacyCover() }
		}
		.onChange(of: model.phase) { _, phase in
			if phase != .unlocked { undoManager?.removeAllActions() }
		}
		.failureAlert(model.failure, dismiss: model.dismissFailure)
	}
}
