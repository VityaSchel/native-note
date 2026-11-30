import NativeNoteKit
import SwiftUI

struct NoteRow: View {
	static let titleFont = Font(NSFont.preferredFont(forTextStyle: .headline).withSingleStoreyA as CTFont)
	static let detailFont = Font(NSFont.preferredFont(forTextStyle: .callout).withSingleStoreyA as CTFont)

	let note: Note
	let now: Date
	var calendar = Calendar.current

	@Environment(\.colorSchemeContrast) private var contrast
	@Environment(\.backgroundProminence) private var prominence

	var summary: NoteSummary {
		NoteSummary(note, now: now, calendar: calendar)
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			Text(summary.title)
				.font(Self.titleFont)
				.lineLimit(1)

			HStack(spacing: 8) {
				Text(summary.dateLabel)
					.font(Self.detailFont)
					.lineLimit(1)
					.fixedSize()
					.accessibilityLabel(summary.spokenDate)
				Text(summary.preview)
					.font(Self.detailFont)
					.foregroundStyle(contrast == .increased && prominence == .increased ? HierarchicalShapeStyle.primary : .secondary)
					.lineLimit(1)
			}
		}
		.padding(.top, 12)
		.padding(.bottom, 13)
		.accessibilityElement(children: .combine)
		.accessibilityInputLabels(note.title.isEmpty ? [] : [note.title])
	}
}

#if DEBUG
	#Preview("Row") {
		List {
			ZStack(alignment: .leading) { NoteRow(note: .sample(1, "Shopping\nquartz, bread, and a new kettle", minutesAgo: 5), now: Note.sampleNow) }
			ZStack(alignment: .leading) { NoteRow(note: .sample(3, "", minutesAgo: 200), now: Note.sampleNow) }
			ZStack(alignment: .leading) { NoteRow(note: .sample(4, "Reading list\nRFC 9106", minutesAgo: 1_500), now: Note.sampleNow) }
			ZStack(alignment: .leading) { NoteRow(note: .sample(5, "Trip plan\nferry at 07:20", minutesAgo: 5_000), now: Note.sampleNow) }
			ZStack(alignment: .leading) { NoteRow(note: .sample(6, "Trip plan\nferry at 07:20", minutesAgo: 40_000), now: Note.sampleNow) }
		}
		.frame(width: 300)
	}
#endif
