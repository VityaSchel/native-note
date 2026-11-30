import NativeNoteKit
import SwiftUI

struct NoteListView: View {
	let groups: [NoteGroup]
	let now: Date
	@Binding var selection: UUID?
	@Binding var search: String
	let delete: (UUID) -> Void

	@Environment(\.calendar) private var calendar

	var body: some View {
		List(selection: $selection) {
			ForEach(groups) { group in
				Section(group.title) {
					ForEach(group.notes) { note in
						NoteRow(summary: NoteSummary(note, now: now, calendar: calendar))
							.tag(note.id)
							.swipeActions(edge: .trailing) {
								Button("Delete", systemImage: "trash", role: .destructive) { delete(note.id) }
							}
							.contextMenu {
								Button("Delete", systemImage: "trash", role: .destructive) { delete(note.id) }
							}
					}
				}
			}
		}
		.listStyle(.insetGrouped)
		.searchable(text: $search, prompt: "Search")
		.overlay {
			if groups.isEmpty {
				if search.isEmpty {
					ContentUnavailableView("No Notes", systemImage: "note.text")
				} else {
					ContentUnavailableView.search(text: search)
				}
			}
		}
	}
}
