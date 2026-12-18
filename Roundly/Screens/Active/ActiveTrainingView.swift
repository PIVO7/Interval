import SwiftUI

struct ActiveTrainingView: View {
    // Engine is owned by `ActiveSession`, not this view — it keeps ticking
    // (and cueing) across the cover's dismiss animation and app suspension.
    let engine: TimerEngine
    /// Ends the session for good (stop button, finished screen).
    let onClose: () -> Void
    @Environment(AppearanceSettings.self) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showStopAlert = false
    @State private var showAdjustSheet = false
    /// The shortest side of the screen or window.
    @State private var shortSide: CGFloat = 0

    /// 1 on iPhone. On iPad the ring takes 65% of the shortest side, so the
    /// timer can be read from across the room; the text grows along.
    private var screenScale: CGFloat {
        shortSide > 600 ? max(1, shortSide * 0.65 / 340) : 1
    }

    var body: some View {
        ZStack {
            phaseBackground.ignoresSafeArea()
            legibilityScrim
            // Dims the whole screen, so a pause is visible from a distance.
            Color.black.opacity(engine.isPaused ? 0.4 : 0)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .animation(.easeInOut(duration: 0.25), value: engine.isPaused)
            switch engine.phase {
            case .countdown(let n):
                CountdownView(count: n, scale: screenScale)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale))
            case .work, .rest:
                activeContent
                    .transition(.opacity)
            case .finished:
                FinishedView(
                    workout: engine.workout,
                    completedRounds: engine.completedRounds,
                    trainedSeconds: Int(engine.trainedTime.rounded()),
                    onHome: { onClose() },
                    onRestart: { engine.restart() }
                )
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .onGeometryChange(for: CGFloat.self) { min($0.size.width, $0.size.height) } action: { shortSide = $0 }
        .animation(.easeInOut(duration: 0.45), value: phaseKey)
        .statusBarHidden()
        // Keep the screen awake while the training runs; the engine catches
        // up from the wall clock after suspension (see RootTabView).
        // The finished screen may sleep again.
        .onChange(of: phaseKey, initial: true) { _, key in
            UIApplication.shared.isIdleTimerDisabled = key != "finished"
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .alert("Training stoppen?", isPresented: $showStopAlert) {
            Button("Stoppen", role: .destructive) { onClose() }
            Button("Doorgaan", role: .cancel) {}
        } message: {
            Text("Je huidige voortgang gaat verloren.")
        }
        .sheet(isPresented: $showAdjustSheet) {
            AdjustWorkoutSheet(engine: engine)
        }
    }

    /// Darkens the top and bottom edges — where the smaller white text lives
    /// (round indicator, phase label, control captions) — so legibility clears
    /// WCAG AA regardless of the chosen colour theme, while leaving the vibrant
    /// mid-screen (timer ring / countdown) untouched. Purely decorative, so it
    /// never intercepts touches.
    private var legibilityScrim: some View {
        LinearGradient(
            stops: [
                .init(color: .black.opacity(0.30), location: 0.0),
                .init(color: .clear, location: 0.30),
                .init(color: .clear, location: 0.70),
                .init(color: .black.opacity(0.30), location: 1.0),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: - Active layout
    private var activeContent: some View {
        VStack(spacing: 0) {
            roundIndicator
            Spacer(minLength: 12)
            timerRing
                // First pick of the free height; the ring shrinks when the
                // other rows need the space.
                .layoutPriority(1)
            Spacer(minLength: 12)
            phaseLabel
            Spacer(minLength: 12)
            GlassGroup {
                VStack(spacing: 18) {
                    adjustPill
                    controlButtons
                }
            }
            .animation(.snappy(duration: 0.32, extraBounce: 0.02), value: engine.canAdjust)
            .padding(.bottom, 32)
        }
        .padding(.top, 36)
        .padding(.horizontal, 20)
        // The timer itself is huge already. Capping the rest keeps every
        // control on screen at the largest text sizes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// Subtle "Aanpassen" pill that fades in only when the engine accepts
    /// edits (paused, mid-workout). Keeps the primary control row tidy
    /// during active phases while signalling discoverability the moment
    /// the user pauses.
    @ViewBuilder
    private var adjustPill: some View {
        if engine.canAdjust {
            Button {
                showAdjustSheet = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(.subheadline, weight: .semibold))
                    Text("Workout aanpassen")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
                .liquidGlassSurface(in: .capsule)
            }
            .transition(
                .opacity.combined(with: .move(edge: .bottom))
            )
            .accessibilityLabel(Text("Workout aanpassen"))
        }
    }

    private var roundIndicator: some View {
        VStack(spacing: 10) {
            Text("Ronde \(engine.currentRound) / \(engine.workout.rounds)")
                .font(.system(screenScale > 1 ? .largeTitle : .title3, design: .rounded, weight: .heavy))
                .foregroundStyle(.white)
                .contentTransition(.numericText())
            roundProgressIndicator
        }
        .padding(.top, 8)
        .animation(.snappy(duration: 0.3), value: engine.currentRound)
    }

    /// Visual round progress: dots for ≤12 rounds (most common Tabata/HIIT
    /// workouts), a progress bar above that to avoid clutter.
    @ViewBuilder
    private var roundProgressIndicator: some View {
        let total = engine.workout.rounds
        if total <= 12 {
            HStack(spacing: 6) {
                ForEach(1...total, id: \.self) { round in
                    Circle()
                        .fill(round <= engine.currentRound
                              ? Color.white
                              : Color.white.opacity(0.3))
                        .frame(width: 8, height: 8)
                }
            }
        } else {
            ProgressView(value: Double(engine.currentRound),
                         total: Double(total))
                .progressViewStyle(.linear)
                .tint(.white)
                .frame(width: 180)
        }
    }

    // Upper bounds for the timer ring + countdown text. The ring grows with
    // Dynamic Type where there is room, but always fits the screen; the text
    // scales down to stay inside it.
    @ScaledMetric(relativeTo: .largeTitle) private var maxRingSize: CGFloat = 340
    private var ringStroke: CGFloat { 22 * screenScale }
    @ScaledMetric(relativeTo: .largeTitle) private var timeFontSize: CGFloat = 108

    // Control button dimensions also scale with Dynamic Type so they stay
    // proportional to the ring/text. Capped where used, so three of them
    // always fit next to each other.
    @ScaledMetric(relativeTo: .body) private var primaryButtonSize: CGFloat = 72
    @ScaledMetric(relativeTo: .body) private var secondaryButtonSize: CGFloat = 52

    private var timerRing: some View {
        ZStack {
            // Track
            Circle()
                .stroke(Color.white.opacity(0.3), lineWidth: ringStroke)
            // Progress — driven by wall clock via TimelineView so the ring
            // stays exactly in sync with the underlying timer (closes fully
            // at phase end, snaps cleanly to full at phase start). Paused
            // with the engine: the ring is static then, so per-frame
            // redraws would only burn battery.
            TimelineView(.animation(minimumInterval: nil, paused: engine.isPaused)) { context in
                Circle()
                    .trim(from: 0, to: engine.progress(at: context.date))
                    .stroke(
                        Color.white,
                        style: StrokeStyle(lineWidth: ringStroke, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
            }

            // Timer text
            VStack(spacing: 6) {
                Text(
                    Duration.seconds(engine.secondsLeft),
                    format: .time(pattern: .minuteSecond)
                )
                .font(.system(size: timeFontSize * screenScale, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .contentTransition(.numericText(countsDown: true))
                .animation(.easeOut(duration: 0.3), value: engine.secondsLeft)

                if engine.isPaused {
                    Label("Gepauzeerd", systemImage: "pause.fill")
                        .font(.system(screenScale > 1 ? .largeTitle : .title2, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .transition(.opacity)
                }
            }
            .padding(ringStroke * 1.5)
            .animation(.easeInOut(duration: 0.25), value: engine.isPaused)
        }
        // The stroke is centred on the circle's edge; keep it inside.
        .padding(ringStroke / 2)
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: maxRingSize * screenScale + ringStroke, maxHeight: maxRingSize * screenScale + ringStroke)
    }

    private var phaseLabel: some View {
        Group {
            if case .work = engine.phase {
                Text("WORK")
            } else {
                Text("REST")
            }
        }
        .font(.system(size: 34 * min(screenScale, 1.7), weight: .heavy, design: .rounded))
        .foregroundStyle(.white)
        .fixedSize()
        .tracking(4)
    }

    // MARK: - Control buttons
    private var controlButtons: some View {
        HStack(alignment: .bottom, spacing: 28) {
            controlItem(
                icon: "xmark", size: min(secondaryButtonSize, 72),
                label: "Stop",
                accessibility: Text("Stop training")
            ) { showStopAlert = true }

            controlItem(
                icon: engine.isPaused ? "play.fill" : "pause.fill",
                size: min(primaryButtonSize, 96),
                label: engine.isPaused ? "Hervat" : "Pauze",
                accessibility: engine.isPaused ? Text("Hervatten") : Text("Pauzeren")
            ) { engine.togglePause() }

            controlItem(
                icon: "forward.end.fill", size: min(secondaryButtonSize, 72),
                label: "Skip",
                accessibility: Text("Volgende fase overslaan")
            ) { engine.skip() }
        }
    }

    private func controlItem(
        icon: String,
        size: CGFloat,
        label: LocalizedStringKey,
        accessibility: Text,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 8) {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .liquidGlassSurface(in: .circle)
            }
            Text(label)
                .font(.system(.caption, design: .rounded, weight: .medium))
                .foregroundStyle(.white)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibility)
    }

    // MARK: - Helpers
    private var phaseBackground: LinearGradient {
        let theme = appearance.phaseTheme
        let colors: [Color]
        switch engine.phase {
        case .countdown, .work: colors = theme.workColors
        case .rest:             colors = theme.restColors
        case .finished:         colors = theme.finishedColors
        }
        return LinearGradient(
            colors: colors,
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    private var phaseKey: String {
        switch engine.phase {
        case .countdown: "countdown"
        case .work: "work"
        case .rest: "rest"
        case .finished: "finished"
        }
    }
}
