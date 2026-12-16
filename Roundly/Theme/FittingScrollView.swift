import SwiftUI

/// Full-height layout that only starts scrolling once its content no longer
/// fits — small screens or large Dynamic Type sizes. Content gets at least the
/// container's height, so `Spacer`s keep distributing it when there is room.
struct FittingScrollView<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content.frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
    }
}
