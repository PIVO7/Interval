import SwiftUI

struct CountdownView: View {
    let count: Int
    /// Larger than 1 on iPad, see `ActiveTrainingView`.
    var scale: CGFloat = 1

    /// Massive "3 / 2 / 1 / GO" text scales with Dynamic Type so users on
    /// larger accessibility sizes still get the hero treatment.
    @ScaledMetric(relativeTo: .largeTitle) private var countdownSize: CGFloat = 96

    var body: some View {
        VStack(spacing: 20) {
            Text("Klaar voor de start?")
                .font(.system(scale > 1 ? .largeTitle : .title2, design: .rounded, weight: .semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 200 * scale, height: 200 * scale)
                // No "GO!" state: the engine advances to .work in the same
                // update that the count would reach 0, so 0 never renders —
                // the workStart voice cue marks the start instead.
                Text(verbatim: "\(count)")
                    .font(.system(size: countdownSize * scale, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: 170 * scale)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.appSmooth, value: count)
            }
            // VoiceOver: ensure each tick is announced even though the
            // change is purely visual (numericText transition). Without
            // `updatesFrequently` + a stable label the assistive layer
            // falls silent during the countdown.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(count)"))
            .accessibilityAddTraits(.updatesFrequently)

            Text("Begin...")
                .font(.system(.callout, design: .rounded))
                .foregroundStyle(.white)
        }
    }
}

#Preview {
    ZStack {
        LinearGradient(
            colors: [AppTheme.coral, AppTheme.coralDeep],
            startPoint: .topLeading, endPoint: .bottomTrailing
        ).ignoresSafeArea()
        CountdownView(count: 3)
    }
}
