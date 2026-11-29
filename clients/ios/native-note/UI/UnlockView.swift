import NativeNoteKit
import SwiftUI

struct UnlockView: View {
	let submit: (String) async -> AppModel.Failure?

	@State private var form = UnlockForm()
	@State private var attempts = 0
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
