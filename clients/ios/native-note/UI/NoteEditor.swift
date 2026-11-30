import SwiftUI
import UIKit

struct NoteEditor: UIViewRepresentable {
	@Binding var text: String
	var takesFocus = false
	var tookFocus: () -> Void = {}
	var dateLine = ""
	var spokenDateLine = ""

	static let spokenName = "Note"

	func makeCoordinator() -> EditorCoordinator {
		EditorCoordinator(text: $text)
	}

	func makeUIView(context: Context) -> EditorView {
		EditorView(coordinator: context.coordinator)
	}

	func updateUIView(_ view: EditorView, context: Context) {
		context.coordinator.text = $text
		view.show(text)
		view.showDate(dateLine, spoken: spokenDateLine)
		if takesFocus { view.takeFocus(then: tookFocus) }
	}
}

final class EditorView: UIView {
	let textView: UITextView
	private let dateLabel = UILabel()
	private let coordinator: EditorCoordinator
	private var tookFocus: (() -> Void)?

	init(coordinator: EditorCoordinator) {
		textView = UITextView(usingTextLayoutManager: true)
		self.coordinator = coordinator
		super.init(frame: .zero)
		coordinator.textView = textView
		textView.delegate = coordinator
		textView.textStorage.delegate = coordinator
		textView.alwaysBounceVertical = true
		textView.keyboardDismissMode = .interactive
		textView.backgroundColor = .clear
		textView.textContainerInset = UIEdgeInsets(top: 44, left: 16, bottom: 24, right: 16)
		textView.accessibilityLabel = NoteEditor.spokenName
		dateLabel.textColor = .secondaryLabel
		dateLabel.textAlignment = .center
		dateLabel.adjustsFontForContentSizeCategory = true
		dateLabel.font = .preferredFont(forTextStyle: .subheadline)
		for view in [textView, dateLabel] { view.translatesAutoresizingMaskIntoConstraints = false }
		addSubview(textView)
		textView.addSubview(dateLabel)
		NSLayoutConstraint.activate([
			textView.topAnchor.constraint(equalTo: topAnchor),
			textView.bottomAnchor.constraint(equalTo: bottomAnchor),
			textView.leadingAnchor.constraint(equalTo: leadingAnchor),
			textView.trailingAnchor.constraint(equalTo: trailingAnchor),
			dateLabel.centerXAnchor.constraint(equalTo: textView.frameLayoutGuide.centerXAnchor),
			dateLabel.topAnchor.constraint(equalTo: textView.contentLayoutGuide.topAnchor, constant: 16),
		])
		accessibilityElements = [dateLabel, textView]
		registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: EditorView, _) in
			view.coordinator.restyle(for: view.traitCollection)
		}
		coordinator.restyle(for: traitCollection)
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("created only in code")
	}

	func show(_ text: String) {
		guard text != coordinator.shown else { return }
		coordinator.shown = text
		guard textView.text != text else { return }
		coordinator.replace(text, in: textView)
	}

	func showDate(_ line: String, spoken: String) {
		dateLabel.text = line
		dateLabel.accessibilityLabel = spoken
	}

	func takeFocus(then tookFocus: @escaping () -> Void) {
		self.tookFocus = tookFocus
		focusIfShown()
	}

	override func didMoveToWindow() {
		super.didMoveToWindow()
		focusIfShown()
	}

	private func focusIfShown() {
		guard let tookFocus, window != nil else { return }
		self.tookFocus = nil
		DispatchQueue.main.async { [textView] in
			textView.becomeFirstResponder()
			tookFocus()
		}
	}
}

final class EditorCoordinator: NSObject, UITextViewDelegate, NSTextStorageDelegate {
	var text: Binding<String>
	weak var textView: UITextView?
	var shown: String?
	private var styles = EditorStyles(traits: UITraitCollection.current)
	private var unpushed = false

	init(text: Binding<String>) {
		self.text = text
		super.init()
	}

	func restyle(for traits: UITraitCollection) {
		styles = EditorStyles(traits: traits)
		guard let textView else { return }
		Self.style(textView.textStorage, in: NSRange(location: 0, length: textView.textStorage.length), with: styles)
		textViewDidChangeSelection(textView)
	}

	func replace(_ text: String, in textView: UITextView) {
		let storage = textView.textStorage
		storage.delegate = nil
		storage.setAttributedString(NSAttributedString(string: text, attributes: styles.body))
		Self.style(storage, in: NSRange(location: 0, length: storage.length), with: styles)
		storage.delegate = self
		textView.undoManager?.removeAllActions()
	}

	func textStorage(_ textStorage: NSTextStorage, willProcessEditing editedMask: NSTextStorage.EditActions, range editedRange: NSRange, changeInLength delta: Int) {
		Self.style(textStorage, in: editedRange, with: styles)
		guard editedMask.contains(.editedCharacters) else { return }
		unpushed = true
		pushText()
	}

	func textViewDidChange(_ textView: UITextView) {
		pushText()
		Self.style(textView.textStorage, in: NSRange(location: 0, length: textView.textStorage.length), with: styles)
	}

	func textViewDidChangeSelection(_ textView: UITextView) {
		guard textView.markedTextRange == nil else { return }
		let text = textView.text as NSString
		let newline = text.rangeOfCharacter(from: .newlines)
		let titleEnd = newline.location == NSNotFound ? text.length : newline.location
		textView.typingAttributes = textView.selectedRange.location <= titleEnd ? styles.heading : styles.body
	}

	private func pushText() {
		guard unpushed, let textView, textView.markedTextRange == nil else { return }
		unpushed = false
		shown = textView.text
		text.wrappedValue = textView.text
	}

	private static func style(_ storage: NSTextStorage, in range: NSRange, with styles: EditorStyles) {
		let heading = storage.mutableString.lineRange(for: NSRange(location: 0, length: 0))
		let body = NSRange(location: heading.upperBound, length: storage.length - heading.upperBound)
		storage.beginEditing()
		apply(styles.heading, to: NSIntersectionRange(range, heading), in: storage)
		apply(styles.body, to: NSIntersectionRange(range, body), in: storage)
		storage.endEditing()
	}

	private static func apply(_ style: [NSAttributedString.Key: Any], to range: NSRange, in storage: NSTextStorage) {
		guard range.length > 0 else { return }
		let font = style[.font] as? UIFont
		storage.enumerateAttribute(.font, in: range) { value, run, _ in
			guard value as? UIFont != font else { return }
			storage.addAttributes(style, range: run)
		}
	}
}

struct EditorStyles {
	let heading: [NSAttributedString.Key: Any]
	let body: [NSAttributedString.Key: Any]

	init(traits: UITraitCollection) {
		let titleFont = UIFont.preferredFont(forTextStyle: .title1, compatibleWith: traits)
		let boldTitle = titleFont.fontDescriptor.withSymbolicTraits(.traitBold).map { UIFont(descriptor: $0, size: 0) } ?? titleFont
		let headingParagraph = NSMutableParagraphStyle()
		headingParagraph.paragraphSpacing = 8
		heading = [.font: boldTitle, .foregroundColor: UIColor.label, .paragraphStyle: headingParagraph]
		let bodyParagraph = NSMutableParagraphStyle()
		bodyParagraph.lineSpacing = 3
		bodyParagraph.paragraphSpacing = 2
		body = [.font: UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits), .foregroundColor: UIColor.label, .paragraphStyle: bodyParagraph]
	}
}
