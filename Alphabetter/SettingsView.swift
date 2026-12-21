import SwiftUI
import ServiceManagement

// MARK: - Settings View
struct SettingsView: View {
    @State private var updateStatus: UpdateStatus = .idle
    @State private var latestVersion: String = ""
    private enum UpdateStatus { case idle, checking, upToDate, available, error }

    @Environment(ThemeManager.self) private var themeManager

    @AppStorage("showDockIcon") private var showDockIcon = true
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = true
    @State private var launchAtLogin = false
    @State private var launchAtLoginStatus: SMAppService.Status = .notRegistered
    @State private var launchAtLoginError: String?
    @AppStorage("copyToClipboardOnInsert") private var copyToClipboardOnInsert = false
    @AppStorage("showTooltipShortcut") private var showTooltipShortcut = true
    @AppStorage("showTooltipUnicode") private var showTooltipUnicode = true
    @AppStorage("showTooltipLatex") private var showTooltipLatex = true

    @AppStorage("triggerKeyIndex") private var triggerKeyIndex = 0
    @AppStorage("useCustomShortcut") private var useCustomShortcut = false
    @AppStorage("customTriggerKeyCode") private var customTriggerKeyCode = Int(KeyCodes.space)
    @AppStorage("customTriggerModifiers") private var customTriggerModifiers = 524_288 // ⌥ Option
    @AppStorage("customTriggerString") private var customTriggerString = "⌥Space"
    private let keys = EventTapManager.paletteShortcutKeys

