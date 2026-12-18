import SwiftUI
import CloudKit
import StoreKit

struct SettingsView: View {
    @Environment(AudioSettings.self) private var audioSettings
    @Environment(AppearanceSettings.self) private var appearance
    @Environment(StoreManager.self) private var pro

    /// Nil until iCloud has answered.
    @State private var iCloudAvailable: Bool?
    @State private var showPaywall = false
    @State private var restoreInFlight = false
    @State private var showNothingToRestore = false
    @State private var showRestoreError = false
    @State private var showPrivacyPolicy = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 20) {
                        // Pro upgrade/restore card; hidden only when the app
                        // ships free (StoreManager.freeForEveryone).
                        if !StoreManager.freeForEveryone { proSection }
                        signalSection
                        appearanceSection
                        themeSection
                        privacyButton
                        madeByLink
                    }
                    .padding(20)
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Instellingen")
            .task {
                await updateICloudStatus()
                for await _ in NotificationCenter.default.notifications(named: .CKAccountChanged) {
                    await updateICloudStatus()
                }
            }
            .fullScreenCover(isPresented: $showPaywall) {
                PaywallView()
            }
            .sheet(isPresented: $showPrivacyPolicy) {
                PrivacyPolicyView()
            }
            .alert("Geen aankoop gevonden", isPresented: $showNothingToRestore) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Er is geen eerdere aankoop gevonden op dit Apple-account.")
            }
            .alert("Herstellen mislukt", isPresented: $showRestoreError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("De App Store is niet bereikbaar. Controleer je verbinding en probeer opnieuw.")
            }
        }
    }

    // MARK: - Pro
    private var proSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Roundly Pro")
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    ZStack {
                        Circle().fill(AppTheme.coral.opacity(0.18)).frame(width: 36, height: 36)
                        Image(systemName: pro.isUnlocked ? "checkmark.seal.fill" : "heart.fill")
                            .foregroundStyle(AppTheme.coral)
                            .font(.callout)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pro.isUnlocked ? "Roundly Pro actief" : "Bewaar je favorieten")
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .foregroundStyle(AppTheme.primaryText)
                        Text(pro.isUnlocked
                             ? "Bedankt! Je kunt onbeperkt favorieten opslaan."
                             : "Eenmalig ontgrendelen om workouts te bewaren.")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    if !pro.isUnlocked {
                        Button("Ontgrendel") { showPaywall = true }
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .foregroundStyle(AppTheme.coralText)
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                if pro.isUnlocked {
                    if let iCloudAvailable {
                        Divider().padding(.leading, 60)
                        iCloudRow(available: iCloudAvailable)
                    }
                } else {
                    Divider().padding(.leading, 60)
                    Button {
                        Task { await restorePurchases() }
                    } label: {
                        HStack(spacing: 14) {
                            ZStack {
                                Circle().fill(AppTheme.sage.opacity(0.18)).frame(width: 30, height: 30)
                                Image(systemName: "arrow.clockwise").foregroundStyle(AppTheme.sage).font(.caption)
                            }
                            Text("Herstel aankopen")
                                .font(.system(.body, design: .rounded))
                                .foregroundStyle(AppTheme.primaryText)
                            Spacer()
                            if restoreInFlight {
                                ProgressView()
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(restoreInFlight)
                }
            }
            .softCard()
        }
        .animation(.appSmooth, value: pro.isUnlocked)
    }

    private func restorePurchases() async {
        restoreInFlight = true
        defer { restoreInFlight = false }
        do {
            try await pro.restore()
            showNothingToRestore = !pro.isUnlocked
        } catch StoreKitError.userCancelled {
            // User backed out of the App Store sign-in — nothing to report.
        } catch {
            showRestoreError = true
        }
    }

    // MARK: - iCloud
    /// Favorites sync by themselves; this only tells whether iCloud is on, so
    /// nobody has to guess why a favorite doesn't show up elsewhere.
    private func iCloudRow(available: Bool) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(AppTheme.sage.opacity(0.18)).frame(width: 30, height: 30)
                Image(systemName: available ? "checkmark.icloud.fill" : "exclamationmark.icloud.fill")
                    .foregroundStyle(AppTheme.sage)
                    .font(.caption)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("iCloud-synchronisatie")
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(AppTheme.primaryText)
                Text(FavoritesStore.isUnavailable
                     ? "Je favorieten zijn nu niet beschikbaar. Start Roundly opnieuw en probeer het nog eens."
                     : available
                     ? "Je favorieten staan op al je apparaten met hetzelfde Apple-account."
                     : "iCloud is niet beschikbaar. Je favorieten staan nu alleen op dit toestel.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(AppTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func updateICloudStatus() async {
        // An account alone isn't enough: the app may have fallen back to a
        // store without iCloud.
        guard FavoritesStore.isCloudBacked else {
            iCloudAvailable = false
            return
        }
        let container = CKContainer(identifier: FavoritesStore.cloudContainerID)
        iCloudAvailable = (try? await container.accountStatus()) == .available
    }

    // MARK: - Signal tones & haptics
    private var signalSection: some View {
        @Bindable var audioSettings = audioSettings
        return VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Signalen")
            VStack(spacing: 0) {
                toggleRow(
                    icon: "bell.badge.fill",
                    tint: AppTheme.amber,
                    label: "Signaaltonen",
                    sub: "Toon bij start work/rest en laatste 3s",
                    isOn: $audioSettings.signalTonesEnabled
                )
                Divider().padding(.leading, 60)
                toggleRow(
                    icon: "waveform",
                    tint: AppTheme.coral,
                    label: "Haptic feedback",
                    sub: "Trillen bij elke fase-overgang",
                    isOn: $audioSettings.hapticsEnabled
                )
            }
            .softCard()
        }
    }

    // MARK: - Appearance
    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Weergave")
            VStack(spacing: 0) {
                // Array(enumerated()) wrap is required for ForEach until
                // iOS 26 — EnumeratedSequence only conforms to
                // RandomAccessCollection on iOS 26+, and we deploy to 18.
                ForEach(Array(AppearanceMode.allCases.enumerated()), id: \.element.id) { idx, mode in
                    Button {
                        appearance.mode = mode
                    } label: {
                        appearanceRow(mode: mode, selected: appearance.mode == mode)
                    }
                    .buttonStyle(.plain)
                    if idx < AppearanceMode.allCases.count - 1 {
                        Divider().padding(.leading, 60)
                    }
                }
            }
            .softCard()
        }
        .animation(.appSmooth, value: appearance.mode)
    }

    // MARK: - Workout colours (Pro)
    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                sectionHeader("Trainingskleuren")
                if !pro.isUnlocked { proBadge }
                Spacer()
            }
            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(PhaseTheme.all) { theme in
                        themeChip(theme)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .scrollIndicators(.hidden)
            .softCard()
        }
        .animation(.appSmooth, value: appearance.phaseThemeID)
    }

    private var proBadge: some View {
        Text("Pro")
            .font(.system(.caption2, design: .rounded, weight: .bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Capsule().fill(AppTheme.coral.opacity(0.18)))
            .foregroundStyle(AppTheme.coralText)
    }

    private func themeChip(_ theme: PhaseTheme) -> some View {
        let selected = appearance.phaseThemeID == theme.id
        return Button {
            selectTheme(theme)
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    // Work / rest gradients split down the middle.
                    HStack(spacing: 0) {
                        Rectangle().fill(theme.workSwatch)
                        Rectangle().fill(theme.restSwatch)
                    }
                    .frame(width: 76, height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(selected ? AppTheme.primaryText : AppTheme.secondaryText.opacity(0.25),
                                lineWidth: selected ? 3 : 1)
                        .frame(width: 76, height: 76)

                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.25), radius: 2)
                    } else if !pro.isUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.white)
                            .padding(5)
                            .background(Circle().fill(.black.opacity(0.28)))
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            .padding(6)
                    }
                }
                Text(theme.name)
                    .font(.system(.caption, design: .rounded, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? AppTheme.primaryText : AppTheme.secondaryText)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pro.isUnlocked
                            ? Text(theme.name)
                            : Text("\(theme.name), Pro-functie, vergrendeld"))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(pro.isUnlocked
                           ? Text("Selecteer kleurenthema")
                           : Text("Ontgrendel met Roundly Pro"))
    }

    /// Pro gate: free users tapping a *locked* theme get the paywall; the
    /// already-active theme is theirs regardless of Pro, so tapping it is a
    /// no-op rather than a paywall dead-end.
    private func selectTheme(_ theme: PhaseTheme) {
        guard appearance.phaseThemeID != theme.id else { return }
        if pro.isUnlocked {
            appearance.phaseThemeID = theme.id
        } else {
            showPaywall = true
        }
    }

    private func appearanceRow(mode: AppearanceMode, selected: Bool) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(AppTheme.coral.opacity(0.15))
                    .frame(width: 30, height: 30)
                Image(systemName: mode.icon)
                    .foregroundStyle(AppTheme.coral)
                    .font(.caption)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(mode.displayName)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(AppTheme.primaryText)
                Text(mode.subtitle)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(AppTheme.secondaryText)
            }
            Spacer()
            if selected {
                Image(systemName: "checkmark")
                    .foregroundStyle(AppTheme.coralText)
                    .font(.callout.weight(.semibold))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Privacy
    private var privacyButton: some View {
        Button {
            showPrivacyPolicy = true
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(AppTheme.sage.opacity(0.18)).frame(width: 30, height: 30)
                    Image(systemName: "hand.raised.fill").foregroundStyle(AppTheme.sage).font(.caption)
                }
                Text("Privacybeleid")
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(AppTheme.primaryText)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .softCard()
    }

    // MARK: - PIVOT
    private var madeByLink: some View {
        Link(destination: URL(string: "https://pivot-studio.be")!) {
            Text("Made by PIVOT")
                .font(.system(.footnote, design: .rounded, weight: .medium))
                .foregroundStyle(AppTheme.secondaryText)
                .frame(minHeight: 44)
                .padding(.horizontal, 16)
                .contentShape(.rect)
        }
        .accessibilityHint(Text("Opent de website"))
    }

    // MARK: - Helpers
    private func sectionHeader(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .foregroundStyle(AppTheme.secondaryText)
            .padding(.leading, 8)
    }

    private func toggleRow(icon: String, tint: Color, label: LocalizedStringKey, sub: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
        // Text inside the toggle's label, so VoiceOver reads the row as one
        // switch with its explanation.
        Toggle(isOn: isOn) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(tint.opacity(0.18)).frame(width: 30, height: 30)
                    Image(systemName: icon).foregroundStyle(tint).font(.caption)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.system(.body, design: .rounded)).foregroundStyle(AppTheme.primaryText)
                    Text(sub).font(.system(.caption, design: .rounded)).foregroundStyle(AppTheme.secondaryText)
                }
            }
        }
        .tint(AppTheme.coral)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

}

#Preview {
    SettingsView()
        .environment(AudioSettings())
        .environment(AppearanceSettings())
        .environment(StoreManager())
}
