import Foundation
import LocalAuthenticationEmbeddedUI
import Testing

@testable import NativeNoteKit

@MainActor @Suite(.scratch, .serialized, .timeLimit(.minutes(10)))
struct LibraryEndToEndTests {
	let corpus = RealisticCorpus.bodies(count: 600)

	private struct Snapshot: Equatable {
		let body: String
		let created: Int64
		let updated: Int64
	}

	private func snapshot(_ notes: [Note]) -> [UUID: Snapshot] {
		Dictionary(uniqueKeysWithValues: notes.map {
			($0.id, Snapshot(body: $0.body, created: $0.createdAt, updated: $0.updatedAt))
		})
	}

	func launch(in directory: URL, password: String, keyStore: (any UnlockKeyStore)? = nil) async throws -> AppModel {
		let model = AppModel(directory: directory, keyStore: keyStore)
		model.start()
		await model.submit(password: password)
		try #require(model.phase == .unlocked, "\(String(describing: model.failure))")
		return model
	}

	func realLibrary(password: String, filled: Bool = true) async throws -> (AppModel, URL) {
		let directory = temporaryDirectory()
		let model = try await launch(in: directory, password: password)
		if filled { try await fill(model, with: corpus) }
		return (model, directory)
	}

	@Test func aRealisticLibrarySurvivesLockAndRelaunch() async throws {
		let (model, directory) = try await realLibrary(password: "correct horse battery")
		let saved = snapshot(model.notes)
		#expect(saved.count == corpus.count)
		let record = try #require(try FileUnlockRecordStore(directory: directory).read())
		#expect(record.argon.m >= Argon2.floor.m)
		#expect((record.enclaveKey != nil) == MachineKey.isAvailable)

		await model.lock()
		await model.submit(password: "correct horse battery")
		#expect(snapshot(model.notes) == saved)
		await model.lock()

		let relaunched = AppModel(directory: directory)
		relaunched.start()
		#expect(relaunched.phase == .locked)
		await relaunched.submit(password: "correct horse batter")
		#expect(relaunched.failure == .wrongPassword)
		await relaunched.submit(password: "correct horse battery")
		#expect(snapshot(relaunched.notes) == saved)
	}

	@Test func anEncryptedExportRestoresTheLibraryOnAnotherSetUp() async throws {
		let (source, sourceDirectory) = try await realLibrary(password: "first machine")
		let saved = snapshot(source.notes)
		let file = sourceDirectory.appending(path: "Native Note.nnexport")

		#expect(await source.exportLibrary(to: file, passphrase: "export passphrase ✓"))
		#expect(AppModel.isEncryptedExport(at: file))
		let sealed = try Data(contentsOf: file)
		#expect(sealed.prefix(ExportEnvelope.header(parameters: Argon2.floor, salt: Data()).count) == ExportEnvelope.header(parameters: Argon2.floor, salt: Data()))
		#expect(sealed.range(of: Data("Trip to Lisbon".utf8)) == nil)

		let (target, targetDirectory) = try await realLibrary(password: "second machine", filled: false)
		#expect(await target.importLibrary(from: file, passphrase: "export passphrase ✓") == ImportSummary(added: corpus.count))
		#expect(snapshot(target.notes) == saved)
		await target.lock()

		let relaunched = try await launch(in: targetDirectory, password: "second machine")
		#expect(snapshot(relaunched.notes) == saved)
	}

	@Test(.launchesHostTools) func aPlainExportOpensInTheSystemUnzip() async throws {
		let (model, directory) = try await realLibrary(password: "correct horse battery")
		let file = directory.appending(path: "Native Note.zip")
		let extracted = directory.appending(path: "extracted")

		#expect(await model.exportLibrary(to: file, passphrase: nil))
		#expect(try run("/usr/bin/unzip", ["-tq", file.path]) == 0)
		#expect(try run("/usr/bin/unzip", ["-q", file.path, "-d", extracted.path]) == 0)

		let names = try FileManager.default.contentsOfDirectory(atPath: extracted.path)
		#expect(names.count == corpus.count)
		#expect(names.allSatisfy { $0.hasSuffix(".md") })
		let read = try names.map { try NoteMarkdown.parse(String(decoding: Data(contentsOf: extracted.appending(path: $0)), as: UTF8.self)) }
		#expect(snapshot(read) == snapshot(model.notes))
	}

