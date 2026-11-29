import SwiftUI

struct PrivacyCover: View {
	var body: some View {
		Rectangle()
			.fill(.background)
			.ignoresSafeArea()
			.accessibilityHidden(true)
	}
}
