import NativeNoteKit
import SwiftUI

extension View {
	func failureAlert(_ failure: AppModel.Failure?, dismiss: @escaping () -> Void) -> some View {
		let alert = failure?.alert
		return self.alert(alert?.title ?? "", isPresented: Binding(get: { alert != nil }, set: { if !$0 { dismiss() } })) {
			Button("OK") {}
		} message: {
			Text(alert?.message ?? "")
		}
	}
}
