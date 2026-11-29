import NativeNoteKit
import SwiftUI
import Testing
import UIKit

@testable import NativeNote

@MainActor
struct PrivacyCoverTests {
	private func render(_ view: some View) throws -> UIImage {
		let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
		let window = UIWindow(windowScene: scene)
		window.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
		window.rootViewController = UIHostingController(rootView: view)
		window.isHidden = false
		defer { window.isHidden = true }
		window.layoutIfNeeded()
		RunLoop.main.run(until: .now.addingTimeInterval(0.3))
		return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
			window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
		}
	}

	private func colors(in image: UIImage) throws -> Int {
		let cgImage = try #require(image.cgImage)
		let width = cgImage.width, height = cgImage.height
		var pixels = [UInt8](repeating: 0, count: width * height * 4)
		let context = try #require(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
		context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
		var seen = Set<UInt32>()
		for index in stride(from: 0, to: pixels.count, by: 4 * 7) {
			seen.insert(UInt32(pixels[index]) << 16 | UInt32(pixels[index + 1]) << 8 | UInt32(pixels[index + 2]))
		}
		return seen.count
	}

	@Test func theAppSwitcherSnapshotShowsNoNotes() throws {
		let model = AppModel.previewing([Note.sample(1, "Bank PIN\n4321", minutesAgo: 1)])
		try #require(model.screen == .library)

		let shown = try colors(in: render(RootView(model: model, isActive: true)))
		let covered = try colors(in: render(RootView(model: model, isActive: false)))

		#expect(shown > 1)
		#expect(covered == 1)
	}
}