    var body: some View {
        @Bindable var theme = themeManager

        ScrollView {
            Form {
                Section(header: Text("Global Shortcut")) {
                    Picker("Shortcut Type", selection: $useCustomShortcut) {
                        Text("Right Option +").tag(false)
                        Text("Custom").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: useCustomShortcut) { _, _ in updateTriggerKey() }

                    if !useCustomShortcut {
                        Picker("Trigger Key:", selection: $triggerKeyIndex) {
                            ForEach(0..<keys.count, id: \.self) { i in Text(keys[i].0).tag(i) }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: triggerKeyIndex) { _, _ in updateTriggerKey() }
                    } else {
                        ShortcutRecorder(
                            customKeyCode: $customTriggerKeyCode,
                            customModifiers: $customTriggerModifiers,
                            customString: $customTriggerString,
                            onChange: { updateTriggerKey() }
                        )
                    }
                }

                Section(header: Text("Profiles & Custom Keyboards")) {
                    ProfilesSettingsView()
                }

                Section(header: Text("Updates")) {
                    HStack {
                        Button(action: {
                            Task { await checkForUpdates() }
                        }) {
                            Text(updateStatus == .checking ? "Checking..." : "Check for Updates")
                        }
                        .disabled(updateStatus == .checking)

                        Spacer()

                        switch updateStatus {
                        case .upToDate:
                            Label("Up to date", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                                .font(.caption)
                        case .available:
                            Button(action: openReleasesPage) {
                                Label("v\(latestVersion) available — Download", systemImage: "arrow.down.circle.fill")
                                    .font(.caption)
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(themeManager.accentColor)
                        case .error:
                            Label("Check failed", systemImage: "exclamationmark.triangle")
                                .foregroundStyle(.orange)
                                .font(.caption)
                        default:
                            EmptyView()
                        }
                    }
                }

                Section(header: Text("General")) {
                    Toggle("Launch at Login", isOn: Binding(
                        get: { launchAtLogin },
                        set: { setLaunchAtLogin($0) }
                    ))
                    .onAppear { refreshLaunchAtLoginStatus() }
                    .task {
                        for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification) {
                            refreshLaunchAtLoginStatus()
                        }
                    }

                    if launchAtLoginStatus == .requiresApproval {
                        HStack {
                            Text("Approve Alphabetter in Login Items to enable.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Open System Settings") {
                                SMAppService.openSystemSettingsLoginItems()
                            }
                            .font(.caption)
                        }
                    } else if let launchAtLoginError {
                        HStack(alignment: .top) {
                            Text("Could not update Launch at Login: \(launchAtLoginError). If an older copy is listed in Login Items, remove it and try again.")
                                .font(.caption)
                                .foregroundStyle(.orange)
                            Spacer()
                            Button("Open System Settings") {
                                SMAppService.openSystemSettingsLoginItems()
                            }
                            .font(.caption)
                        }
                    }

                    Toggle("Copy to clipboard when clicking in palette", isOn: $copyToClipboardOnInsert)
                }

                Section(header: Text("Tooltip Details")) {
                    Toggle("Show Keyboard Shortcut", isOn: $showTooltipShortcut)
                    Toggle("Show Unicode Code", isOn: $showTooltipUnicode)
                    Toggle("Show LaTeX Command (\\textipa)", isOn: $showTooltipLatex)
                }

                Section(header: Text("Appearance")) {
                    Picker("Theme", selection: $theme.appTheme) {
                        Text("System").tag(0)
                        Text("Light").tag(1)
                        Text("Dark").tag(2)
                    }
                    .pickerStyle(.segmented)

                    Picker("Accent Color", selection: $theme.accentColorIndex) {
                        Text("Purple").tag(0)
                        Text("Blue").tag(1)
                        Text("Green").tag(2)
                        Text("Orange").tag(3)
                        Text("Red").tag(4)
                        Text("Pink").tag(5)
                        Text("Gray").tag(6)
                    }

                    Toggle("Show Dock Icon", isOn: $showDockIcon)
                        .onChange(of: showDockIcon) { _, isShown in
                            NSApp.setActivationPolicy(isShown ? .regular : .accessory)
                            if isShown { NSApp.activate(ignoringOtherApps: true) }
                        }

                    Toggle("Show Menu Bar Icon", isOn: $showMenuBarIcon)
                        .onChange(of: showMenuBarIcon) { _, isShown in
                            AppDelegate.shared?.updateStatusBarVisibility(show: isShown)
                        }

                    Text(appearanceDescription)
                        .foregroundStyle(.secondary)
                }

                Section(header: Text("About & Legal")) {
                    HStack {
                        Text("Alphabetter for macOS")
                        Spacer()
                        Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")")
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("Terms of Service")
                        Spacer()
                        if let tosURL = URL(string: "https://github.com/mikhael2/alphabetter-mac/blob/main/TERMS_OF_SERVICE.md") {
                            Link(destination: tosURL) {
                                HStack(spacing: 4) {
                                    Text("View on GitHub")
                                    Image(systemName: "arrow.up.forward.square")
                                }
                                .font(.caption)
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var appearanceDescription: String {
        if !showDockIcon && !showMenuBarIcon {
            return "⚠️ Both icons hidden — use your shortcut to access the palette."
        } else if !showDockIcon {
            return "App will run in the menu bar only."
        } else if !showMenuBarIcon {
            return "App will show in the Dock only."
        } else {
            return "App will show in the Dock and menu bar."
        }
    }

    private func refreshLaunchAtLoginStatus() {
        let status = SMAppService.mainApp.status
        launchAtLoginStatus = status
        launchAtLogin = status == .enabled
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("[Alphabetter] Failed to update SMAppService: %@", error.localizedDescription)
            launchAtLoginError = error.localizedDescription
        }
        refreshLaunchAtLoginStatus()
    }

    private func updateTriggerKey() {
        let manager = EventTapManager.shared
        manager.useRightOptionOnly = !useCustomShortcut
        if keys.indices.contains(triggerKeyIndex) {
            manager.triggerKey = keys[triggerKeyIndex].1
        }
        manager.customTriggerKeyCode = Int64(customTriggerKeyCode)
        manager.customTriggerModifiers = UInt64(customTriggerModifiers)
    }

    private func checkForUpdates() async {
        guard let url = URL(string: "https://raw.githubusercontent.com/mikhael2/alphabetter-mac/main/appcast.xml") else {
            updateStatus = .error
            return
        }

        updateStatus = .checking
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                updateStatus = .error
                return
            }

            let versions = AppcastParser.extractVersions(from: data)
            guard let highest = versions.max(by: { !AppcastParser.isVersion($0, newerThan: $1) }) else {
                updateStatus = .error
                return
            }

            let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
            if AppcastParser.isVersion(highest, newerThan: current) {
                latestVersion = highest
                updateStatus = .available
            } else {
                updateStatus = .upToDate
            }
        } catch {
            updateStatus = .error
        }
    }

    private func openReleasesPage() {
        if let url = URL(string: "https://github.com/mikhael2/alphabetter-mac/releases/latest") {
            NSWorkspace.shared.open(url)
        }
    }
}

// MARK: - Appcast Parsing & Version Comparison
enum AppcastParser {
    static func extractVersions(from data: Data) -> [String] {
        guard let doc = try? XMLDocument(data: data),
              let channel = doc.rootElement()?.elements(forName: "channel").first else {
            return []
        }

        return channel.elements(forName: "item").compactMap { item in
            let versionNode = item.children?.first {
                ($0 as? XMLElement)?.localName == "shortVersionString"
            }
            let value = versionNode?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (value?.isEmpty == false) ? value : nil
        }
    }

    static func isVersion(_ candidate: String, newerThan current: String) -> Bool {
        let lhs = candidate.split(separator: ".").compactMap { Int($0) }
        let rhs = current.split(separator: ".").compactMap { Int($0) }
        let count = max(lhs.count, rhs.count)
        for i in 0..<count {
            let l = i < lhs.count ? lhs[i] : 0
            let r = i < rhs.count ? rhs[i] : 0
            if l != r { return l > r }
        }
        return false
    }
}

// MARK: - Profiles & Keyboards Settings
struct ProfilesSettingsView: View {
    @Environment(ProfileManager.self) private var profileManager
    @Environment(ThemeManager.self) private var themeManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Active Keyboard")
                    .font(.subheadline)
                    .fontWeight(.medium)
                Spacer()
                Picker("Active Keyboard", selection: Binding(
                    get: { profileManager.activeKeyboardProfile?.id },
                    set: { profileManager.setActiveKeyboard($0) }
                )) {
                    Text("Default IPA").tag(UUID?.none)
                    ForEach(profileManager.keyboardProfiles) { profile in
                        Text(profile.name).tag(UUID?.some(profile.id))
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 200)
            }

            if profileManager.profiles.isEmpty {
                Text("No custom profiles yet. Click below to create one!")
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 10)
            } else {
                VStack(spacing: 8) {
                    ForEach(profileManager.profiles) { profile in
                        ProfileEditRow(profile: profile) {
                            AppDelegate.shared?.openProfileEditor(profileID: profile.id)
                        }
                    }
                }
            }

            Button(action: {
                AppDelegate.shared?.openProfileEditor(profileID: nil)
            }) {
                Label("Add New Profile", systemImage: "plus.circle.fill")
                    .foregroundStyle(themeManager.accentColor)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }
}

// MARK: - Profile Edit Row
struct ProfileEditRow: View {
    let profile: IPAProfile
    let onEdit: () -> Void
    @Environment(ProfileManager.self) private var profileManager
    @Environment(ThemeManager.self) private var themeManager

    private var isActiveKeyboard: Bool {
        profileManager.activeKeyboardProfile?.id == profile.id
    }

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(profile.name)
                        .font(.headline)
                        .fontWeight(.semibold)

                    if profile.hasCustomKeyboard {
                        Text("\(profile.mappedKeyCount) key\(profile.mappedKeyCount == 1 ? "" : "s")")
                            .font(.caption2)
                            .fontWeight(.medium)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.08))
                            .cornerRadius(4)
                    }

                    if isActiveKeyboard {
                        Text("Active")
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(themeManager.accentColor.opacity(0.2))
                            .foregroundStyle(themeManager.accentColor)
                            .cornerRadius(4)
                    }
                }

                let preview = profile.characters.sorted().joined(separator: " ")
                Text(preview.isEmpty ? "No symbols yet" : preview)
                    .font(.system(size: 14, design: .serif))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer()

            if profile.hasCustomKeyboard {
                Button(isActiveKeyboard ? "Deactivate" : "Use") {
                    profileManager.setActiveKeyboard(isActiveKeyboard ? nil : profile.id)
                }
                .font(.caption)
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Button(action: onEdit) {
                Image(systemName: "pencil")
                    .foregroundStyle(themeManager.accentColor)
                    .frame(width: 24, height: 24)
                    .background(themeManager.accentColor.opacity(0.12))
                    .cornerRadius(4)
            }
            .buttonStyle(.plain)
            .help("Edit profile & keyboard")

            Button(action: {
                profileManager.deleteProfile(id: profile.id)
            }) {
                Image(systemName: "trash")
                    .foregroundStyle(.red)
                    .frame(width: 24, height: 24)
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(4)
            }
            .buttonStyle(.plain)
            .help("Delete profile")
        }
        .padding()
        .background(Color.primary.opacity(0.05))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isActiveKeyboard ? themeManager.accentColor.opacity(0.5) : Color.secondary.opacity(0.2), lineWidth: 1)
        )
    }
}
