import SwiftUI

/// Compact tappable row showing label + current value, used inside a softCard
/// container with `InlineTimeWheel` / `InlineRoundsWheel` for a Calendar-style
/// accordion.
///
/// Affordances:
/// - Value text is always rendered in `tint` colour to signal interactivity
///   (vs. Apple Calendar which uses grey — we deviate here because the row is
///   not in a system form context, so it needs to read as a button)
/// - When expanded (`isSelected`), the value gains a subtle pill background in
///   the tint colour, mirroring DatePicker `.compact` chips
/// - Custom `RowButtonStyle` adds a press-down highlight so the whole row
///   reads as a tap target
struct ValuePickerRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let tint: Color
    /// Darker variant of `tint` used for the icon and the value, so the two
    /// ends of the row read as a pair — the base tints
    /// don't reach 4.5:1 on the light chip fill. Defaults to `tint` for
    /// callers that pass an already-accessible colour.
    var textTint: Color? = nil
    let value: String
    let isSelected: Bool
    /// One-shot "this is tappable" pulse on the value chip. Used for first-launch
    /// onboarding nudge. Defaults to false.
    var isNudging: Bool = false
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .headline) private var iconSize: CGFloat = 36

    var body: some View {
        Button(action: action) {
            // At accessibility text sizes the value chip drops below the
            // title instead of squeezing it into truncation.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(HStackLayout(spacing: 14))
            layout {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(tint.opacity(fillOpacity))
                            .frame(width: iconSize, height: iconSize)
                        Image(systemName: systemImage)
                            .foregroundStyle(textTint ?? tint)
                            .font(.callout.weight(.bold))
                    }
                    Text(title)
                        .font(.system(.headline, design: .rounded, weight: .semibold))
                        .foregroundStyle(AppTheme.primaryText)
                }
                HStack(spacing: 14) {
                    Spacer(minLength: 0)
                    valueChip
                    // Permanent tap affordance — the first-launch nudge pulses
                    // once and never again, so the chevron is what tells
                    // returning users the row expands. Flips with the accordion.
                    Image(systemName: "chevron.down")
                        .font(.system(.caption2, weight: .bold))
                        .foregroundStyle(AppTheme.secondaryText.opacity(0.7))
                        .rotationEffect(.degrees(isSelected ? -180 : 0))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(tint.opacity(isSelected ? 0.05 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowButtonStyle())
        // VoiceOver: "Inspanning, 0:30, button" and announces the
        // expanded state like a disclosure row.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: value))
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var valueChip: some View {
        Text(verbatim: value)
            .font(.system(.body, design: .rounded, weight: .bold).monospacedDigit())
            .foregroundStyle(textTint ?? tint)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(tint.opacity(chipOpacity))
            )
            .scaleEffect(isNudging ? 1.10 : 1.0)
            // No `isSelected` animation here on purpose — the chip
            // background change inherits the parent's accordion animation
            // so the chip pill, the row tint, and the wheel all finish
            // in sync. Bounce stays for the first-launch nudge only.
            .animation(.appBounce, value: isNudging)
    }

    private var chipOpacity: Double { isNudging ? 0.32 : fillOpacity }

    /// Shared by the icon circle and the value chip.
    private var fillOpacity: Double { isSelected ? 0.22 : 0.12 }
}

/// Press-down highlight + subtle scale so tapping feels tactile. Tuned fast
/// (0.12s) so the response feels immediate rather than alive.
private struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Rectangle()
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.06 : 0))
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
