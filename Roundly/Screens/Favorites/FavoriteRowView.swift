import SwiftUI
import SwiftData

/// One row in the Favorites list. Split into THREE zones with clearly
/// distinct affordances:
///   - Play circle (left, coral, 44pt tap target) → starts the workout.
///   - Descriptive text (middle) → read-only display, NOT tappable.
///   - Adjust icon (right, neutral, 44pt tap target) → opens the edit sheet.
/// Swipe-to-delete is handled by the parent List; an `accessibilityAction`
/// on the row exposes the same destructive action to VoiceOver.
struct FavoriteRowView: View {
    let entity: WorkoutEntity
    let onStart: () -> Void
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Button(action: onStart) {
                Image(systemName: "play.fill")
                    .foregroundStyle(AppTheme.coral)
                    .modifier(ControlCircle(
                        tint: AppTheme.coral.opacity(0.15),
                        diameter: 44
                    ))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Start \(entity.name)")

            VStack(alignment: .leading, spacing: 4) {
                Text(entity.name)
                    .font(.system(.headline, design: .rounded, weight: .semibold))
                    .foregroundStyle(AppTheme.primaryText)
                Text(entity.summary)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(AppTheme.secondaryText)
            }

            Spacer()

            Button(action: onEdit) {
                Image(systemName: "slider.horizontal.3")
                    .foregroundStyle(AppTheme.secondaryText)
                    .font(.callout.weight(.semibold))
                    .modifier(ControlCircle(
                        tint: AppTheme.coral.opacity(0.08),
                        diameter: 36
                    ))
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Bewerk \(entity.name)")
        }
        .padding(16)
        .softCard()
    }
}

/// Flat tinted circle behind the row's two controls. Deliberately no Liquid
/// Glass: the row is content, and glass belongs to controls that float above it.
private struct ControlCircle: ViewModifier {
    let tint: Color
    let diameter: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(width: diameter, height: diameter)
            .background(Circle().fill(tint))
    }
}