	@Test func anImportAddsNewNotesAndLeavesEditsAndDeletionsSinceTheExport() async throws {
		let (model, directory) = try await realLibrary(password: "correct horse battery")
		let file = directory.appending(path: "Native Note.zip")
		#expect(await model.exportLibrary(to: file, passphrase: nil))
		let exported = snapshot(model.notes)
		let ids = model.notes.map(\.id).sorted { $0.uuidString < $1.uuidString }
		let edited = Array(ids.prefix(25))
		let deleted = Array(ids.dropFirst(25).prefix(5))

		let (other, _) = try await realLibrary(password: "second machine", filled: false)
		#expect(await other.importLibrary(from: file, passphrase: nil) == ImportSummary(added: corpus.count))
		try await fill(other, with: Array(corpus.suffix(40)))
		let written = snapshot(other.notes.filter { exported[$0.id] == nil })
		try #require(written.count == 40)
		#expect(await other.exportLibrary(to: file, passphrase: nil))

		for id in edited { model.edit(id, (exported[id]?.body ?? "") + "\nedited after the export") }
		for id in deleted { await model.delete(id) }
		await model.flushPendingSaves()
		let kept = snapshot(model.notes)

		let summary = await model.importLibrary(from: file, passphrase: nil)

		#expect(summary == ImportSummary(added: 40, skipped: corpus.count))
		await model.lock()
		let relaunched = try await launch(in: directory, password: "correct horse battery")
		let restored = snapshot(relaunched.notes)
		#expect(restored == kept.merging(written) { $1 })
		for id in edited {
			#expect(restored[id]?.body == (exported[id]?.body ?? "") + "\nedited after the export")
		}
		#expect(deleted.allSatisfy { restored[$0] == nil })
	}

	@Test func changingThePasswordKeepsEveryNote() async throws {
		let directory = temporaryDirectory()
		let records = FileUnlockRecordStore(directory: directory)
		let unlocked = try await Unlock.setUp(password: "old password", in: directory, records: records) {
			var parameters = try Unlock.makeParameters()
			parameters.argon.m = Argon2.floor.m / 2
			return parameters
		}
		for body in corpus.prefix(200) { try await unlocked.store.save(sampleNote(body: body)) }
		let saved = try await snapshot(unlocked.store.liveNotes())
		await unlocked.store.close()
		let database = try Data(contentsOf: AppLock.databaseFile(in: directory))

		_ = try await Unlock.changePassword(from: "old password", to: "new password ✓", record: unlocked.record, in: directory, records: records)

		#expect(try Data(contentsOf: AppLock.databaseFile(in: directory)) == database)
		let recalibrated = try #require(try records.read())
		#expect(recalibrated.argon.m >= Argon2.floor.m)
		#expect(recalibrated.argon.t == Argon2.floor.t)
		#expect(recalibrated.localSalt != unlocked.record.localSalt)
		#expect(recalibrated.wrappedKey != unlocked.record.wrappedKey)
		let relaunched = try await launch(in: directory, password: "new password ✓")
		#expect(snapshot(relaunched.notes) == saved)
		await relaunched.lock()
		await relaunched.submit(password: "old password")
		#expect(relaunched.failure == .wrongPassword)
	}

	@Test func changingThePasswordFromTheAppKeepsEveryNote() async throws {
		let (model, directory) = try await realLibrary(password: "old password")
		let edited = try #require(model.selection)
		model.edit(edited, "typed just before the change")
		let saved = snapshot(model.notes)

		#expect(await model.changePassword(from: "old password", to: "new password ✓") == nil)
		await model.lock()

		let relaunched = try await launch(in: directory, password: "new password ✓")
		#expect(snapshot(relaunched.notes) == saved)
		await relaunched.lock()
		await relaunched.submit(password: "old password")
		#expect(relaunched.failure == .wrongPassword)
	}

