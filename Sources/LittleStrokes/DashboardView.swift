import SwiftUI
import LittleStrokesCore

public struct DashboardView: View {
    @ObservedObject public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detailPane
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 960, minHeight: 650)
        .sheet(item: $appState.renamingSession) { session in
            VStack(alignment: .leading, spacing: 14) {
                Text("Rename Session")
                    .font(.headline)
                TextField("Session Title", text: $appState.renameDraft)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Spacer()
                    Button("Cancel") { appState.renamingSession = nil }
                    Button("Save") {
                        appState.renameSession(session, newTitle: appState.renameDraft)
                        appState.renamingSession = nil
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(22)
            .frame(width: 340)
        }
    }

    // MARK: - Minimal Apple Frosted Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            // Brand Wordmark
            HStack(spacing: 10) {
                LittleStrokesMark(size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("LittleStrokes")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                    Text("Tiny keys, keepsake art")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 14)

            // Primary Navigation
            VStack(spacing: 3) {
                ForEach(WorkspaceSection.allCases) { section in
                    SidebarNavRow(
                        title: section.rawValue,
                        icon: section.iconName,
                        isSelected: appState.activeSection == section
                    ) {
                        appState.activeSection = section
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 14)

            Divider()
                .opacity(0.45)
                .padding(.horizontal, 14)

            // Sessions Header
            HStack {
                Text("Sessions")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
                Spacer()
                if !appState.sessions.isEmpty {
                    Text("\(appState.sessions.count)")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 6)

            if appState.sessions.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Text("No sessions yet")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.secondary)
                    Button("Try Sample Session") {
                        appState.createSampleSession()
                        appState.activeSection = .artStudio
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .tahoeGlassPill(interactive: true)
                    Spacer()
                }
                .padding(.horizontal, 12)
            } else {
                List(selection: $appState.selectedSessionID) {
                    ForEach(appState.sessions) { session in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(session.title)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            Text("\(session.keystrokeCount) keys · \(session.formattedDuration)")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 3)
                        .tag(session.id)
                        .onTapGesture {
                            appState.selectedSessionID = session.id
                            if appState.activeSection == .play || appState.activeSection == .settings {
                                appState.activeSection = .artStudio
                            }
                        }
                        .contextMenu {
                            Button("Replay") {
                                appState.selectedSessionID = session.id
                                appState.activeSection = .replay
                            }
                            Button("Open in Art Studio") {
                                appState.selectedSessionID = session.id
                                appState.activeSection = .artStudio
                            }
                            Divider()
                            Button("Rename...") {
                                appState.renameDraft = session.title
                                appState.renamingSession = session
                            }
                            Button("Delete", role: .destructive) {
                                appState.deleteSession(session)
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
            }

            // Quiet Footer Status Pill
            HStack(spacing: 8) {
                Circle()
                    .fill(appState.isAccessibilityGranted ? Color.green : Color.orange)
                    .frame(width: 7, height: 7)
                let today = appState.dailyPlaySummary
                Text("Today · \(today.formattedDurationToday)")
                    .font(.caption2.weight(.medium))
                    .foregroundColor(.secondary)
                Spacer()
                Button {
                    appState.soundEnabled.toggle()
                } label: {
                    Image(systemName: appState.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help(appState.soundEnabled ? "Mute audio" : "Unmute audio")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .tahoeGlassPill()
            .padding(12)
        }
        .navigationSplitViewColumnWidth(min: 225, ideal: 245, max: 280)
    }

    // MARK: - Detail Pane

    private var detailPane: some View {
        ZStack {
            TahoeAmbientBackdrop(theme: appState.wellnessSettings.storybookTheme)

            VStack(spacing: 0) {
                if let notice = appState.lastExitNotice {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text(notice)
                            .font(.caption.weight(.medium))
                        Spacer()
                        Button {
                            appState.lastExitNotice = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .tahoeGlassPill(tint: .green.opacity(0.14))
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                }

                switch appState.activeSection {
                case .play:
                    playHomeView
                case .replay:
                    if let session = appState.selectedSession {
                        ReplayView(session: session, soundEngine: appState.soundEngine, model: appState.replayModel)
                    } else {
                        emptySessionPrompt
                    }
                case .artStudio:
                    if let session = appState.selectedSession {
                        ArtStudioView(session: session, model: appState.artStudioModel)
                    } else {
                        emptySessionPrompt
                    }
                case .settings:
                    settingsView
                }
            }
        }
    }

    // MARK: - Serene Apple-Minimalist Play View

    private var playHomeView: some View {
        ScrollView {
            VStack(spacing: 22) {
                if appState.isCurrentlyBedtimeHours {
                    HStack(spacing: 10) {
                        Image(systemName: "moon.zzz.fill")
                            .foregroundColor(.orange)
                        Text("Evening Bedtime Guard active (\(formatHour(appState.wellnessSettings.bedtimeStartHour))–\(formatHour(appState.wellnessSettings.bedtimeEndHour))) — warm amber tint & 3-min wind-down enabled.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .tahoeGlassPill(tint: .orange.opacity(0.15))
                }

                // Live Dreamy Bedtime Story Showcase Card
                ZStack {
                    PlayCanvasView(world: appState.previewWorld, showParentHint: false, isFullLockActive: true)
                        .allowsHitTesting(false)

                    // Subtle vignette for floating glass controls legibility
                    LinearGradient(
                        colors: [Color.black.opacity(0.08), Color.clear, Color.black.opacity(0.38)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)

                    VStack {
                        // Top bar inside stage: Lock status pill
                        HStack {
                            Spacer()
                            if appState.isAccessibilityGranted {
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark.shield.fill")
                                        .foregroundColor(.green)
                                    Text("Full Keyboard Lock Ready")
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(.white.opacity(0.92))
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .tahoeGlassPill(clear: true)
                            } else {
                                Button {
                                    appState.requestAccessibilityPermission()
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "exclamationmark.shield.fill")
                                            .foregroundColor(.orange)
                                        Text("Enable Full Lock")
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(.white)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .tahoeGlassPill(tint: .orange.opacity(0.25), clear: true, interactive: true)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)

                        Spacer()

                        // Bottom Glass Bar: Title + Primary Storytime Launch Button
                        HStack(alignment: .center, spacing: 16) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(appState.wellnessSettings.storybookTheme.displayName)
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                Text(appState.wellnessSettings.storybookTheme.subtitle)
                                    .font(.callout)
                                    .foregroundColor(.white.opacity(0.84))
                            }

                            Spacer()

                            Button {
                                appState.startPlaySession()
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "play.fill")
                                    Text("Start Storytime")
                                        .font(.system(.headline, design: .rounded).weight(.semibold))
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 12)
                                .tahoeGlassPill(tint: Color(red: 0.48, green: 0.40, blue: 0.85).opacity(0.55), interactive: true)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(20)
                    }
                }
                .frame(height: 310)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.26), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.16), radius: 22, y: 10)

                // Dreamy Bedtime Story Theme Selector Strip
                VStack(alignment: .leading, spacing: 10) {
                    Text("Bedtime Story Backdrop")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.secondary)
                        .padding(.leading, 4)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                        ForEach(StorybookTheme.allCases) { theme in
                            StorybookThemeTile(
                                theme: theme,
                                isSelected: appState.wellnessSettings.storybookTheme == theme
                            ) {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    appState.wellnessSettings.storybookTheme = theme
                                }
                            }
                        }
                    }
                }

                // Compact Frosted Summary Bar (Safeguards + Reliable Parent Exits)
                HStack(spacing: 16) {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.circle.fill")
                            .foregroundStyle(.teal)
                        let timerText = appState.wellnessSettings.sessionDurationMinutes > 0
                            ? "\(appState.wellnessSettings.sessionDurationMinutes) min sunset"
                            : "No timer"
                        Text("\(timerText) · \(appState.wellnessSettings.sensoryProfile == .calmStorybook ? "Calm Storybook" : "Gentle Playful")")
                            .font(.caption.weight(.medium))
                    }

                    Spacer()

                    HStack(spacing: 10) {
                        KeyBadge(text: "exit")
                        KeyBadge(text: "⌃⌥⌘Q")
                        Text("exit")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text("·")
                            .foregroundColor(.secondary)
                        KeyBadge(text: "⌃⌥⌘W")
                        Text("sleep")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Button("Settings") {
                        appState.activeSection = .settings
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.accentColor)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 13)
                .tahoeGlassCard(cornerRadius: 16)
            }
            .padding(28)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Apple System Settings-Style View

    private var settingsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .padding(.leading, 4)

                // Group 1: Mindful Play & Anti-Overstimulation
                SettingsGroupCard(title: "Healthy Play Safeguards", icon: "heart.text.square.fill", iconColor: .teal) {
                    VStack(spacing: 14) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Gentle Sunset Timer")
                                    .font(.subheadline.weight(.medium))
                                Text("Slows motion and puts sheep & cars to sleep in the final minute.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Picker("", selection: $appState.wellnessSettings.sessionDurationMinutes) {
                                Text("3 min").tag(3)
                                Text("5 min").tag(5)
                                Text("10 min").tag(10)
                                Text("Off").tag(0)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 240)
                        }

                        Divider().opacity(0.4)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Sensory Pacing")
                                    .font(.subheadline.weight(.medium))
                                Text(appState.wellnessSettings.sensoryProfile.subtitle)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Picker("", selection: $appState.wellnessSettings.sensoryProfile) {
                                Text("Calm Storybook").tag(SensoryProfile.calmStorybook)
                                Text("Gentle Playful").tag(SensoryProfile.gentlePlayful)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 240)
                        }

                        Divider().opacity(0.4)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ear-Safe Volume Ceiling")
                                    .font(.subheadline.weight(.medium))
                                Text("Caps peak audio level at \(Int((appState.wellnessSettings.maxVolume * 100).rounded()))%.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Slider(value: $appState.wellnessSettings.maxVolume, in: 0.2...1.0, step: 0.05)
                                .frame(width: 190)
                        }

                        Divider().opacity(0.4)

                        Toggle(isOn: $appState.wellnessSettings.showCoPlayPrompts) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Parent Co-Play Prompts")
                                    .font(.subheadline.weight(.medium))
                                Text("Subtle top-edge conversation ideas for sitting & talking together (AAP co-viewing).")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }

                // Group 2: Evening Bedtime Guard
                SettingsGroupCard(title: "Evening Bedtime Guard", icon: "moon.zzz.fill", iconColor: .orange) {
                    VStack(spacing: 14) {
                        Toggle(isOn: $appState.wellnessSettings.bedtimeGuardEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Warm Amber Filter & 3-Minute Cap")
                                    .font(.subheadline.weight(.medium))
                                Text("Reduces blue light and shortens play during quiet evening hours (PASTI / AAP sleep research).")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }

                        if appState.wellnessSettings.bedtimeGuardEnabled {
                            Divider().opacity(0.4)
                            HStack(spacing: 16) {
                                Picker("Quiet Hours Start", selection: $appState.wellnessSettings.bedtimeStartHour) {
                                    ForEach(17..<23, id: \.self) { h in
                                        Text(formatHour(h)).tag(h)
                                    }
                                }
                                Picker("Quiet Hours End", selection: $appState.wellnessSettings.bedtimeEndHour) {
                                    ForEach(5..<10, id: \.self) { h in
                                        Text(formatHour(h)).tag(h)
                                    }
                                }
                            }
                        }
                    }
                }

                // Group 3: System Lockdown & Parent Shortcuts
                SettingsGroupCard(title: "Keyboard Lockdown & Parent Controls", icon: "lock.shield.fill", iconColor: .blue) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(appState.isAccessibilityGranted ? "Accessibility Permission Granted" : "Accessibility Permission Needed")
                                    .font(.subheadline.weight(.medium))
                                Text(appState.isAccessibilityGranted
                                     ? "Cmd+Tab, Cmd+Q, Spotlight, Mission Control, and media keys are blocked during play."
                                     : "Grant Accessibility once in System Settings so macOS blocks system shortcuts during play.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if !appState.isAccessibilityGranted {
                                Button("Open System Settings") {
                                    appState.requestAccessibilityPermission()
                                }
                                .buttonStyle(.borderedProminent)
                            } else {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title3)
                                    .foregroundColor(.green)
                            }
                        }

                        Divider().opacity(0.4)

                        HStack(spacing: 18) {
                            HStack(spacing: 6) {
                                KeyBadge(text: "exit")
                                Text("or")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                KeyBadge(text: "⌃⌥⌘Q")
                                Text("Exit play mode")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            HStack(spacing: 6) {
                                KeyBadge(text: "⌃⌥⌘W")
                                Text("30s goodnight wind-down")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }

                // Group 4: Predictable Cause-and-Effect Soundboard
                SettingsGroupCard(title: "Predictable Key Guide & Sound Preview", icon: "music.note.list", iconColor: .purple) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 10)], spacing: 10) {
                        SoundPreviewTile(emoji: "🚗", title: "Red Car", keys: "C · C+A · Space") { appState.soundEngine.playEffect(.car) }
                        SoundPreviewTile(emoji: "🐑", title: "Fluffy Sheep", keys: "S · S+H · Return") { appState.soundEngine.playEffect(.sheepFlock) }
                        SoundPreviewTile(emoji: "🚒", title: "Fire Truck", keys: "F · F+T") { appState.soundEngine.playEffect(.fireTruck) }
                        SoundPreviewTile(emoji: "🚌", title: "Yellow Bus", keys: "B · B+U") { appState.soundEngine.playEffect(.bus) }
                        SoundPreviewTile(emoji: "🚂", title: "Story Train", keys: "T · T+R") { appState.soundEngine.playEffect(.train) }
                        SoundPreviewTile(emoji: "🐮", title: "Meadow Cow", keys: "M · M+O") { appState.soundEngine.playEffect(.cow) }
                        SoundPreviewTile(emoji: "🦆", title: "Little Duck", keys: "Q · Q+U") { appState.soundEngine.playEffect(.duck) }
                        SoundPreviewTile(emoji: "🐶", title: "Puppy", keys: "D · D+O") { appState.soundEngine.playEffect(.dog) }
                        SoundPreviewTile(emoji: "🐱", title: "Kitty", keys: "K · M+E") { appState.soundEngine.playEffect(.cat) }
                        SoundPreviewTile(emoji: "🐸", title: "Frog", keys: "G · R+I") { appState.soundEngine.playEffect(.frog) }
                        SoundPreviewTile(emoji: "🦁", title: "Lion", keys: "L · R+O") { appState.soundEngine.playEffect(.lion) }
                        SoundPreviewTile(emoji: "🐘", title: "Elephant", keys: "E · E+L") { appState.soundEngine.playEffect(.elephant) }
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: 740)
            .frame(maxWidth: .infinity)
        }
    }

    private var emptySessionPrompt: some View {
        VStack(spacing: 16) {
            Spacer()
            VStack(spacing: 12) {
                LittleStrokesMark(size: 52)
                Text("No Session Selected")
                    .font(.title3.bold())
                Text("Start a storytime play session or create a sample to explore Replay and Abstract Art.")
                    .font(.callout)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 340)
                HStack(spacing: 12) {
                    Button {
                        appState.startPlaySession()
                    } label: {
                        Text("Start Storytime")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .tahoeGlassPill(tint: Color(red: 0.48, green: 0.40, blue: 0.85).opacity(0.6), interactive: true)
                    }
                    .buttonStyle(.plain)

                    Button {
                        appState.createSampleSession()
                    } label: {
                        Text("Try Sample")
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .tahoeGlassPill(interactive: true)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(32)
            .tahoeGlassCard(cornerRadius: 24)
            Spacer()
        }
        .padding()
    }

    private func formatHour(_ hour: Int) -> String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        let suffix = hour < 12 ? "AM" : "PM"
        return "\(h12):00 \(suffix)"
    }
}

