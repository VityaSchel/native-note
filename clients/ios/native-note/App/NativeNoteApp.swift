import NativeNoteKit
import SwiftUI

@main
struct NativeNoteApp: App {
	@Environment(\.scenePhase) private var scenePhase
	@State private var model: AppModel
	@State private var lifecycle: SceneLifecycle

	init() {
		let model = AppModel()
		_model = State(initialValue: model)
		_lifecycle = State(initialValue: SceneLifecycle(model: model))
		if !Self.hostsTests { model.start() }
	}

	var body: some Scene {
		WindowGroup {
			RootView(model: model, isActive: scenePhase == .active)
				.onReceive(NotificationCenter.default.publisher(for: UIApplication.protectedDataWillBecomeUnavailableNotification)) { _ in
					lifecycle.protectedDataWillBecomeUnavailable()
				}
		}
		.onChange(of: scenePhase) { _, phase in lifecycle.phaseChanged(to: phase) }
	}

	static var hostsTests: Bool {
		ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
	}
}