	#if os(macOS)
		@Test func touchIDTurnedOnWithThePasswordUnlocksTheRelaunchedLibrary() async throws {
			let keys = FakeKeyStore()
			let directory = temporaryDirectory()
			let model = try await launch(in: directory, password: "correct horse battery", keyStore: keys)
			try await fill(model, with: corpus)
			let saved = snapshot(model.notes)

			#expect(await model.enableBiometricUnlock(password: "correct horse batter") == .wrongPassword)
			#expect(keys.storedKey == nil)
			try await turnOnTouchID(model, password: "correct horse battery")
			await model.lock()
			keys.reply(with: .miss)
			let missed = ContinuousClock.now
			#expect(await touch(model))
			#expect(model.touchID == .paused(.shaking))
			try await settle { model.touchID.listeningContext != nil }
			#expect(ContinuousClock.now - missed >= AppModel.Shake.duration)
			#expect(model.shake == AppModel.Shake(count: 1, isRunning: false))
			keys.reply(with: .key)
			#expect(await touch(model))
			#expect(model.phase == .unlocked)
			#expect(snapshot(model.notes) == saved)
			await model.close()

			let relaunched = AppModel(directory: directory, keyStore: keys)
			relaunched.start()
			#expect(relaunched.touchID == .paused(.inBackground))
			relaunched.appBecameActive()
			let glyph = PairedGlyph(try #require(relaunched.touchID.listeningContext))
			await relaunched.listen(through: glyph.view)

			#expect(relaunched.phase == .unlocked)
			#expect(relaunched.failure == nil)
			#expect(snapshot(relaunched.notes) == saved)
			#expect(keys.reasons == ["turn on Touch ID unlock", "unlock your notes", "unlock your notes", "unlock your notes"])
			#expect(keys.contexts.last === glyph.view.context)
			#expect(keys.contexts.allSatisfy(isInvalidated))
		}
	#endif
	@Test func setUpAfterACrashKeepsTheOrphanedNotes() async throws {
		let directory = temporaryDirectory()
		let orphan = try await openStore(at: AppLock.databaseFile(in: directory))
		for body in corpus.prefix(100) { try await orphan.save(sampleNote(body: body)) }
		let orphaned = try await snapshot(orphan.liveNotes())
		await orphan.close()

		let model = try await launch(in: directory, password: "fresh start")

		#expect(model.notes.isEmpty)
		let aside = try #require(try FileManager.default.contentsOfDirectory(atPath: directory.path).first { $0.hasPrefix("notes-set-aside-") && $0.hasSuffix(".db") })
		let kept = try await NoteStore.open(url: directory.appending(path: aside), key: databaseKey)
		#expect(try await snapshot(kept.liveNotes()) == orphaned)
	}

	@Test func erasingARealLibraryLeavesNothingToOpen() async throws {
		let (model, directory) = try await realLibrary(password: "forgotten password")
		await model.lock()

		await model.eraseLibrary()

		#expect(model.phase == .needsSetup)
		#expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
		let relaunched = AppModel(directory: directory)
		relaunched.start()
		#expect(relaunched.phase == .needsSetup)
		await relaunched.submit(password: "a new start")
		#expect(relaunched.phase == .unlocked)
		#expect(relaunched.notes.isEmpty)
	}

	private func run(_ tool: String, _ arguments: [String]) throws -> Int32 {
	#if os(macOS)
			let process = Process()
			process.executableURL = URL(fileURLWithPath: tool)
			process.arguments = arguments
			process.standardOutput = FileHandle.nullDevice
			process.standardError = FileHandle.nullDevice
			try process.run()
			process.waitUntilExit()
			return process.terminationStatus
		
	#else
			throw HostToolsUnavailable()
	#endif
	}
}
