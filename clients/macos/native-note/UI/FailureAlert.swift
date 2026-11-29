import NativeNoteKit
import SwiftUI

extension View {
	func failureAlert(_ failure: AppModel.Failure?, dismiss: @escaping () -> Void) -> some View {
		modifier(FailureAlert(failure: failure, dismiss: dismiss))
	}
}

private struct FailureAlert: ViewModifier {
	let failure: AppModel.Failure?
	let dismiss: () -> Void

	func body(content: Content) -> some View {
		let alert = failure?.alert
		content.alert(
			alert?.title ?? "",
			isPresented: Binding(get: { alert != nil }, set: { if !$0 { dismiss() } })
		) {
			Button("OK") {}
		} message: {
			Text(alert?.message ?? "")
		}
	}
}
