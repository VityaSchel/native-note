import NativeNoteKit
import SwiftUI

struct NoteRow: View {
	let summary: NoteSummary

	@Environment(\.dynamicTypeSize) private var typeSize

	var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			Text(summary.title)
				.font(.headline)
				.lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
			Group {
				if typeSize.isAccessibilitySize {
					VStack(alignment: .leading, spacing: 4) { details }
				} else {
					HStack(spacing: 8) { details }
				}
			}
			.font(.subheadline)
		}
		.accessibilityElement(children: .combine)
	}

	@ViewBuilder
	private var details: some View {
		Text(summary.dateLabel)
			.accessibilityLabel(summary.spokenDate)
			.fixedSize(horizontal: true, vertical: false)
		Text(summary.preview)
			.foregroundStyle(.secondary)
			.lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
	}
}
