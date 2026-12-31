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
        .frame(minWidth: 960, minHeight: 640)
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
            // Big Launch Button
            VStack(spacing: 10) {
                Button {
                    appState.startPlaySession()
                } label: {
                    HStack {
                        Image(systemName: "play.fill")
                            .font(.headline)
                        Text("Start Toddler Play Mode")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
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
            }
            .padding(14)

            Divider()

            // Saved Sessions List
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
            // Top mode bar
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
                    emptySessionPrompt(actionTitle: "Start Playing or Create Sample")
                }
            case .artStudio:
                if let session = appState.selectedSession {
                    ArtStudioView(session: session, model: appState.artStudioModel)
                } else {
                    emptySessionPrompt(actionTitle: "Start Playing or Create Sample")
                }
            }
        }
    }

    // MARK: - Play Overview

    private var playOverview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Hero Card
                HStack(spacing: 22) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Ethi Typing Playground")
                            .font(.system(size: 28, weight: .heavy, design: .rounded))
                        Text("Let your toddler mash every key safely! Letters leap like goofy characters, cars zoom across the road, sheep bounce and bleat, and every session saves locally for replay & abstract art.")
                            .font(.body)
                            .foregroundColor(.secondary)

                        HStack(spacing: 12) {
                            Button {
                                appState.startPlaySession()
                            } label: {
                                Label("Launch Safe Play Mode", systemImage: "play.fill")
                                    .font(.headline)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.orange)
                            .controlSize(.large)

                            if appState.sessions.isEmpty {
                                Button("Preview Art Studio with Sample") {
                                    appState.createSampleSession()
                                    appState.activeSection = .artStudio
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.large)
                            }
                        }
                        .padding(.top, 4)
                    }

                    Spacer()

                    VStack(spacing: 8) {
                        Text("🚗 🐑 🔤")
                            .font(.system(size: 46))
                        Text("100% Local · Open Source")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                    .padding(18)
                    .background(Color.orange.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding(22)
                .background(Color(NSColor.controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Lockdown Status & Parent Exit Card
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
                            Text("Reliable Parent Exit")
                                .font(.headline)
                        }
                        Text("Exit Play Mode anytime using either method:")
                            .font(.callout)
                            .foregroundColor(.secondary)

                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text("exit")
                                    .font(.system(.callout, design: .monospaced).bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.blue.opacity(0.14))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                Text("Type the letters e-x-i-t in sequence")
                                    .font(.callout)
                            }
                            HStack(spacing: 8) {
                                Text("⌃ ⌥ ⌘ Q")
                                    .font(.system(.callout, design: .monospaced).bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.blue.opacity(0.14))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                Text("Press Ctrl + Option + Cmd + Q")
                                    .font(.callout)
                            }
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(NSColor.controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                // Interactive Soundboard & Surprise Combos Guide
                VStack(alignment: .leading, spacing: 12) {
                    Text("Fun Surprises & Animal/Vehicle Sound Preview")
                        .font(.headline)
                    Text("Every key makes a jumping letter character with a musical note. Tap any button below to test the built-in sounds, or let your kid smash multiple keys together for parades!")
                        .font(.callout)
                        .foregroundColor(.secondary)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 10)], spacing: 10) {
                        SoundPreviewTile(emoji: "🚗", title: "Zoom Car", keys: "C, C+A, Space", sound: "Vroom! Beep!") {
                            appState.soundEngine.playEffect(.car)
                        }
                        SoundPreviewTile(emoji: "🐑", title: "Fluffy Sheep", keys: "S, S+H, Palm Smash", sound: "Baaaa!") {
                            appState.soundEngine.playEffect(.sheepFlock)
                        }
                        SoundPreviewTile(emoji: "🚒", title: "Fire Truck", keys: "F, F+T, Space", sound: "Wee-Ooo!") {
                            appState.soundEngine.playEffect(.fireTruck)
                        }
                        SoundPreviewTile(emoji: "🚌", title: "Happy Bus", keys: "B, B+U", sound: "Honk-Honk!") {
                            appState.soundEngine.playEffect(.bus)
                        }
                        SoundPreviewTile(emoji: "🚂", title: "Choo-Choo Train", keys: "T, T+R", sound: "Choo-Choo!") {
                            appState.soundEngine.playEffect(.train)
                        }
                        SoundPreviewTile(emoji: "🐮", title: "Moo Cow", keys: "M, M+O", sound: "Moooo!") {
                            appState.soundEngine.playEffect(.cow)
                        }
                        SoundPreviewTile(emoji: "🦆", title: "Quack Duck", keys: "Q, Q+U", sound: "Quack-Quack!") {
                            appState.soundEngine.playEffect(.duck)
                        }
                        SoundPreviewTile(emoji: "🐶", title: "Woof Puppy", keys: "D, D+O", sound: "Woof-Woof!") {
                            appState.soundEngine.playEffect(.dog)
                        }
                        SoundPreviewTile(emoji: "🐱", title: "Meow Kitty", keys: "K, M+E", sound: "Meow!") {
                            appState.soundEngine.playEffect(.cat)
                        }
                        SoundPreviewTile(emoji: "🐸", title: "Ribbit Frog", keys: "G, R+I", sound: "Ribbit!") {
                            appState.soundEngine.playEffect(.frog)
                        }
                        SoundPreviewTile(emoji: "🦁", title: "Roar Lion", keys: "L, R+O", sound: "Roooar!") {
                            appState.soundEngine.playEffect(.lion)
                        }
                        SoundPreviewTile(emoji: "🐘", title: "Toot Elephant", keys: "E, E+L", sound: "Pawooo!") {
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

    private func emptySessionPrompt(actionTitle: String) -> some View {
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
                Button("Start Toddler Play Mode") {
                    appState.startPlaySession()
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)

                Button("Generate Sample Session") {
                    appState.createSampleSession()
                }
                .buttonStyle(.bordered)
            }
            Spacer()
        }
        .padding()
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
                    .font(.system(size: 28))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                    Text(keys)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text(sound)
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.orange)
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
