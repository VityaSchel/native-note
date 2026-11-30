import NativeNoteKit
import SwiftUI
import UIKit

protocol AwayAware: AnyObject {
	func appBecameActive()
	func appResignedActive()
	func lockWhileAway()
	func flushPendingSaves() async -> Bool
}

extension AppModel: AwayAware {}

final class SceneLifecycle {
	private let model: any AwayAware
	private var isAway = true

	init(model: any AwayAware) {
		self.model = model
	}

	private func saveInTheBackground() {
		let task = UIApplication.shared.beginBackgroundTask(withName: "Saving notes")
		Task {
			_ = await model.flushPendingSaves()
			UIApplication.shared.endBackgroundTask(task)
		}
	}

	func phaseChanged(to phase: ScenePhase) {
		switch phase {
		case .background where !isAway:
			isAway = true
			model.appResignedActive()
			saveInTheBackground()
		case .active where isAway:
			isAway = false
			model.appBecameActive()
		default:
			break
		}
	}

	func protectedDataWillBecomeUnavailable() {
		model.lockWhileAway()
	}
}
