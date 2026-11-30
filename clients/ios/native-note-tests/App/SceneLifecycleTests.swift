import SwiftUI
import Testing

@testable import NativeNote

@MainActor
private final class Recorder: AwayAware {
	private(set) var calls: [String] = []

	func appBecameActive() { calls.append("active") }
	func appResignedActive() { calls.append("away") }
	func lockWhileAway() { calls.append("lock") }
	func flushPendingSaves() async -> Bool { true }
}

@MainActor
struct SceneLifecycleTests {
	@Test func launchingCountsAsBecomingActiveOnce() {
		let recorder = Recorder()
		let lifecycle = SceneLifecycle(model: recorder)

		lifecycle.phaseChanged(to: .inactive)
		lifecycle.phaseChanged(to: .active)

		#expect(recorder.calls == ["active"])
	}

	@Test func faceIDControlCenterAndNotificationsDoNotCountAsLeaving() {
		let recorder = Recorder()
		let lifecycle = SceneLifecycle(model: recorder)
		lifecycle.phaseChanged(to: .active)

		lifecycle.phaseChanged(to: .inactive)
		lifecycle.phaseChanged(to: .active)

		#expect(recorder.calls == ["active"])
	}

	@Test func goingToTheBackgroundLeavesAndComingBackReturns() {
		let recorder = Recorder()
		let lifecycle = SceneLifecycle(model: recorder)
		lifecycle.phaseChanged(to: .active)

		lifecycle.phaseChanged(to: .inactive)
		lifecycle.phaseChanged(to: .background)
		lifecycle.phaseChanged(to: .inactive)
		lifecycle.phaseChanged(to: .active)

		#expect(recorder.calls == ["active", "away", "active"])
	}

	@Test func lockingTheDeviceLocksAtOnce() {
		let recorder = Recorder()
		let lifecycle = SceneLifecycle(model: recorder)

		lifecycle.protectedDataWillBecomeUnavailable()

		#expect(recorder.calls == ["lock"])
	}
}
