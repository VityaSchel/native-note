import Foundation
import Synchronization
import Testing

@testable import NativeNoteKit

@MainActor @Suite(.scratch, .timeLimit(.minutes(1)))
struct AutoLockTests {
	private final class Clock: Sendable {
		private let instant = Mutex(ContinuousClock.now)

		var now: @Sendable () -> ContinuousClock.Instant {
			{ self.instant.withLock { $0 } }
		}

		func advance(by duration: Duration) {
			instant.withLock { $0 += duration }
		}
	}

	private let lockTimer = Alarm()
	private let clock = Clock()

	private func library(holding bodies: [String] = ["private"]) async throws -> (AppModel, URL) {
		let (model, directory) = try await unlockedModel { [lockTimer, clock] in
			.testing(in: $0, autoLockTimer: lockTimer.sleep, now: clock.now)
		}
		try await fill(model, with: bodies)
		return (model, directory)
	}

	@Test func leavingLocksOnceTheDelayRunsOut() async throws {
		let (model, _) = try await library()

		model.appResignedActive()
		try await settle { await lockTimer.sleeping == 1 }
		#expect(await lockTimer.requested == [.seconds(60)])
		#expect(model.phase == .unlocked)
		clock.advance(by: .seconds(60))
		await lockTimer.ring()
		try await settle { model.phase == .locked && model.store == nil }

		#expect(model.notes.isEmpty)
	}

	@Test func comingBackBeforeTheDelayRunsOutKeepsTheLibraryOpen() async throws {
		let (model, _) = try await library()

		model.appResignedActive()
		try await settle { await lockTimer.sleeping == 1 }
		clock.advance(by: .seconds(59))
		model.appBecameActive()
		try await settle { await lockTimer.sleeping == 0 }
		await lockTimer.ring()
		try await Task.sleep(for: .milliseconds(100))

		#expect(model.phase == .unlocked)
		#expect(model.notes.map(\.body) == ["private"])
	}

	@Test func comingBackAfterALateTimerLocksBeforeTheLibraryIsShown() async throws {
		let (model, _) = try await library()

		model.appResignedActive()
		try await settle { await lockTimer.sleeping == 1 }
		clock.advance(by: .seconds(61))
		model.appBecameActive()

		#expect(model.phase == .locked)
		#expect(model.notes.isEmpty)
	}

	@Test func immediatelyLocksOnLeaving() async throws {
		let (model, _) = try await library()
		model.changeAutoLock(to: .immediately)

		model.appResignedActive()

		#expect(model.phase == .locked)
		#expect(await lockTimer.started == 0)
	}

	@Test func afterFiveMinutesWaitsFiveMinutes() async throws {
		let (model, _) = try await library()
		model.changeAutoLock(to: .afterFiveMinutes)

		model.appResignedActive()
		try await settle { await lockTimer.sleeping == 1 }

		#expect(await lockTimer.requested == [.seconds(300)])
		#expect(model.phase == .unlocked)
	}

	@Test func aTimerFromBeforeSleepDoesNotLockTheNextUnlock() async throws {
		let (model, _) = try await library()

		model.appResignedActive()
		try await settle { await lockTimer.sleeping == 1 }
		model.lockWhileAway()
		try await settle { model.phase == .locked && model.store == nil }
		try await settle { await lockTimer.sleeping == 0 }
		await model.unlock(password: workspacePassword)
		model.appBecameActive()
		await lockTimer.ring()
		try await Task.sleep(for: .milliseconds(100))

		#expect(model.phase == .unlocked)
		#expect(model.notes.map(\.body) == ["private"])
	}

	@Test func leavingWhileLockedStartsNoTimer() async throws {
		let (model, _) = try await library()
		await model.lock()

		model.appResignedActive()
		try await Task.sleep(for: .milliseconds(200))

		#expect(await lockTimer.started == 0)
		#expect(model.phase == .locked)
	}

	@Test func theChoiceIsKeptNextToTheLibraryAndReadWhileLocked() async throws {
		let (model, directory) = try await library()
		#expect(model.autoLock == .afterOneMinute)

		model.changeAutoLock(to: .afterFiveMinutes)
		try await settle { AutoLock.stored(in: directory) == .afterFiveMinutes }
		let relaunched = AppModel.testing(in: directory)
		relaunched.start()

		#expect(relaunched.phase == .locked)
		#expect(relaunched.autoLock == .afterFiveMinutes)
		#expect(try String(contentsOf: AutoLock.file(in: directory), encoding: .utf8) == "300")
	}

	@Test(arguments: ["42", "soon", "", "-60"])
	func anUnknownStoredValueLocksImmediately(stored: String) async throws {
		let (model, directory) = try await library()
		try Data(stored.utf8).write(to: AutoLock.file(in: directory))

		await model.lock()
		model.start()

		#expect(model.autoLock == .immediately)
	}

	@Test func erasingTheLibraryForgetsTheChoice() async throws {
		let (model, directory) = try await library()
		model.changeAutoLock(to: .immediately)
		try await settle { AutoLock.stored(in: directory) == .immediately }

		await model.lock()
		await model.eraseLibrary()

		#expect(!FileManager.default.fileExists(atPath: AutoLock.file(in: directory).path))
		#expect(model.autoLock == .afterOneMinute)
		#expect(model.phase == .needsSetup)
	}
}
