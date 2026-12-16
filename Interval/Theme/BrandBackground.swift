import SwiftUI

/// Full-screen coral backdrop shared by the welcome and Pro screens.
///
/// Decorative blobs — sizes scale with the container via
/// `containerRelativeFrame`. Corner-bleed offsets scale with the blob's
/// own size via `visualEffect`, so the proportions look right from
/// iPhone SE all the way to 13" iPad without device-specific tuning.
struct BrandBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0xDB755C), Color(hex: 0xCE6750), Color(hex: 0xBF5E40)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color.white.opacity(0.07))
                .containerRelativeFrame(.horizontal) { width, _ in width * 0.85 }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .visualEffect { content, proxy in
                    content.offset(x: proxy.size.width * 0.1, y: -proxy.size.height * 0.1)
                }
            Circle()
                .fill(Color(hex: 0xF4B860).opacity(0.1))
                .containerRelativeFrame(.horizontal) { width, _ in width * 0.65 }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .visualEffect { content, proxy in
                    content.offset(x: -proxy.size.width * 0.08, y: proxy.size.height * 0.08)
                }
        }
    }
}
