import Foundation
import Testing

@testable import NativeNoteKit

@MainActor
struct NoteSummaryTests {
	private func summary(_ body: String, minutesAgo: Int = 0, now: Date = Note.sampleNow) -> NoteSummary {
		NoteSummary(.sample(1, body, minutesAgo: minutesAgo), now: now)
	}

	@Test func theRowShowsTheTitleAndTheTextAfterIt() {
		let summary = summary("Title\n  first body line\nsecond")

		#expect(summary.title == "Title")
		#expect(summary.preview == "first body line second")
	}

	@Test func eachLineBreakInThePreviewBecomesASpaceLikeAppleNotes() {
		#expect(summary("Title\n123\n123").preview == "123 123")
		#expect(summary("Title\na\n\n\nb").preview == "a   b")
	}

	@Test func anUntitledNoteIsCalledNewNote() {
		#expect(summary("").title == "New Note")
		#expect(summary("  \nbody").title == "New Note")
	}

	@Test func aNoteWithNothingAfterTheTitleSaysSo() {
		#expect(summary("").preview == "No additional text")
		#expect(summary("Title only").preview == "No additional text")
		#expect(summary("Title\n \n").preview == "No additional text")
	}

	@Test func theDateSaysHowLongAgoTheNoteChanged() {
		#expect(summary("", minutesAgo: 1_500).dateLabel == "Yesterday")
		#expect(summary("", minutesAgo: 1_500, now: Note.sampleNow.addingTimeInterval(-86_400)).dateLabel != "Yesterday")
	}

	@Test func aCrlfBodyShowsItsSecondLine() {
		let summary = summary("Title\r\nbody")

		#expect(summary.title == "Title")
		#expect(summary.preview == "body")
	}

	@Test func anOlderDateIsSpokenInWordsAndARecentOneAsShown() {
		let old = Note.sample(1, "Trip plan\nferry", minutesAgo: 40_000)
		let older = NoteSummary(old, now: Note.sampleNow)
		let recent = summary("Shopping\nbread", minutesAgo: 5)

		#expect(older.dateLabel.wholeMatch(of: /\d{4}\.\d{2}\.\d{2}/) != nil)
		#expect(older.spokenDate == old.updated.formatted(date: .long, time: .omitted))
		#expect(recent.spokenDate == recent.dateLabel)
	}
}
