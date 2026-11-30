import Foundation
import Testing

@testable import NativeNoteKit

struct KeychainAccountTests {
	private static let library = "/Library/Application Support"

	private func name(_ path: String, home: String) -> String {
		Keychain.pathInsideTheApp(URL(filePath: path), home: home)
	}

	@Test func aLibraryKeepsItsNameWhenIOSMovesTheAppsFolder() {
		let before = "/var/mobile/Containers/Data/Application/C2BBCE20-9F6A-4313-A161-4DDA4CA7D543"
		let after = "/var/mobile/Containers/Data/Application/8F04F442-4771-4843-9F19-D7760A3085C3"

		#expect(name(before + Self.library, home: before) == "~/Library/Application Support")
		#expect(name(before + Self.library, home: before) == name(after + Self.library, home: after))
	}

	@Test(arguments: ["", "/private"], ["", "/private"])
	func varAndPrivateVarAreTheSameFolder(path: String, home: String) {
		let app = "/var/mobile/Containers/Data/Application/C2BBCE20-9F6A-4313-A161-4DDA4CA7D543"

		#expect(name(path + app + Self.library, home: home + app) == "~/Library/Application Support")
	}

	@Test func aFolderOutsideTheAppOrOnlyNamedAlikeKeepsItsPath() {
		#expect(name("/var/other/library", home: "/var/app") == "/var/other/library")
		#expect(name("/var/app-two/library", home: "/var/app") == "/var/app-two/library")
	}

	#if os(macOS)
		@Test(arguments: ["unlockRecord", "localDbKey"])
		func macOSKeepsTheNamesItsLibrariesAlreadyHave(kind: String) {
			let directory = URL(filePath: NSHomeDirectory() + Self.library)

			#expect(Keychain.account(kind, for: directory) == "\(kind):\(directory.standardizedFileURL.path)")
		}
	#else
		@Test(arguments: ["unlockRecord", "localDbKey"])
		func theAppsOwnLibraryIsNamedByItsPlaceInTheApp(kind: String) {
			#expect(Keychain.account(kind, for: AppLock.directory) == "\(kind):~/Library/Application Support")
		}
	#endif
}
