import SwiftUI

struct OnboardingView: View {
    let onContinue: () -> Void

    @Environment(StoreManager.self) private var pro
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    /// Hero title size scales with the user's preferred text size so
    /// "Roundly" stays readable at accessibility text sizes.
    @ScaledMetric(relativeTo: .largeTitle) private var heroTitleSize: CGFloat = 46

    var body: some View {
        ZStack {
            BrandBackground().ignoresSafeArea()
            FittingScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 16)
                    heroSection
                    Spacer(minLength: 24)
                    featuresSection
                    Spacer(minLength: 24)
                    continueButton
                        .padding(.bottom, 24)
                }
                .padding(.horizontal, 32)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Hero
    private var heroSection: some View {
        VStack(spacing: 20) {
            ZStack {
                // Respect Reduce Motion: skip the scale pops, keep the fade
                // (same pattern as FinishedView's trophy entrance).
                Circle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 120, height: 120)
                    .scaleEffect(reduceMotion ? 1 : (appeared ? 1 : 0.4))
                    .opacity(appeared ? 1 : 0)
                    .animation(.spring(response: 0.6, dampingFraction: 0.65).delay(0.1), value: appeared)

                Image(systemName: "timer")
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(.white)
                    .scaleEffect(reduceMotion ? 1 : (appeared ? 1 : 0.3))
                    .opacity(appeared ? 1 : 0)
                    .animation(.spring(response: 0.55, dampingFraction: 0.6).delay(0.2), value: appeared)
            }

            VStack(spacing: 10) {
                Text("Roundly")
                    .font(.system(size: heroTitleSize, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 12)
                    .animation(.easeOut(duration: 0.5).delay(0.3), value: appeared)

                Text("Intervaltimer voor sporters, coaches en kinesitherapeuten")
                    .font(.system(.title3, design: .rounded, weight: .medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 8)
                    .animation(.easeOut(duration: 0.5).delay(0.4), value: appeared)
            }
        }
        .onAppear { appeared = true }
    }

    // MARK: - Features
    private var featuresSection: some View {
        VStack(spacing: 16) {
            featureRow(
                icon: "slider.horizontal.3",
                title: "Snel instellen",
                sub: "Work, rest en ronden in één oogopslag"
            )
            featureRow(
                icon: "speaker.wave.2.fill",
                title: "Voice cues",
                sub: "Three, two, one — GO bij elke ronde"
            )
            // Say up front what's free and what Pro costs, so the paywall
            // later isn't a surprise.
            featureRow(
                icon: "heart.fill",
                title: "Roundly Pro",
                sub: proDescription
            )
        }
        .opacity(appeared ? 1 : 0)
        .animation(.easeOut(duration: 0.5).delay(0.5), value: appeared)
    }

    /// The price comes from the App Store, so it's right in every country;
    /// without it (offline) the text just says it's a one-time purchase.
    private var proDescription: LocalizedStringKey {
        if let price = pro.displayPrice {
            "De timer is gratis. Favorieten en kleurthema's ontgrendel je eenmalig voor \(price)."
        } else {
            "De timer is gratis. Favorieten en kleurthema's ontgrendel je met één aankoop."
        }
    }

    private func featureRow(icon: String, title: LocalizedStringKey, sub: LocalizedStringKey) -> some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.2))
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .foregroundStyle(.white)
                    .font(.headline.weight(.semibold))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(.headline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white)
                Text(sub)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(16)
        .background(Color.black.opacity(0.22))
        .clipShape(.rect(cornerRadius: 18))
    }

    // MARK: - Continue
    private var continueButton: some View {
        Button(action: onContinue) {
            Text("Aan de slag")
                .font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(Color(hex: 0xAC5535))
                .frame(maxWidth: .infinity, minHeight: 24)
                .padding(.vertical, 16)
                .background(.white, in: .capsule)
        }
        .buttonStyle(PressableButtonStyle())
        .opacity(appeared ? 1 : 0)
        .animation(.easeOut(duration: 0.5).delay(0.65), value: appeared)
    }
}

#Preview {
    OnboardingView {}
        .environment(StoreManager())
}
