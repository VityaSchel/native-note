import NativeNoteKit
import SwiftUI

struct UnlockView: View {
	let submit: (String) async -> AppModel.Failure?
	let eraseLibrary: () -> Void

	@State private var form = UnlockForm()
	@State private var attempts = 0
	@State private var confirmingErase = false
	@FocusState private var typing: Bool
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		VStack(spacing: 18) {
			Image(systemName: "lock.shield.fill")
				.font(.system(size: 56))
				.foregroundStyle(.tint)
				.accessibilityHidden(true)
			Text("Native Note")
				.font(.largeTitle.bold())
				.accessibilityAddTraits(.isHeader)
			HStack {
				SecureField("Password", text: $form.password)
					.textContentType(.password)
					.submitLabel(.go)
					.focused($typing)
					.onSubmit(send)
				Button(action: send) {
					if form.working { ProgressView() } else { Image(systemName: "arrow.forward.circle.fill").font(.title2) }
				}
				.accessibilityLabel("Unlock")
				.disabled(!form.canSubmit)
			}
			.textFieldStyle(.roundedBorder)
			.frame(maxWidth: 360)
			.offset(x: reduceMotion ? 0 : shakeOffset)
			.animation(.default, value: attempts)
			Button("Forgot Password?") { confirmingErase = true }
				.disabled(form.working)
				.confirmationDialog("Erase all notes and start over?", isPresented: $confirmingErase, titleVisibility: .visible) {
					Button("Erase Notes", role: .destructive, action: eraseLibrary)
				} message: {
					Text("Without the password these notes cannot be recovered. Erasing deletes every note on this \(UIDevice.current.localizedModel) and returns to setup.")
				}
		}
		.padding(24)
		.onAppear { typing = true }
	}

	private var shakeOffset: CGFloat {
		attempts.isMultiple(of: 2) ? 0 : 8
	}

	private func send() {
		guard let password = form.submit(confirming: false) else { return }
		Task {
			let failure = await submit(password)
			form.finish(failure)
			if form.takeRejection() {
				attempts += 1
				AccessibilityNotification.Announcement("Wrong password").post()
			}
		}
	}
}
