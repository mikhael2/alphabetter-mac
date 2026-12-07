import SwiftUI
import AppKit

// MARK: - State Managers
@Observable
@MainActor
final class RecentsManager {
    static let shared = RecentsManager()
    var recents: [IPASymbol] = []

    private init() {
        if let saved = UserDefaults.standard.stringArray(forKey: "RecentSymbols") {
            self.recents = saved.map { IPASymbol.symbolOrFallback(for: $0) }
        }
    }

    func add(_ symbol: IPASymbol) {
        recents.removeAll { $0.char == symbol.char }
        recents.insert(symbol, at: 0)
        if recents.count > 11 {
            recents = Array(recents.prefix(11))
        }
        UserDefaults.standard.set(recents.map(\.char), forKey: "RecentSymbols")
    }
}

@Observable
@MainActor
final class HoverState {
    var info: String = ""
    var isHovering: Bool = false
}

// MARK: - Visual Helpers
struct VisualEffectBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// MARK: - Main View
struct PaletteView: View {
    @AppStorage("lastSelectedTab") private var selectedTab = 0
    @State private var hoverState = HoverState()
    @Environment(ThemeManager.self) private var themeManager
    @Environment(ProfileManager.self) private var profileManager

    var body: some View {
        ZStack(alignment: .top) {
            VisualEffectBlur().edgesIgnoringSafeArea(.all)

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    TabButton(title: "Search", tab: 0, selectedTab: $selectedTab)
                    TabButton(title: "Consonants", tab: 1, selectedTab: $selectedTab)
                    TabButton(title: "Vowels", tab: 2, selectedTab: $selectedTab)
                    TabButton(title: "Diacritics", tab: 3, selectedTab: $selectedTab)
                    TabButton(title: "Settings", tab: 4, selectedTab: $selectedTab)
                }
                .padding(.top, 24)
                .padding(.bottom, 10)

                ZStack {
                    switch selectedTab {
                    case 0: SearchListView()
                    case 1: ConsonantChartView()
                    case 2: VowelChartView()
                    case 3: DiacriticsView()
                    case 4: SettingsView()
                    default: SearchListView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                HStack(alignment: .firstTextBaseline) {
                    if hoverState.isHovering {
                        Text(hoverState.info)
                            .font(.system(size: 13))
                            .fontWeight(.medium)
                            .foregroundStyle(.primary.opacity(0.9))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    } else {
                        Text("Hover over a symbol for details")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let activeKeyboard = profileManager.activeKeyboardProfile {
                        Menu {
                            Button("Default IPA") {
                                profileManager.setActiveKeyboard(nil)
                            }
                            if !profileManager.keyboardProfiles.isEmpty {
                                Divider()
                                ForEach(profileManager.keyboardProfiles) { profile in
                                    Button {
                                        profileManager.setActiveKeyboard(profile.id)
                                    } label: {
                                        if profile.id == activeKeyboard.id {
                                            Label(profile.name, systemImage: "checkmark")
                                        } else {
                                            Text(profile.name)
                                        }
                                    }
                                }
                            }
                            Divider()
                            Button("Configure Keyboards...") {
                                selectedTab = 4
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "keyboard")
                                Text(activeKeyboard.name)
                                    .lineLimit(1)
                            }
                            .font(.caption)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(themeManager.accentColor.opacity(0.18))
                            .foregroundStyle(themeManager.accentColor)
                            .cornerRadius(6)
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .help("Active custom keyboard — click to switch")
                    }
                    Text("[ˈæɫ.fəˌbɛ.ɾɚ]")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(themeManager.accentColor)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(Color.primary.opacity(0.05))
            }
        }
        .frame(minWidth: 540, minHeight: 450)
        .environment(hoverState)
        .task {
            for await _ in NotificationCenter.default.notifications(named: .switchToSettingsTab) {
                selectedTab = 4
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: .switchToSearchTab) {
                selectedTab = 0
            }
        }
        .background(
            ZStack {
                Button("Close") { NSApp.keyWindow?.close() }.keyboardShortcut(.cancelAction)
                Button("Settings") { selectedTab = 4 }.keyboardShortcut(",", modifiers: .command)
                Button("Search") { NotificationCenter.default.post(name: .switchToSearchTab, object: nil) }.keyboardShortcut("f", modifiers: .command)
            }
            .opacity(0)
        )
    }
}

// MARK: - Search View
struct SearchListView: View {
    @State private var searchText = ""
    @AppStorage("selectedProfileId") private var selectedProfileId: String = "All"
    @FocusState private var isSearchFocused: Bool

    @Environment(RecentsManager.self) private var recentsManager
    @Environment(ProfileManager.self) private var profileManager
    @Environment(ThemeManager.self) private var themeManager

    var filteredSymbols: [IPASymbol] {
        var symbols: [IPASymbol]
        if selectedProfileId == "English" {
            symbols = ipaDatabase.filter { englishIPA.contains($0.char) }
        } else if selectedProfileId != "All",
                  let profile = profileManager.profiles.first(where: { $0.id.uuidString == selectedProfileId }) {
            let dbSymbols = ipaDatabase.filter { profile.characters.contains($0.char) }
            let dbChars = Set(dbSymbols.map(\.char))
            let customClusters = profile.characters
                .filter { !dbChars.contains($0) }
                .sorted()
                .map { IPASymbol.symbolOrFallback(for: $0) }
            symbols = dbSymbols + customClusters
        } else {
            symbols = ipaDatabase
        }

        if !searchText.isEmpty {
            let query = searchText.lowercased()
            symbols = symbols.filter { $0.searchKeywords.contains { $0.hasPrefix(query) } }
        }
        return symbols
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header: Search Bar
            HStack(spacing: 12) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search...", text: $searchText)
                        .textFieldStyle(.plain)
                        .focused($isSearchFocused)
                }
                .padding(8)
                .background(Color.primary.opacity(0.1))
                .cornerRadius(8)

                Menu {
                    Button("All Symbols") { selectProfileFilter("All") }
                    Button("English") { selectProfileFilter("English") }
                    if !profileManager.profiles.isEmpty {
                        Divider()
                        ForEach(profileManager.profiles) { profile in
                            Button(profile.name) { selectProfileFilter(profile.id.uuidString) }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                        Text(selectedProfileLabel)
                            .font(.caption)
                            .fontWeight(.bold)
                            .lineLimit(1)
                    }
                    .padding(8)
                    .background(selectedProfileId == "All" ? Color.primary.opacity(0.1) : themeManager.accentColor)
                    .foregroundStyle(selectedProfileId == "All" ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
                    .cornerRadius(8)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
            }
            .padding(10)
            .padding(.top, 10)

            // Recents Section
            if !recentsManager.recents.isEmpty && searchText.isEmpty {
                VStack(spacing: 5) {
                    Text("Recently Used")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                        .padding(.top, 5)
                    HStack(spacing: 5) {
                        ForEach(recentsManager.recents) { symbol in
                            IPAButton(symbol: symbol)
                                .frame(width: 40, height: 40)
                                .background(Color.primary.opacity(0.1))
                                .cornerRadius(8)
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(themeManager.accentColor.opacity(0.4), lineWidth: 1))
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 5)
                }
            }

            Divider()

            // Grid Results
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 60))], spacing: 10) {
                    ForEach(filteredSymbols) { symbol in
                        SearchResultCard(symbol: symbol)
                    }
                }
                .padding()

