import NativeNoteKit
import SwiftUI

struct LibraryView: View {
	let noteCount: Int
	let lock: () -> Void

	var body: some View {
		NavigationStack {
			ContentUnavailableView("All Notes", systemImage: "note.text", description: Text(AttributedString(localized: "^[\(noteCount) note](inflect: true)")))
				.toolbar {
					ToolbarItem(placement: .topBarTrailing) {
						Button("Lock", systemImage: "lock", action: lock)
					}
				}
		}
	}
}
