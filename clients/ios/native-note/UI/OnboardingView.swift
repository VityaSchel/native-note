import NativeNoteKit
import SwiftUI

struct OnboardingView: View {
	enum Step {
		case welcome, password
	}

	private enum Field {
		case password, confirmation
	}

	let submit: (String) async -> AppModel.Failure?
	let finish: () -> Void

	@State private var step = Step.welcome
	@State private var form = UnlockForm()
	@FocusState private var focus: Field?

	var body: some View {
		VStack(spacing: 24) {
			Spacer()
			switch step {
			case .welcome:
				heading("Welcome to Native Note", "A personal encrypted self-hosted note-taking app.")
				Spacer()
				Button { step = .password } label: { Text("Next").frame(maxWidth: .infinity) }
					.buttonStyle(.glassProminent)
					.controlSize(.large)
			case .password:
				heading("Set an Unlock Password", "The app is encrypted with this password. It cannot be recovered.")
				VStack(spacing: 12) {
					SecureField("Password", text: $form.password)
						.focused($focus, equals: .password)
						.submitLabel(.next)
						.onSubmit { focus = .confirmation }
					SecureField("Confirm Password", text: $form.confirmation)
						.focused($focus, equals: .confirmation)
						.submitLabel(.done)
						.onSubmit(create)
				}
				.textContentType(.newPassword)
				.textFieldStyle(.roundedBorder)
				Text(form.inlineMessage ?? " ")
					.font(.callout)
					.foregroundStyle(.red)
					.accessibilityHidden(form.inlineMessage == nil)
				Spacer()
				Button(action: create) {
					Group {
						if form.working { ProgressView() } else { Text("Next") }
					}
					.frame(maxWidth: .infinity)
				}
				.buttonStyle(.glassProminent)
				.controlSize(.large)
				.disabled(!form.canSubmit)
				.onAppear { focus = .password }
			}
		}
		.padding(24)
		.frame(maxWidth: 480)
	}

	private func heading(_ title: String, _ subtitle: String) -> some View {
		VStack(spacing: 12) {
			Text(title)
				.font(.largeTitle.bold())
				.accessibilityAddTraits(.isHeader)
			Text(subtitle)
				.foregroundStyle(.secondary)
		}
		.multilineTextAlignment(.center)
	}

	private func create() {
		guard let password = form.submit(confirming: true) else { return }
		Task {
			let failure = await submit(password)
			form.finish(failure)
			if failure == nil { finish() }
		}
	}
}
