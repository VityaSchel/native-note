import Foundation

nonisolated public struct NoteSummary: Equatable, Sendable {
	public let title: String
	public let preview: String
	public let dateLabel: String
	public let spokenDate: String

	public init(_ note: Note, now: Date, calendar: Calendar = .current) {
		let body = note.body
			.split(maxSplits: 1, omittingEmptySubsequences: false, whereSeparator: \.isNewline)
			.dropFirst()
			.joined()
			.trimmingCharacters(in: .whitespacesAndNewlines)
			.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
			.joined(separator: " ")
		title = note.title.isEmpty ? "New Note" : note.title
		preview = body.isEmpty ? "No additional text" : body
		dateLabel = NoteGrouping.dateLabel(for: note.updated, now: now, calendar: calendar)
		spokenDate = NoteGrouping.spokenDateLabel(for: note.updated, now: now, calendar: calendar)
	}
}
