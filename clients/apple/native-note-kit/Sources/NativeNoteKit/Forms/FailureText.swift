extension AppModel.Failure {
	public var alert: (title: String, message: String)? {
		switch self {
		case let .unsaved(reason):
			("Your latest edits could not be saved.", "Native Note will keep trying to save them until you quit.\n\n\(reason)")
		case let .unexpected(message):
			("Native Note could not continue.", message)
		case let .failed(reason, title):
			(title, reason)
		case .wrongPassword, .wrongExportPassphrase:
			nil
		}
	}
}

extension AppModel.Failure {
	public func inlineMessage(wrongPassword: String) -> String? {
		switch self {
		case .wrongPassword: wrongPassword
		case let .unexpected(reason), let .unsaved(reason), let .failed(reason, _): reason
		case .wrongExportPassphrase: nil
		}
	}
}
