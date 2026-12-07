import SwiftUI
import ServiceManagement

// MARK: - Theme Manager
@Observable
@MainActor
final class ThemeManager {
    static let shared = ThemeManager()

    private static let accentPalette: [Color] = [
        Color(red: 175/255, green: 104/255, blue: 239/255), // 0: Purple
        .blue,    // 1: Blue
        .green,   // 2: Green
        .orange,  // 3: Orange
        .red,     // 4: Red
        Color(hue: 0.92, saturation: 0.6, brightness: 0.97), // 5: Pink
        .gray     // 6: Monochrome/Gray
    ]

    var accentColorIndex: Int {
        didSet {
            UserDefaults.standard.set(accentColorIndex, forKey: "appAccentColor")
        }
    }

    var appTheme: Int { // 0: System, 1: Light, 2: Dark
        didSet {
            UserDefaults.standard.set(appTheme, forKey: "appTheme")
            applyAppearance()
        }
    }

    var accentColor: Color {
        Self.accentPalette[min(max(accentColorIndex, 0), Self.accentPalette.count - 1)]
    }

    private init() {
        self.accentColorIndex = UserDefaults.standard.integer(forKey: "appAccentColor")
        self.appTheme = UserDefaults.standard.integer(forKey: "appTheme")
    }

    func applyAppearance() {
        NSApp?.appearance = switch appTheme {
        case 1: NSAppearance(named: .aqua)
        case 2: NSAppearance(named: .darkAqua)
        default: nil
        }
    }
}

// MARK: - Notification Names
extension NSNotification.Name {
    static let switchToSettingsTab = NSNotification.Name("SwitchToSettingsTab")
    static let switchToSearchTab   = NSNotification.Name("SwitchToSearchTab")
}

// MARK: - App Entry Point
@main
struct AlphabetterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    appDelegate.openSettings()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}

