import NativeNoteKit
import SwiftUI

struct RootView: View {
	let model: AppModel
	let isActive: Bool

	var body: some View {
		Group {
			switch model.screen {
			case .loading:
				Color.clear
			case .onboarding:
				OnboardingView(submit: model.submit(password:), finish: model.finishOnboarding)
			case .locked:
				UnlockView(submit: model.submit(password:))
			case .library:
				LibraryView(noteCount: model.noteCount, lock: { Task { await model.lock() } })
			}
		}
		.overlay {
			if !isActive, model.screen == .library { PrivacyCover() }
		}
		.failureAlert(model.failure, dismiss: model.dismissFailure)
	}
}
