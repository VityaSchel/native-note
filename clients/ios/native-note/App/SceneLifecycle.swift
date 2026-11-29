import NativeNoteKit
import SwiftUI

protocol AwayAware: AnyObject {
	func appBecameActive()
	func appResignedActive()
	func lockWhileAway()
}

extension AppModel: AwayAware {}

final class SceneLifecycle {
	private let model: any AwayAware
	private var isAway = true

	init(model: any AwayAware) {
		self.model = model
	}

	func phaseChanged(to phase: ScenePhase) {
		switch phase {
		case .background where !isAway:
			isAway = true
			model.appResignedActive()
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
