import Foundation
import SwiftUI
import Synchronization
import Testing

@testable import NativeNote
@testable import NativeNoteKit

@MainActor @Suite(.scratch, .timeLimit(.minutes(1)))
struct AwayLockTests {
	private let lockTimer = Alarm()

	private func library() async throws -> (AppModel, SceneLifecycle) {
		let (model, _) = try await unlockedModel { [lockTimer] in .testing(in: $0, autoLockTimer: lockTimer.sleep) }
		try await fill(model, with: ["private"])
		let lifecycle = SceneLifecycle(model: model)
		lifecycle.phaseChanged(to: .active)
		return (model, lifecycle)
	}

	@Test func aFaceIDPromptOrControlCenterStartsNoAutoLock() async throws {
		let (model, lifecycle) = try await library()
		model.changeAutoLock(to: .immediately)

		lifecycle.phaseChanged(to: .inactive)
		lifecycle.phaseChanged(to: .active)

		#expect(model.phase == .unlocked)
		#expect(await lockTimer.started == 0)
	}

	@Test func goingToTheBackgroundStartsTheAutoLockDelay() async throws {
		let (model, lifecycle) = try await library()

		lifecycle.phaseChanged(to: .inactive)
		lifecycle.phaseChanged(to: .background)
		try await settle { await lockTimer.sleeping == 1 }
		#expect(await lockTimer.requested == [.seconds(60)])
		await lockTimer.ring()
		try await settle { model.phase == .locked }

		#expect(model.notes.isEmpty)
	}

	@Test func immediatelyLocksOnGoingToTheBackground() async throws {
		let (model, lifecycle) = try await library()
		model.changeAutoLock(to: .immediately)

		lifecycle.phaseChanged(to: .background)

		#expect(model.phase == .locked)
	}

	@Test func lockingTheDeviceLocksEvenWithAFiveMinuteDelay() async throws {
		let (model, lifecycle) = try await library()
		model.changeAutoLock(to: .afterFiveMinutes)

		lifecycle.protectedDataWillBecomeUnavailable()
		try await settle { model.phase == .locked }

		#expect(model.notes.isEmpty)
	}
}