                if filteredSymbols.isEmpty {
                    Spacer()
                    Text("No symbols found").foregroundStyle(.secondary)
                    Spacer()
                }
            }
        }
        .task {
            await focusSearchField()
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: NSWindow.didBecomeKeyNotification) {
                await focusSearchField()
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: .switchToSearchTab) {
                await focusSearchField()
            }
        }
    }

    private var selectedProfileLabel: String {
        if selectedProfileId == "All" { return "All" }
        if selectedProfileId == "English" { return "ENG" }
        return profileManager.profiles.first(where: { $0.id.uuidString == selectedProfileId })?.name ?? "Filter"
    }

    private func selectProfileFilter(_ newID: String) {
        selectedProfileId = newID
        if let uuid = UUID(uuidString: newID),
           let profile = profileManager.profiles.first(where: { $0.id == uuid }),
           profile.hasCustomKeyboard {
            profileManager.setActiveKeyboard(profile.id, syncPaletteFilter: false)
        } else {
            profileManager.setActiveKeyboard(nil, syncPaletteFilter: false)
        }
    }

    private func focusSearchField() async {
        await Task.yield()
        isSearchFocused = true
    }
}

// MARK: - Interactive Card
struct SearchResultCard: View {
    let symbol: IPASymbol
    @Environment(ThemeManager.self) private var themeManager

    var body: some View {
        IPASymbolButton(symbol: symbol) { isHovering in
            VStack {
                Text(symbol.displayChar)
                    .font(.system(size: 24, weight: .regular, design: .default))
                    .foregroundStyle(isHovering ? themeManager.accentColor : .primary)
                    .scaleEffect(isHovering ? 1.2 : 1.0)
                    .frame(height: 30)

                Text(symbol.name)
                    .font(.caption2)
                    .foregroundStyle(isHovering ? themeManager.accentColor : .secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(8)
            .frame(maxWidth: .infinity)
            .background(Color.primary.opacity(isHovering ? 0.15 : 0.05))
            .cornerRadius(12)
        }
    }
}

// MARK: - Components
struct TabButton: View {
    let title: String
    let tab: Int
    @Binding var selectedTab: Int
    @Environment(ThemeManager.self) private var themeManager

    var isSelected: Bool { selectedTab == tab }

    var body: some View {
        Button(action: { withAnimation(.easeInOut(duration: 0.15)) { selectedTab = tab } }) {
            Text(title)
                .fontWeight(.semibold)
                .font(.system(size: 13))
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
                .background(isSelected ? themeManager.accentColor.opacity(0.85) : Color.primary.opacity(0.05))
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }
}
