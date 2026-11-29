import Testing

@testable import NativeNoteKit

struct HostToolsUnavailable: Error {}

extension Trait where Self == ConditionTrait {
	static var launchesHostTools: Self {
		#if os(macOS)
			.enabled(if: true)
		#else
			.disabled("Launches tools on the host, which the iOS simulator cannot")
		#endif
	}
}

extension MachineKey {
	static var isEmulated: Bool {
		#if targetEnvironment(simulator)
			true
		#else
			false
		#endif
	}
}
