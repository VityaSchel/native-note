import NativeNoteKit
import SwiftUI

struct LibraryView: View {
	@Bindable var model: AppModel

	@Environment(\.undoManager) private var undoManager
	@Environment(\.horizontalSizeClass) private var width
	@State private var column = NavigationSplitViewColumn.sidebar

	var body: some View {
		NavigationSplitView(preferredCompactColumn: $column) {
			TimelineView(.everyMinute) { timeline in
				NoteListView(groups: model.groups, now: timeline.date, selection: $model.selection, search: $model.search, delete: delete)
			}
			.navigationTitle("All Notes")
			.navigationSubtitle(Self.noteCount(model.noteCount))
			.toolbar { sidebarToolbar }
			.onChange(of: model.search) { Task { await model.runSearch() } }
		} detail: {
			detail
				.toolbar { detailToolbar }
		}
		.onAppear { if width == .compact { model.selection = nil } }
		.onChange(of: model.focusesEditor) { _, focused in
			if focused != nil { column = .detail }
		}
	}

	static func noteCount(_ count: Int) -> String {
		String(AttributedString(localized: "^[\(count) note](inflect: true)").characters)
	}

	@ViewBuilder
	private var detail: some View {
		if let note = model.selectedNote {
			NoteEditor(
				text: Binding(get: { note.body }, set: { model.edit(note.id, $0, shownAt: note.v) }),
				takesFocus: model.focusesEditor == note.id,
				tookFocus: model.editorTookFocus,
				dateLine: NoteGrouping.editorDateLine(for: note.updated),
				spokenDateLine: NoteGrouping.spokenEditorDateLine(for: note.updated)
			)
			.id(note.id)
			.ignoresSafeArea(.container, edges: .bottom)
			.navigationBarTitleDisplayMode(.inline)
		} else {
			ContentUnavailableView("No Note Selected", systemImage: "note.text")
		}
	}

	@ToolbarContentBuilder
	private var sidebarToolbar: some ToolbarContent {
		ToolbarItem(placement: .topBarTrailing) {
			Button("Lock", systemImage: "lock") { Task { await model.lock() } }
		}
		if width == .compact {
			ToolbarSpacer(.flexible, placement: .bottomBar)
			ToolbarItem(placement: .bottomBar) { newNote }
		}
	}

	@ToolbarContentBuilder
	private var detailToolbar: some ToolbarContent {
		ToolbarItem(placement: .topBarTrailing) {
			Button("Delete", systemImage: "trash", role: .destructive, action: deleteSelected)
				.disabled(model.selection == nil)
		}
		if width != .compact {
			ToolbarItem(placement: .topBarTrailing) { newNote }
		}
	}

	private var newNote: some View {
		Button("New Note", systemImage: "square.and.pencil") { Task { await model.createNote() } }
	}

	private func deleteSelected() {
		guard let id = model.selection else { return }
		delete(id)
	}

	private func delete(_ id: UUID) {
		if width == .compact, model.selection == id { model.selection = nil }
		DeleteUndo.delete(id, in: model, undoManager: undoManager)
	}
}
