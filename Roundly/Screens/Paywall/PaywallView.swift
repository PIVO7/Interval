import SwiftUI
import StoreKit

/// Full-screen "Roundly Pro" unlock paywall, shown the moment a free user tries
/// to save a favorite. Deliberately framed around the value the user just
/// reached for (saving + reusing named workouts) rather than a generic
/// feature wall.
///
/// `onUnlocked` fires after a successful purchase or restore so the caller can
/// immediately continue the action the user intended (open the save sheet).
struct PaywallView: View {
    var onUnlocked: () -> Void = {}

    @Environment(StoreManager.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var showError = false
    @State private var showPending = false
    @State private var showNothingToRestore = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            BrandBackground().ignoresSafeArea()
            FittingScrollView {
                VStack(spacing: 0) {
                    hero
                        .padding(.top, 40)
                    Spacer(minLength: 24)
                    benefits
                    Spacer(minLength: 24)
                    purchaseSection
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 16)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            closeButton
        }
        .alert("Aankoop niet gelukt", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Er is niets in rekening gebracht. Probeer het later opnieuw.")
        }
        .alert("Geen aankoop gevonden", isPresented: $showNothingToRestore) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Er is geen eerdere aankoop gevonden op dit Apple-account.")
        }
        .alert("Aankoop in behandeling", isPresented: $showPending) {
            Button("OK", role: .cancel) { dismiss() }
        } message: {
            Text("Je aankoop wacht op goedkeuring. Zodra die rond is, wordt Roundly Pro automatisch ontgrendeld.")
        }
        // The launch-time product load may have failed (offline, store
        // hiccup) — try again whenever the paywall opens.
        .task { await store.loadProductIfNeeded() }
    }

    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .liquidGlassSurface(in: .circle)
        }
        // Keeps the symbol inside its circle at the largest text sizes.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel(Text("Sluit"))
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    // MARK: - Hero
    private var hero: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 88, height: 88)
                Image(systemName: "heart.fill")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
            VStack(spacing: 10) {
                Text("Roundly Pro")
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                Text("Je favoriete trainingen, altijd bij de hand")
                    .font(.system(.title, design: .rounded, weight: .black))
                    .accessibilityAddTraits(.isHeader)
            }
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Benefits
    private var benefits: some View {
        VStack(alignment: .leading, spacing: 20) {
            benefitRow(
                icon: "square.and.arrow.down.fill",
                title: "Onbeperkt opslaan",
                subtitle: "Bewaar je intervallen en start ze opnieuw met één tik."
            )
            benefitRow(
                icon: "icloud.fill",
                title: "Op iPhone en iPad",
                subtitle: "Je favorieten synchroniseren automatisch via iCloud."
            )
            benefitRow(
                icon: "paintpalette.fill",
                title: "Trainingskleuren",
                subtitle: "Kies je favoriete kleuren voor je timer."
            )
            themePreview
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.22))
        .clipShape(.rect(cornerRadius: 24))
    }

    /// The real themes, so people see what they're buying.
    private var themePreview: some View {
        HStack(spacing: 8) {
            ForEach(PhaseTheme.all) { theme in
                HStack(spacing: 0) {
                    Rectangle().fill(theme.workSwatch)
                    Rectangle().fill(theme.restSwatch)
                }
                .frame(height: 36)
                .frame(maxWidth: .infinity)
                .clipShape(.rect(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.5), lineWidth: 1)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func benefitRow(icon: String, title: LocalizedStringKey, subtitle: LocalizedStringKey) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.headline)
                .frame(width: 44, height: 44)
                .background(Color.white.opacity(0.2), in: .rect(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(.headline, design: .rounded, weight: .semibold))
                Text(subtitle)
                    .font(.system(.subheadline, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Purchase
    private var purchaseSection: some View {
        VStack(spacing: 8) {
            if FavoritesStore.isUnavailable {
                Text("Je favorieten zijn nu niet beschikbaar. Start Roundly opnieuw en probeer het nog eens.")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            } else if store.product == nil, store.productLoadFailed, !store.isLoadingProduct {
                Text("De App Store is niet bereikbaar. Controleer je verbinding en probeer opnieuw.")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                Task {
                    if store.product == nil {
                        await store.loadProduct()
                    } else {
                        await buy()
                    }
                }
            } label: {
                ZStack {
                    if store.purchaseInFlight || store.isLoadingProduct {
                        ProgressView().tint(Self.ctaText)
                    } else {
                        Text(buyButtonTitle)
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 24)
                .padding(.vertical, 16)
                .padding(.horizontal, 20)
                .foregroundStyle(Self.ctaText)
                .background(.white, in: .capsule)
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(store.purchaseInFlight || store.isLoadingProduct || FavoritesStore.isUnavailable)
            .opacity(FavoritesStore.isUnavailable ? 0.5 : 1)

            Text("Eenmalige aankoop. Geen abonnement.")
                .font(.system(.subheadline, design: .rounded, weight: .medium))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            Button {
                Task { await restore() }
            } label: {
                Text("Herstel aankopen")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .disabled(store.purchaseInFlight)
        }
    }

    /// The light-mode `coralText`; the button stays white in dark mode too.
    private static let ctaText = Color(hex: 0xAC5535)

    private var buyButtonTitle: LocalizedStringKey {
        if store.product == nil, store.productLoadFailed {
            return "Opnieuw proberen"
        }
        if let price = store.displayPrice {
            return "Ontgrendel Roundly Pro · \(price)"
        }
        return "Ontgrendel Roundly Pro"
    }

    // MARK: - Actions
    private func buy() async {
        switch await store.purchase() {
        case .success:
            onUnlocked()
            dismiss()
        case .pending:
            showPending = true
        case .failed:
            showError = true
        case .cancelled:
            break // user backed out — stay on the paywall, say nothing
        }
    }

    private func restore() async {
        do {
            try await store.restore()
        } catch StoreKitError.userCancelled {
            return // Backed out of the App Store sign-in — stay quiet.
        } catch {
            showError = true
            return
        }
        if store.isUnlocked {
            onUnlocked()
            dismiss()
        } else {
            // A restore that finds nothing must not end in silence — App
            // Review taps this button on a fresh account and expects feedback.
            showNothingToRestore = true
        }
    }
}

#Preview {
    PaywallView()
        .environment(StoreManager())
}
