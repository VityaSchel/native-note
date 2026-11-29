import Foundation

nonisolated public enum AutoLock: Int, CaseIterable, Sendable {
	case immediately = 0
	case afterOneMinute = 60
	case afterFiveMinutes = 300

	public static let standard = AutoLock.afterOneMinute

	var delay: Duration {
		.seconds(rawValue)
	}

	static func file(in directory: URL) -> URL {
		directory.appending(path: "lock-delay")
	}

	static func stored(in directory: URL) -> AutoLock {
		let file = file(in: directory)
		guard FileManager.default.fileExists(atPath: file.path) else { return standard }
		let seconds = (try? String(contentsOf: file, encoding: .utf8)).flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
		return seconds.flatMap(AutoLock.init(rawValue:)) ?? .immediately
	}

	func store(in directory: URL) throws {
		try AppLock.durablyReplace(Self.file(in: directory), with: Data(String(rawValue).utf8))
	}

	static func erase(in directory: URL) throws {
		let file = file(in: directory)
		guard FileManager.default.fileExists(atPath: file.path) else { return }
		try FileManager.default.removeItem(at: file)
	}
}
