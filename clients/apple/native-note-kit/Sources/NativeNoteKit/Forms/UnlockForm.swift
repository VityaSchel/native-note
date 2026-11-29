public struct UnlockForm {
	public init() {}

	public var password = "" {
		didSet {
			guard password != oldValue else { return }
			mismatched = false
			rejected = false
		}
	}

	public var confirmation = "" {
		didSet { if confirmation != oldValue { mismatched = false } }
	}

	public private(set) var mismatched = false
	public private(set) var working = false
	public private(set) var rejected = false
	private var submitted: String?

	public var canSubmit: Bool {
		!password.isEmpty && !working
	}

	public var inlineMessage: String? {
		mismatched ? "The passwords do not match." : nil
	}

	public mutating func submit(confirming: Bool) -> String? {
		guard canSubmit else { return nil }
		guard !confirming || password == confirmation else {
			mismatched = true
			return nil
		}

		mismatched = false
		working = true
		submitted = password
		return password
	}

	public mutating func finish(_ failure: AppModel.Failure?) {
		working = false
		let sent = submitted
		submitted = nil
		guard failure != .wrongPassword else {
			rejected = password == sent
			return
		}
		password = ""
		confirmation = ""
	}

	public mutating func takeRejection() -> Bool {
		defer { rejected = false }
		return rejected
	}
}
