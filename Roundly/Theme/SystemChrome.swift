import SwiftUI

/// A toolbar button that takes the system's standard look for its role.
/// iOS 26+ draws the role's own symbol (close cross, confirm checkmark) on
/// Liquid Glass; earlier systems show the title as a text button.
struct ToolbarRoleButton: View {
    enum Kind { case cancel, close, confirm }

    let title: LocalizedStringKey
    let kind: Kind
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(role: role, action: action)
                .accessibilityLabel(Text(title))
        } else {
            Button(title, action: action)
                .fontWeight(kind == .confirm ? .semibold : .regular)
        }
    }

    @available(iOS 26.0, *)
    private var role: ButtonRole {
        switch kind {
        case .cancel: .cancel
        case .close: .close
        case .confirm: .confirm
        }
    }
}

/// Groups nearby Liquid Glass controls so the system renders them together.
/// Earlier systems get the content unchanged.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder let content: Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

private struct SheetBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            // Partial-height sheets are Liquid Glass; an opaque fill would hide it.
            content
        } else {
            content.background(AppTheme.background.ignoresSafeArea())
        }
    }
}

extension View {
    /// The app background for sheets, left to the system's glass on iOS 26+.
    func sheetBackground() -> some View {
        modifier(SheetBackground())
    }
}