// MARK: - Supporting Apple Tahoe Components

private struct SidebarNavRow: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .frame(width: 20)
                Text(title)
                    .font(.system(.subheadline, design: .rounded).weight(isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? .primary : .primary.opacity(0.84))
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.14) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct StorybookThemeTile: View {
    let theme: StorybookTheme
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    LinearGradient(colors: gradientColors, startPoint: .top, endPoint: .bottom)
                    HStack {
                        Text(theme == .moonlitForest ? "🌕" : "🌙")
                            .font(.system(size: 15))
                        Spacer()
                        Text(landscapeEmoji)
                            .font(.system(size: 16))
                    }
                    .padding(10)
                }
                .frame(height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                HStack(spacing: 4) {
                    Text(theme.displayName)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(.accentColor)
                    }
                }
                .padding(.horizontal, 2)
            }
            .padding(8)
            .tahoeGlassCard(
                cornerRadius: 16,
                tint: isSelected ? Color.accentColor.opacity(0.16) : nil,
                interactive: true
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.65) : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }

    private var gradientColors: [Color] {
        switch theme {
        case .starryMeadow:
            return [Color(red: 0.16, green: 0.21, blue: 0.40), Color(red: 0.64, green: 0.55, blue: 0.66), Color(red: 0.22, green: 0.37, blue: 0.33)]
        case .sleepyClouds:
            return [Color(red: 0.20, green: 0.18, blue: 0.38), Color(red: 0.76, green: 0.56, blue: 0.65), Color(red: 0.76, green: 0.70, blue: 0.84)]
        case .moonlitForest:
            return [Color(red: 0.10, green: 0.18, blue: 0.28), Color(red: 0.22, green: 0.38, blue: 0.42), Color(red: 0.15, green: 0.31, blue: 0.27)]
        case .quietHarbor:
            return [Color(red: 0.18, green: 0.25, blue: 0.42), Color(red: 0.82, green: 0.66, blue: 0.60), Color(red: 0.18, green: 0.30, blue: 0.44)]
        }
    }

    private var landscapeEmoji: String {
        switch theme {
        case .starryMeadow: return "🏡"
        case .sleepyClouds: return "🏰"
        case .moonlitForest: return "🌲"
        case .quietHarbor: return "🗼"
        }
    }
}

private struct SettingsGroupCard<Content: View>: View {
    let title: String
    let icon: String
    let iconColor: Color
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(iconColor)
                Text(title)
                    .font(.headline)
            }
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tahoeGlassCard(cornerRadius: 18)
    }
}

private struct KeyBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.caption2, design: .monospaced).weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.primary.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

private struct SoundPreviewTile: View {
    let emoji: String
    let title: String
    let keys: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(emoji)
                    .font(.system(size: 22))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.primary)
                    Text(keys)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .tahoeGlassCard(cornerRadius: 12, interactive: true)
        }
        .buttonStyle(.plain)
    }
}
