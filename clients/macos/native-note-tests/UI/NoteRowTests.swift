import AppKit
import CoreText
import NativeNoteKit
import SwiftUI
import Testing

@testable import NativeNote

@MainActor
struct NoteRowTests {
	@Test func aLongPreviewShrinksBeforeTheDate() {
		let note = Note.sample(1, "Standup\nshipped the storage layer and the export format, then reviewed the plan", minutesAgo: 60 * 24 * 3)
		let row = NoteRow(note: note, now: Note.sampleNow)
		let height = NSHostingView(rootView: row.frame(width: 190)).fittingSize.height

		#expect(row.summary.dateLabel.count > 5)
		#expect(height == 56, "a narrow row is \(height) pt tall")
	}

	@Test func theRowWritesASingleStoreyALikeAppleNotes() {
		let context = EnvironmentValues().fontResolutionContext

		for (font, plain) in [(NoteRow.titleFont, Font.headline), (NoteRow.detailFont, Font.callout)] {
			#expect(glyph(of: "a", in: font.resolve(in: context).ctFont) != glyph(of: "a", in: plain.resolve(in: context).ctFont))
			#expect(glyph(of: "b", in: font.resolve(in: context).ctFont) == glyph(of: "b", in: plain.resolve(in: context).ctFont))
		}
	}

	@Test func theFontsMatchAppleNotes() {
		let context = EnvironmentValues().fontResolutionContext
		let title = NoteRow.titleFont.resolve(in: context)
		let detail = NoteRow.detailFont.resolve(in: context)

		#expect(title.weight == Font.body.weight(.bold).resolve(in: context).weight)
		#expect(title.pointSize == 13)
		#expect(detail.weight == Font.body.resolve(in: context).weight)
		#expect(detail.pointSize == 12)
		#expect(!detail.isMonospaced)
	}

}

func glyph(of character: String, in font: CTFont) -> CGGlyph {
	let line = CTLineCreateWithAttributedString(NSAttributedString(string: character, attributes: [.font: font]))
	let run = (CTLineGetGlyphRuns(line) as? [CTRun])?.first
	var glyph = CGGlyph()
	if let run { CTRunGetGlyphs(run, CFRange(location: 0, length: 1), &glyph) }
	return glyph
}