// MARK: - App Delegate
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static weak var shared: AppDelegate?

    var statusBarItem: NSStatusItem?
    var paletteWindow: NSWindow?
    var editorWindow: NSWindow?
    private var statusTitleItem: NSMenuItem?
    private var keyboardSubmenu: NSMenu?

    override init() {
        super.init()
        Self.shared = self
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        UserDefaults.standard.register(defaults: [
            "showDockIcon": true,
            "showMenuBarIcon": true,
            "showTooltipShortcut": true,
            "showTooltipUnicode": true,
            "showTooltipLatex": true
        ])

        // 1. Handle Dock Icon Logic
        var showDock = true
        if let storedShowDock = UserDefaults.standard.object(forKey: "showDockIcon") as? Bool {
            showDock = storedShowDock
        } else if let storedHideDock = UserDefaults.standard.object(forKey: "hideDockIcon") as? Bool {
            showDock = !storedHideDock
            UserDefaults.standard.set(showDock, forKey: "showDockIcon")
        }
        NSApp.setActivationPolicy(showDock ? .regular : .accessory)

        // Apply saved appearance
        ThemeManager.shared.applyAppearance()

        // 2. Setup Menu Bar
        let showMenuBar = UserDefaults.standard.object(forKey: "showMenuBarIcon") as? Bool ?? true
        updateStatusBarVisibility(show: showMenuBar)

        // 3. Configure Event Tap & Active Keyboard Profile
        let defaults = UserDefaults.standard
        let manager = EventTapManager.shared
        manager.useRightOptionOnly = !defaults.bool(forKey: "useCustomShortcut")
        let tkIndex = defaults.integer(forKey: "triggerKeyIndex")
        let mappedKeys = EventTapManager.paletteShortcutKeys
        if mappedKeys.indices.contains(tkIndex) {
            manager.triggerKey = mappedKeys[tkIndex].1
        }
        manager.customTriggerKeyCode = Int64(defaults.object(forKey: "customTriggerKeyCode") as? Int ?? Int(KeyCodes.space))
        manager.customTriggerModifiers = UInt64(defaults.object(forKey: "customTriggerModifiers") as? Int ?? 524_288)
        ProfileManager.shared.syncEventTapMappings()

        // Connect the trigger to the palette
        manager.onTogglePalette = { [weak self] in
            self?.openPalette()
            NotificationCenter.default.post(name: .switchToSearchTab, object: nil)
        }

        // 4. Start Listening
        manager.start()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        if !EventTapManager.shared.isRunning {
            EventTapManager.shared.start()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        EventTapManager.shared.stop()
    }

    private func setupStatusBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusBarItem = item
        if let button = item.button {
            if let originalImage = NSImage(named: "MenuBarIcon"),
               let image = originalImage.copy() as? NSImage {
                let ratio = image.size.height > 0 ? image.size.width / image.size.height : 1.0
                image.size = NSSize(width: 18 * ratio, height: 18)
                image.isTemplate = true
                button.image = image
                button.imagePosition = .imageOnly
            } else if let fallback = NSImage(systemSymbolName: "character", accessibilityDescription: "Alphabetter") {
                fallback.isTemplate = true
                button.image = fallback
                button.imagePosition = .imageOnly
            } else {
                button.title = "ð"
            }
        }

        let menu = NSMenu()
        menu.delegate = self

        let statusItem = NSMenuItem(title: "IPA Input: ON", action: nil, keyEquivalent: "")
        statusTitleItem = statusItem
        menu.addItem(statusItem)

        let keyboardMenuItem = NSMenuItem(title: "Keyboard", action: nil, keyEquivalent: "")
        let kbSubmenu = NSMenu()
        kbSubmenu.delegate = self
        keyboardSubmenu = kbSubmenu
        menu.setSubmenu(kbSubmenu, for: keyboardMenuItem)
        menu.addItem(keyboardMenuItem)

        menu.addItem(NSMenuItem.separator())

        let searchItem = NSMenuItem(title: "Open IPA Palette...", action: #selector(openSearch), keyEquivalent: " ")
        searchItem.keyEquivalentModifierMask = [.option]
        searchItem.target = self
        menu.addItem(searchItem)

        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        // --- QUICK INSERT SUBMENU ---
        let quickInsertItem = NSMenuItem(title: "Quick Insert", action: nil, keyEquivalent: "")
        let quickMenu = NSMenu()

        let tabParagraph = NSMutableParagraphStyle()
        tabParagraph.tabStops = [NSTextTab(textAlignment: .right, location: 205)]
        let menuFont = NSFont.menuFont(ofSize: 0)
        let shortcutFont = NSFont.monospacedSystemFont(ofSize: menuFont.pointSize - 1, weight: .regular)

        func addItem(_ title: String, _ shortcut: String, _ char: String) {
            let attributed = NSMutableAttributedString(
                string: "  \(title)\t",
                attributes: [.font: menuFont]
            )
            attributed.append(NSAttributedString(
                string: shortcut,
                attributes: [
                    .font: shortcutFont,
                    .foregroundColor: NSColor.secondaryLabelColor
                ]
            ))
            attributed.addAttribute(.paragraphStyle, value: tabParagraph, range: NSRange(location: 0, length: attributed.length))

            let menuItem = NSMenuItem(title: title, action: #selector(insertFromMenu(_:)), keyEquivalent: "")
            menuItem.attributedTitle = attributed
            menuItem.target = self
            menuItem.representedObject = char
            quickMenu.addItem(menuItem)
        }

        // Group 1: Prosody & Structure
        addItem("Primary Stress ( ˈ )", "[⌥Q]", "ˈ")
        addItem("Length ( ː )", "[⌥;]", "ː")
        addItem("Tie Bar ( ͡ )", "[⌥F]", "͡")
        addItem("Syllabic ( ̩ )", "[⇧⌥;]", "\u{0329}")
        quickMenu.addItem(NSMenuItem.separator())

        // Group 2: Articulation Modifiers
        addItem("Aspiration ( ʰ )", "[⇧⌥H]", "ʰ")
        addItem("Palatalized ( ʲ )", "[⇧⌥J]", "ʲ")
        addItem("Labialized ( ʷ )", "[⇧⌥W]", "ʷ")
        addItem("Velarized ( ˠ )", "[⇧⌥Y]", "ˠ")
        addItem("Nasalized ( ̃ )", "[⇧⌥S]", "\u{0303}")
        addItem("Rhoticity ( ˞ )", "[⇧⌥R]", "˞")
        addItem("No Aud. Rel. ( ̚ )", "[⇧⌥L]", "\u{031A}")
        quickMenu.addItem(NSMenuItem.separator())

        // Group 3: Tones
        addItem("Low ( ̀ )", "[⇧⌥2]", "\u{0300}")
        addItem("High ( ́ )", "[⇧⌥4]", "\u{0301}")
        addItem("Rising ( ̌ )", "[⇧⌥6]", "\u{030C}")
        addItem("Falling ( ̂ )", "[⇧⌥7]", "\u{0302}")

        menu.setSubmenu(quickMenu, for: quickInsertItem)
        menu.addItem(quickInsertItem)

        menu.addItem(NSMenuItem.separator())
        let restartItem = NSMenuItem(title: "Restart", action: #selector(restartApp), keyEquivalent: "")
        restartItem.target = self
        menu.addItem(restartItem)

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        item.menu = menu
    }

    func updateStatusBarVisibility(show: Bool) {
        if show {
            if statusBarItem == nil { setupStatusBar() }
            statusBarItem?.isVisible = true
        } else {
            statusBarItem?.isVisible = false
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let activeProfile = ProfileManager.shared.activeKeyboardProfile
        statusTitleItem?.title = activeProfile.map { "IPA Input: ON · \($0.name)" } ?? "IPA Input: ON"

        if menu === keyboardSubmenu {
            rebuildKeyboardSubmenu(menu)
        }
    }

    private func rebuildKeyboardSubmenu(_ menu: NSMenu) {
        menu.removeAllItems()
        let activeID = ProfileManager.shared.activeKeyboardProfile?.id

        let defaultItem = NSMenuItem(title: "Default IPA", action: #selector(selectKeyboard(_:)), keyEquivalent: "")
        defaultItem.target = self
        defaultItem.representedObject = nil
        defaultItem.state = (activeID == nil) ? .on : .off
        menu.addItem(defaultItem)

        let customKeyboards = ProfileManager.shared.keyboardProfiles
        if !customKeyboards.isEmpty {
            menu.addItem(NSMenuItem.separator())
            for profile in customKeyboards {
                let item = NSMenuItem(title: profile.name, action: #selector(selectKeyboard(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = profile.id
                item.state = (activeID == profile.id) ? .on : .off
                menu.addItem(item)
            }
        }

        menu.addItem(NSMenuItem.separator())
        let configureItem = NSMenuItem(title: "Configure Keyboards...", action: #selector(openSettings), keyEquivalent: "")
        configureItem.target = self
        menu.addItem(configureItem)
    }

    @objc private func selectKeyboard(_ sender: NSMenuItem) {
        let profileID = sender.representedObject as? UUID
        ProfileManager.shared.setActiveKeyboard(profileID)
    }

    @objc func openSettings() {
        openPalette()
        NotificationCenter.default.post(name: .switchToSettingsTab, object: nil)
    }

    @objc func openSearch() {
        openPalette()
        NotificationCenter.default.post(name: .switchToSearchTab, object: nil)
    }

    @objc func openPalette() {
        // 1. Force the app to wake up and come to the front
        NSApp.activate(ignoringOtherApps: true)

        // 2. If the window is already open, just bring it to the front
        if let window = paletteWindow {
            window.makeKeyAndOrderFront(nil)
            return
        }

        // 3. Create the floating panel
        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 750, height: 500),
            styleMask: [.titled, .closable, .nonactivatingPanel, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        // 4. Configure: float above everything
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.title = "Alphabetter"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.center()

        // 5. Connect the palette view
        let rootView = PaletteView()
            .environment(ProfileManager.shared)
            .environment(ThemeManager.shared)
            .environment(RecentsManager.shared)
        window.contentView = NSHostingView(rootView: rootView)

        // 6. Launch it
        window.makeKeyAndOrderFront(nil)
        self.paletteWindow = window
    }

    func openProfileEditor(profileID: UUID?) {
        NSApp.activate(ignoringOtherApps: true)

        let window: NSWindow
        if let existing = editorWindow {
            window = existing
        } else {
            let created = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1060, height: 720),
                styleMask: [.titled, .closable, .resizable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            created.minSize = NSSize(width: 880, height: 600)
            created.level = .floating
            created.isReleasedWhenClosed = false
            created.center()
            self.editorWindow = created
            window = created
        }

        let existingName = profileID.flatMap { id in
            ProfileManager.shared.profiles.first(where: { $0.id == id })?.name
        }
        window.title = existingName.map { "Edit Profile — \($0)" } ?? "New Profile"

        let rootView = KeyboardEditorView(profileID: profileID) { [weak self] in
            self?.editorWindow?.close()
            self?.paletteWindow?.makeKeyAndOrderFront(nil)
        }
        .environment(ProfileManager.shared)
        .environment(ThemeManager.shared)

        window.contentView = NSHostingView(rootView: rootView)
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
    }

    @objc func insertFromMenu(_ sender: NSMenuItem) {
        if let char = sender.representedObject as? String {
            EventTapManager.shared.insertFromMenu(char)
        }
    }

    @objc func restartApp() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-n", Bundle.main.bundlePath]
        try? process.run()
        NSApplication.shared.terminate(nil)
    }

    @objc func quitApp() { NSApplication.shared.terminate(nil) }
}
