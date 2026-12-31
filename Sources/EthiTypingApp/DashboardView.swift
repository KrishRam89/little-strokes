import SwiftUI
import EthiCore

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
        .frame(minWidth: 980, minHeight: 680)
        .sheet(item: $appState.renamingSession) { session in
            VStack(alignment: .leading, spacing: 14) {
                Text("Rename Play Session")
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
            .padding(20)
            .frame(width: 340)
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Button {
                    appState.startPlaySession()
                } label: {
                    HStack {
                        Image(systemName: "moon.stars.fill")
                            .font(.headline)
                        Text("Start Storytime Play")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.42, green: 0.36, blue: 0.72))
                .controlSize(.large)

                HStack(spacing: 6) {
                    Circle()
                        .fill(appState.isAccessibilityGranted ? Color.green : Color.orange)
                        .frame(width: 8, height: 8)
                    Text(appState.isAccessibilityGranted ? "Full System Lock Ready" : "Accessibility Recommended")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }

                // Mindful daily usage summary (non-nagging, parent-aware)
                HStack(spacing: 6) {
                    Image(systemName: "clock.badge.checkmark")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    let today = appState.dailyPlaySummary
                    Text("Today: \(today.sessionCountToday) play · \(today.formattedDurationToday)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
            }
            .padding(14)

            Divider()

            HStack {
                Text("Saved Sessions")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(appState.sessions.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)

            if appState.sessions.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "keyboard.badge.ellipsis")
                        .font(.largeTitle)
                        .foregroundColor(.secondary.opacity(0.6))
                    Text("No sessions recorded yet")
                        .font(.subheadline.weight(.medium))
                    Text("Every play session is stored locally so you can replay it and turn hand movements into abstract art.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                    Button("Generate Sample Session") {
                        appState.createSampleSession()
                        appState.activeSection = .artStudio
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    Spacer()
                }
                .padding()
            } else {
                List(selection: $appState.selectedSessionID) {
                    ForEach(appState.sessions) { session in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(session.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            HStack(spacing: 8) {
                                Label("\(session.keystrokeCount)", systemImage: "keyboard")
                                Label(session.formattedDuration, systemImage: "clock")
                                if session.vehicleCount + session.animalCount > 0 {
                                    Label("\(session.vehicleCount + session.animalCount)", systemImage: "sparkles")
                                }
                            }
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 3)
                        .tag(session.id)
                        .contextMenu {
                            Button("Replay Session") {
                                appState.selectedSessionID = session.id
                                appState.activeSection = .replay
                            }
                            Button("Create Abstract Art") {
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
            }
        }
        .navigationSplitViewColumnWidth(min: 235, ideal: 265, max: 310)
    }

    // MARK: - Detail Pane

    private var detailPane: some View {
        VStack(spacing: 0) {
            HStack {
                Picker("Section", selection: $appState.activeSection) {
                    ForEach(WorkspaceSection.allCases) { section in
                        Label(section.rawValue, systemImage: section.iconName)
                            .tag(section)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 420)

                Spacer()

                Toggle(isOn: $appState.soundEnabled) {
                    Label(appState.soundEnabled ? "Sound On" : "Muted",
                          systemImage: appState.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                }
                .toggleStyle(.button)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(NSColor.windowBackgroundColor))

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
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.green.opacity(0.10))
            }

            Divider()

            switch appState.activeSection {
            case .play:
                playOverview
            case .replay:
                if let session = appState.selectedSession {
                    ReplayView(session: session, soundEngine: appState.soundEngine, model: appState.replayModel)
                } else {
                    emptySessionPrompt()
                }
            case .artStudio:
                if let session = appState.selectedSession {
                    ArtStudioView(session: session, model: appState.artStudioModel)
                } else {
                    emptySessionPrompt()
                }
            }
        }
    }

    // MARK: - Play & Healthy Safeguards Overview

    private var playOverview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Bedtime Circadian Guard Notice (shown automatically during evening hours)
                if appState.isCurrentlyBedtimeHours {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.title2)
                            .foregroundColor(.orange)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Evening Wind-Down Window Active (\(formatHour(appState.wellnessSettings.bedtimeStartHour))–\(formatHour(appState.wellnessSettings.bedtimeEndHour)))")
                                .font(.subheadline.weight(.semibold))
                            Text("Pediatric sleep research (AAP / PASTI) recommends avoiding screens 1 hour before sleep. If you start a session now, Ethi automatically applies a warm amber low-blue-light filter and caps the sunset timer to 3 minutes.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(Color.orange.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.orange.opacity(0.35), lineWidth: 1)
                    )
                }

                // Hero Launch Card
                HStack(spacing: 22) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Ethi Bedtime Story Playground")
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                        Text("Calm, predictable, Montessori-inspired keyboard play for toddlers. Zero slot-machine randomness, slow storybook motion, gentle sunset wind-down, and local session art.")
                            .font(.callout)
                            .foregroundColor(.secondary)

                        HStack(spacing: 12) {
                            Button {
                                appState.startPlaySession()
                            } label: {
                                Label("Launch Safe Play Mode", systemImage: "moon.stars.fill")
                                    .font(.headline)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.42, green: 0.36, blue: 0.72))
                            .controlSize(.large)

                            if appState.sessions.isEmpty {
                                Button("Preview Art Studio") {
                                    appState.createSampleSession()
                                    appState.activeSection = .artStudio
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.large)
                            }
                        }
                        .padding(.top, 2)
                    }

                    Spacer()

                    VStack(spacing: 6) {
                        Text("🌙 🐑 🚗")
                            .font(.system(size: 40))
                        Text("Calm · Predictable · Local")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                    .padding(16)
                    .background(Color(red: 0.42, green: 0.36, blue: 0.72).opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding(20)
                .background(Color(NSColor.controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Dreamy Bedtime Story Background Picker
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .foregroundColor(.purple)
                        Text("Dreamy Bedtime Story Background")
                            .font(.headline)
                        Spacer()
                        Text(appState.wellnessSettings.storybookTheme.displayName)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(StorybookTheme.allCases) { theme in
                            StorybookThemeCard(
                                theme: theme,
                                isSelected: appState.wellnessSettings.storybookTheme == theme
                            ) {
                                appState.wellnessSettings.storybookTheme = theme
                            }
                        }
                    }
                }
                .padding(18)
                .background(Color(NSColor.controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                // Child-Development & Anti-Addiction Safeguards Settings
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Image(systemName: "heart.text.square.fill")
                            .foregroundColor(.teal)
                        Text("Child-Development & Anti-Overstimulation Safeguards")
                            .font(.headline)
                    }

                    HStack(alignment: .top, spacing: 20) {
                        VStack(alignment: .leading, spacing: 12) {
                            // Session Sunset Timer
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Gentle Sunset Timer (Auto Goodnight Wind-Down)")
                                    .font(.subheadline.weight(.semibold))
                                Picker("Session Length", selection: $appState.wellnessSettings.sessionDurationMinutes) {
                                    Text("3 min").tag(3)
                                    Text("5 min (Default)").tag(5)
                                    Text("10 min").tag(10)
                                    Text("No Timer").tag(0)
                                }
                                .pickerStyle(.segmented)
                                Text("In the final minute, the sky deepens, characters slow down, and the sheep & car go to sleep for a calm, meltdown-free ending.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            // Sensory Profile
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Sensory Pacing Profile")
                                    .font(.subheadline.weight(.semibold))
                                Picker("Sensory Profile", selection: $appState.wellnessSettings.sensoryProfile) {
                                    ForEach(SensoryProfile.allCases) { profile in
                                        Text(profile.displayName).tag(profile)
                                    }
                                }
                                .pickerStyle(.radioGroup)
                                Text(appState.wellnessSettings.sensoryProfile.subtitle)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Divider()

                        VStack(alignment: .leading, spacing: 12) {
                            // Ear-safe volume ceiling
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Gentle Volume Ceiling")
                                        .font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text("\(Int((appState.wellnessSettings.maxVolume * 100).rounded()))%")
                                        .font(.caption.monospacedDigit())
                                        .foregroundColor(.secondary)
                                }
                                Slider(value: $appState.wellnessSettings.maxVolume, in: 0.2...1.0, step: 0.05)
                            }

                            // Co-Play Prompts
                            Toggle(isOn: $appState.wellnessSettings.showCoPlayPrompts) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Subtle Parent Co-Play Prompts")
                                        .font(.subheadline.weight(.semibold))
                                    Text("Shows quiet conversation ideas at the top edge for sitting & talking together (AAP co-viewing).")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }

                            // Bedtime Circadian Guard
                            Toggle(isOn: $appState.wellnessSettings.bedtimeGuardEnabled) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Evening Bedtime Guard")
                                        .font(.subheadline.weight(.semibold))
                                    Text("Adds warm amber blue-light reduction & 3-min cap during bedtime hours.")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }

                            if appState.wellnessSettings.bedtimeGuardEnabled {
                                HStack(spacing: 10) {
                                    Picker("Starts", selection: $appState.wellnessSettings.bedtimeStartHour) {
                                        ForEach(17..<23, id: \.self) { h in
                                            Text(formatHour(h)).tag(h)
                                        }
                                    }
                                    .frame(width: 145)
                                    Picker("Ends", selection: $appState.wellnessSettings.bedtimeEndHour) {
                                        ForEach(5..<10, id: \.self) { h in
                                            Text(formatHour(h)).tag(h)
                                        }
                                    }
                                    .frame(width: 145)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(18)
                .background(Color(NSColor.controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                // Lockdown Status & Parent Shortcuts Row
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: appState.isAccessibilityGranted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                                .font(.title2)
                                .foregroundColor(appState.isAccessibilityGranted ? .green : .orange)
                            Text(appState.isAccessibilityGranted ? "Full Keyboard Lock Ready" : "Enable Full Keyboard Lock")
                                .font(.headline)
                        }

                        if appState.isAccessibilityGranted {
                            Text("Accessibility permission is active. During Play Mode, Ethi intercepts Cmd+Tab, Cmd+Q, Cmd+Space, Mission Control, Delete, and media keys before macOS sees them.")
                                .font(.callout)
                                .foregroundColor(.secondary)
                        } else {
                            Text("Grant Accessibility permission once in System Settings so macOS lets Ethi block Cmd+Tab, Cmd+Q, Spotlight, and Mission Control while your toddler types.")
                                .font(.callout)
                                .foregroundColor(.secondary)

                            HStack(spacing: 10) {
                                Button("Open Accessibility Settings") {
                                    appState.requestAccessibilityPermission()
                                }
                                .buttonStyle(.borderedProminent)
                                Button("Refresh Status") {
                                    appState.refreshAccessibilityStatus()
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(NSColor.controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: "key.fill")
                                .font(.title2)
                                .foregroundColor(.blue)
                            Text("Reliable Parent Controls")
                                .font(.headline)
                        }
                        VStack(alignment: .leading, spacing: 7) {
                            ShortcutRow(badge: "exit", desc: "Type e-x-i-t in sequence to exit immediately")
                            ShortcutRow(badge: "⌃ ⌥ ⌘ Q", desc: "Instant exit shortcut")
                            ShortcutRow(badge: "⌃ ⌥ ⌘ W", desc: "Start a gentle 30s goodnight wind-down now")
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(NSColor.controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                // Predictable Cause-and-Effect Soundboard
                VStack(alignment: .leading, spacing: 12) {
                    Text("Predictable Cause-and-Effect Key Guide & Sound Preview")
                        .font(.headline)
                    Text("Every key always triggers the same friendly character — zero unpredictable randomness. Click any tile to preview its gentle sound.")
                        .font(.callout)
                        .foregroundColor(.secondary)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 10)], spacing: 10) {
                        SoundPreviewTile(emoji: "🚗", title: "Red Car", keys: "C, C+A, Space", sound: "Vroom! Beep!") {
                            appState.soundEngine.playEffect(.car)
                        }
                        SoundPreviewTile(emoji: "🐑", title: "Fluffy Sheep", keys: "S, S+H, Return", sound: "Baaaa!") {
                            appState.soundEngine.playEffect(.sheepFlock)
                        }
                        SoundPreviewTile(emoji: "🚒", title: "Fire Truck", keys: "F, F+T", sound: "Gentle Chime") {
                            appState.soundEngine.playEffect(.fireTruck)
                        }
                        SoundPreviewTile(emoji: "🚌", title: "Yellow Bus", keys: "B, B+U", sound: "Honk-Honk!") {
                            appState.soundEngine.playEffect(.bus)
                        }
                        SoundPreviewTile(emoji: "🚂", title: "Story Train", keys: "T, T+R", sound: "Choo-Choo!") {
                            appState.soundEngine.playEffect(.train)
                        }
                        SoundPreviewTile(emoji: "🐮", title: "Meadow Cow", keys: "M, M+O", sound: "Moooo!") {
                            appState.soundEngine.playEffect(.cow)
                        }
                        SoundPreviewTile(emoji: "🦆", title: "Little Duck", keys: "Q, Q+U", sound: "Quack-Quack!") {
                            appState.soundEngine.playEffect(.duck)
                        }
                        SoundPreviewTile(emoji: "🐶", title: "Friendly Puppy", keys: "D, D+O", sound: "Woof-Woof!") {
                            appState.soundEngine.playEffect(.dog)
                        }
                        SoundPreviewTile(emoji: "🐱", title: "Soft Kitty", keys: "K, M+E", sound: "Meow!") {
                            appState.soundEngine.playEffect(.cat)
                        }
                        SoundPreviewTile(emoji: "🐸", title: "Green Frog", keys: "G, R+I", sound: "Ribbit!") {
                            appState.soundEngine.playEffect(.frog)
                        }
                        SoundPreviewTile(emoji: "🦁", title: "Sleepy Lion", keys: "L, R+O", sound: "Roooar!") {
                            appState.soundEngine.playEffect(.lion)
                        }
                        SoundPreviewTile(emoji: "🐘", title: "Gentle Elephant", keys: "E, E+L", sound: "Pawooo!") {
                            appState.soundEngine.playEffect(.elephant)
                        }
                    }
                }
                .padding(18)
                .background(Color(NSColor.controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(20)
        }
    }

    private func emptySessionPrompt() -> some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "paintpalette")
                .font(.system(size: 48))
                .foregroundColor(.secondary.opacity(0.6))
            Text("Select or Record a Play Session")
                .font(.title3.bold())
            Text("Once your child finishes a play session, it will appear in the sidebar so you can replay it and turn their keyboard hand patterns into abstract art.")
                .font(.callout)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            HStack(spacing: 12) {
                Button("Start Storytime Play") {
                    appState.startPlaySession()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.42, green: 0.36, blue: 0.72))

                Button("Generate Sample Session") {
                    appState.createSampleSession()
                }
                .buttonStyle(.bordered)
            }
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

private struct StorybookThemeCard: View {
    let theme: StorybookTheme
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 7) {
                // Miniature dreamy twilight preview thumbnail
                ZStack {
                    LinearGradient(colors: gradientColors, startPoint: .top, endPoint: .bottom)
                    VStack {
                        HStack {
                            Text(moonSymbol)
                                .font(.system(size: 16))
                            Spacer()
                            Text("✦  ·")
                                .font(.caption2)
                                .foregroundColor(Color(red: 1.0, green: 0.96, blue: 0.84).opacity(0.8))
                        }
                        Spacer()
                        HStack {
                            Spacer()
                            Text(landscapeEmoji)
                                .font(.system(size: 18))
                        }
                    }
                    .padding(8)
                }
                .frame(height: 62)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(theme.displayName)
                            .font(.caption.weight(.bold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        Spacer()
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundColor(.accentColor)
                        }
                    }
                    Text(theme.subtitle)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(8)
            .background(isSelected ? Color.accentColor.opacity(0.12) : Color(NSColor.windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? Color.accentColor : Color.primary.opacity(0.08), lineWidth: isSelected ? 2 : 1)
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

    private var moonSymbol: String {
        theme == .moonlitForest ? "🌕" : "🌙"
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

private struct ShortcutRow: View {
    let badge: String
    let desc: String

    var body: some View {
        HStack(spacing: 8) {
            Text(badge)
                .font(.system(.caption, design: .monospaced).bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.blue.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            Text(desc)
                .font(.callout)
                .foregroundColor(.secondary)
        }
    }
}

private struct SoundPreviewTile: View {
    let emoji: String
    let title: String
    let keys: String
    let sound: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(emoji)
                    .font(.system(size: 26))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                    Text(keys)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text(sound)
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.purple)
                }
                Spacer()
            }
            .padding(10)
            .background(Color(NSColor.windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
