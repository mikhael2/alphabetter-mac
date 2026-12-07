import SwiftUI

// MARK: - Unified Profile & Keyboard Editor Window
struct KeyboardEditorView: View {
    /// `nil` creates a brand-new profile; non-`nil` edits an existing profile.
    let profileID: UUID?
    var onClose: () -> Void = {}

    @Environment(ProfileManager.self) private var profileManager
    @Environment(ThemeManager.self) private var themeManager

    @State private var profileName = ""
    @State private var paletteCharacters: Set<String> = []
    @State private var extraPaletteText = ""
    @State private var baseMappings: [Int64: [String]] = [:]
    @State private var shiftMappings: [Int64: [String]] = [:]
    @State private var blockUnmappedKeys = false

    @State private var editorTab: EditorTab = .keyboard
    @State private var isShiftLayer = false
    @State private var selectedKeyCode: Int64 = KeyCodes.s
    @State private var draftCluster = ""
    @State private var symbolSearch = ""
    @State private var didLoadInitialState = false
    @FocusState private var isNameFocused: Bool

    private enum EditorTab: String, CaseIterable {
        case keyboard = "Keyboard"
        case palette = "Palette"
    }

    private struct KeyCap: Identifiable {
        let code: Int64
        let label: String
        var id: Int64 { code }
    }

    private static let qwertyRows: [[KeyCap]] = [
        [
            KeyCap(code: KeyCodes.one, label: "1"),
            KeyCap(code: KeyCodes.two, label: "2"),
            KeyCap(code: KeyCodes.three, label: "3"),
            KeyCap(code: KeyCodes.four, label: "4"),
            KeyCap(code: KeyCodes.five, label: "5"),
            KeyCap(code: KeyCodes.six, label: "6"),
            KeyCap(code: KeyCodes.seven, label: "7"),
            KeyCap(code: KeyCodes.eight, label: "8"),
            KeyCap(code: KeyCodes.nine, label: "9"),
            KeyCap(code: KeyCodes.zero, label: "0")
        ],
        [
            KeyCap(code: KeyCodes.q, label: "Q"),
            KeyCap(code: KeyCodes.w, label: "W"),
            KeyCap(code: KeyCodes.e, label: "E"),
            KeyCap(code: KeyCodes.r, label: "R"),
            KeyCap(code: KeyCodes.t, label: "T"),
            KeyCap(code: KeyCodes.y, label: "Y"),
            KeyCap(code: KeyCodes.u, label: "U"),
            KeyCap(code: KeyCodes.i, label: "I"),
            KeyCap(code: KeyCodes.o, label: "O"),
            KeyCap(code: KeyCodes.p, label: "P")
        ],
        [
            KeyCap(code: KeyCodes.a, label: "A"),
            KeyCap(code: KeyCodes.s, label: "S"),
            KeyCap(code: KeyCodes.d, label: "D"),
            KeyCap(code: KeyCodes.f, label: "F"),
            KeyCap(code: KeyCodes.g, label: "G"),
            KeyCap(code: KeyCodes.h, label: "H"),
            KeyCap(code: KeyCodes.j, label: "J"),
            KeyCap(code: KeyCodes.k, label: "K"),
            KeyCap(code: KeyCodes.l, label: "L"),
            KeyCap(code: KeyCodes.semicolon, label: ";")
        ],
        [
            KeyCap(code: KeyCodes.z, label: "Z"),
            KeyCap(code: KeyCodes.x, label: "X"),
            KeyCap(code: KeyCodes.c, label: "C"),
            KeyCap(code: KeyCodes.v, label: "V"),
            KeyCap(code: KeyCodes.b, label: "B"),
            KeyCap(code: KeyCodes.n, label: "N"),
            KeyCap(code: KeyCodes.m, label: "M"),
            KeyCap(code: KeyCodes.comma, label: ","),
            KeyCap(code: KeyCodes.period, label: "."),
            KeyCap(code: KeyCodes.slash, label: "/")
        ]
    ]

    private static let quickDiacritics: [(label: String, mark: String, help: String)] = [
        ("◌̪", "\u{032A}", "Dental / Laminal (U+032A)"),
        ("◌̺", "\u{033A}", "Apical (U+033A)"),
        ("◌̻", "\u{033B}", "Laminal (U+033B)"),
        ("◌͡", "\u{0361}", "Affricate tie bar (U+0361)"),
        ("◌ʰ", "ʰ", "Aspirated (U+02B0)"),
        ("◌ʲ", "ʲ", "Palatalized (U+02B2)"),
        ("◌ʷ", "ʷ", "Labialized (U+02B7)"),
        ("◌̃", "\u{0303}", "Nasalized (U+0303)"),
        ("◌̥", "\u{0325}", "Voiceless (U+0325)"),
        ("◌̩", "\u{0329}", "Syllabic (U+0329)"),
        ("◌ː", "ː", "Long (U+02D0)"),
        ("◌̟", "\u{031F}", "Advanced (U+031F)"),
        ("◌̠", "\u{0320}", "Retracted (U+0320)")
    ]

    private var currentLayerMappings: [Int64: [String]] {
        isShiftLayer ? shiftMappings : baseMappings
    }

    private var selectedCycle: [String] {
        currentLayerMappings[selectedKeyCode] ?? []
    }

    private var filteredPickerSymbols: [IPASymbol] {
        guard !symbolSearch.isEmpty else { return ipaDatabase }
        let query = symbolSearch.lowercased()
        return ipaDatabase.filter { $0.searchKeywords.contains { $0.hasPrefix(query) } }
    }

    private var mappedSymbolSet: Set<String> {
        var set = Set<String>()
        for list in baseMappings.values { set.formUnion(list) }
        for list in shiftMappings.values { set.formUnion(list) }
        return set
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()

            Group {
                switch editorTab {
                case .keyboard:
                    keyboardEditorContent
                case .palette:
                    paletteEditorContent
                }
            }
            .padding(16)

            Divider()
            footerBar
        }
        .frame(minWidth: 880, minHeight: 600)
        .onAppear {
            guard !didLoadInitialState else { return }
            didLoadInitialState = true
            if let profileID, let existing = profileManager.profiles.first(where: { $0.id == profileID }) {
                profileName = existing.name
                paletteCharacters = existing.characters
                extraPaletteText = existing.characters.sorted().joined(separator: " ")
                baseMappings = existing.baseMappings
                shiftMappings = existing.shiftMappings
                blockUnmappedKeys = existing.blockUnmappedKeys
            } else {
                isNameFocused = true
            }
        }
    }

    // MARK: - Header
    private var headerBar: some View {
        HStack(spacing: 12) {
            TextField("Profile Name", text: $profileName)
                .textFieldStyle(.roundedBorder)
                .font(.headline)
                .focused($isNameFocused)
                .frame(maxWidth: 230)

            Spacer()

            Picker("", selection: $editorTab) {
                ForEach(EditorTab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .fixedSize()

            if editorTab == .keyboard {
                Menu {
                    Button("Add Prosody & Tie Bars (ˈ ˌ ː ͡ ◌̩)") {
                        mergeProsodyAndTieBars()
                    }
                    Button("Copy Default IPA Layout") {
                        baseMappings = EventTapManager.defaultMappings
                        shiftMappings = EventTapManager.defaultShiftMappings
                    }
                    Divider()
                    Toggle("Block unmapped Right Option keys", isOn: $blockUnmappedKeys)
                    Divider()
                    Button("Clear All Keys", role: .destructive) {
                        baseMappings.removeAll()
                        shiftMappings.removeAll()
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Keyboard options & templates")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Keyboard Editor Tab
    private var keyboardEditorContent: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Click a key, then choose or compose the symbols it cycles through.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Picker("", selection: $isShiftLayer) {
                    Text("⌥ Option").tag(false)
                    Text("⇧⌥ Shift+Option").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }

            keyboardGrid
            cycleInspector
            symbolComposerAndPicker
        }
    }

    private var keyboardGrid: some View {
        VStack(spacing: 8) {
            ForEach(Array(Self.qwertyRows.enumerated()), id: \.offset) { rowIndex, row in
                HStack(spacing: 8) {
                    ForEach(row) { keyCap in
                        keyCapButton(for: keyCap)
                    }
                }
                .padding(.leading, CGFloat(rowIndex) * 14)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(Color.primary.opacity(0.03))
        .cornerRadius(10)
    }

    @ViewBuilder
    private func keyCapButton(for keyCap: KeyCap) -> some View {
        let symbols = currentLayerMappings[keyCap.code] ?? []
        let isSelected = selectedKeyCode == keyCap.code
        let isMapped = !symbols.isEmpty

        Button {
            selectedKeyCode = keyCap.code
        } label: {
            VStack(spacing: 3) {
                HStack {
                    Text(keyCap.label)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(isSelected ? themeManager.accentColor : .secondary)
                    Spacer()
                    if symbols.count > 1 {
                        Text("×\(symbols.count)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }

                Text(previewText(for: symbols))
                    .font(.system(size: 17))
                    .foregroundStyle(isMapped ? .primary : .tertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(minWidth: 68, maxWidth: 88)
            .frame(height: 56)
            .background(
                isSelected
                ? themeManager.accentColor.opacity(0.20)
                : (isMapped ? themeManager.accentColor.opacity(0.08) : Color.primary.opacity(0.04))
            )
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isSelected
                        ? themeManager.accentColor
                        : (isMapped ? themeManager.accentColor.opacity(0.45) : Color.secondary.opacity(0.2)),
                        lineWidth: isSelected ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var cycleInspector: some View {
        let prefix = isShiftLayer ? "⇧⌥" : "⌥"
        let keyTitle = EventTapManager.keyName(for: selectedKeyCode)

        return HStack(spacing: 10) {
            Text("\(prefix)\(keyTitle)")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(themeManager.accentColor.opacity(0.15))
                .foregroundStyle(themeManager.accentColor)
                .cornerRadius(6)

            if selectedCycle.isEmpty {
                Text("No symbols assigned yet — type or click symbols below to add.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(selectedCycle.enumerated()), id: \.offset) { index, char in
                            let display = IPASymbol.symbolOrFallback(for: char).displayChar
                            HStack(spacing: 4) {
                                Text("\(index + 1).")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)

                                Text(display)
                                    .font(.system(size: 17))

                                if index > 0 {
                                    Button {
                                        moveSymbol(at: index, direction: -1)
                                    } label: {
                                        Image(systemName: "chevron.left")
                                            .font(.caption2)
                                    }
                                    .buttonStyle(.plain)
                                }

                                if index < selectedCycle.count - 1 {
                                    Button {
                                        moveSymbol(at: index, direction: 1)
                                    } label: {
                                        Image(systemName: "chevron.right")
                                            .font(.caption2)
                                    }
                                    .buttonStyle(.plain)
                                }

                                Button {
                                    removeSymbol(at: index)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.primary.opacity(0.06))
                            .cornerRadius(7)
                        }
                    }
                }

                Button("Clear") {
                    setCycle([], for: selectedKeyCode)
                }
                .font(.caption)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.03))
        .cornerRadius(10)
    }

    private var symbolComposerAndPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField("Type symbol or attach diacritics below...", text: $draftCluster)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { addDraftCluster() }

                Button("Add") {
                    addDraftCluster()
                }
                .buttonStyle(.borderedProminent)
                .disabled(draftCluster.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    Text("Diacritics:")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    ForEach(Self.quickDiacritics, id: \.mark) { item in
                        Button(item.label) {
                            draftCluster.append(item.mark)
                        }
                        .font(.system(size: 13))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.06))
                        .cornerRadius(5)
                        .buttonStyle(.plain)
                        .help(item.help)
                    }
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                TextField("Search IPA symbols (click to add to key)...", text: $symbolSearch)
                    .textFieldStyle(.plain)
                    .font(.caption)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.primary.opacity(0.06))
            .cornerRadius(6)

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))], spacing: 8) {
                    ForEach(filteredPickerSymbols) { symbol in
                        Button {
                            appendSymbolToSelectedKey(symbol.char)
                        } label: {
                            Text(symbol.displayChar)
                                .font(.system(size: 20))
                                .frame(width: 46, height: 38)
                                .background(
                                    selectedCycle.contains(symbol.char)
                                    ? themeManager.accentColor.opacity(0.18)
                                    : Color.primary.opacity(0.05)
                                )
                                .cornerRadius(7)
                        }
                        .buttonStyle(.plain)
                        .help(symbol.description.capitalized)
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(maxHeight: .infinity)
        }
        .padding(10)
        .background(Color.primary.opacity(0.03))
        .cornerRadius(10)
    }

    // MARK: - Palette Symbols Tab
    private var paletteEditorContent: some View {
        let previewChars = paletteCharacters.union(mappedSymbolSet).sorted()

        return VStack(alignment: .leading, spacing: 12) {
            Text("Everything you map on the Keyboard tab is automatically available in this profile's Palette filter. You can also paste or toggle extra Palette-only characters below.")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField("Space-separated IPA characters", text: $extraPaletteText)
                .textFieldStyle(.roundedBorder)
                .onChange(of: extraPaletteText) { _, newValue in
                    paletteCharacters = ProfileManager.parseCharacterSet(from: newValue)
                }

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 46))], spacing: 6) {
                    ForEach(previewChars, id: \.self) { char in
                        let display = IPASymbol.symbolOrFallback(for: char).displayChar
                        let isFromKeyboard = mappedSymbolSet.contains(char)
                        Text(display)
                            .font(.system(size: 20))
                            .frame(width: 44, height: 36)
                            .background(
                                isFromKeyboard
                                ? themeManager.accentColor.opacity(0.14)
                                : Color.primary.opacity(0.06)
                            )
                            .cornerRadius(6)
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(8)
            .background(Color.primary.opacity(0.03))
            .cornerRadius(8)
        }
    }

    // MARK: - Footer
    private var footerBar: some View {
        HStack {
            if !mappedSymbolSet.isEmpty {
                Text("\(Set(baseMappings.keys).union(shiftMappings.keys).count) key(s) mapped")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Cancel") {
                onClose()
            }
            .keyboardShortcut(.cancelAction)

            Button("Save") {
                let parsedExtra = ProfileManager.parseCharacterSet(from: extraPaletteText)
                let combinedPalette = paletteCharacters.union(parsedExtra)
                profileManager.saveProfile(
                    id: profileID,
                    name: profileName,
                    characters: combinedPalette,
                    baseMappings: baseMappings,
                    shiftMappings: shiftMappings,
                    blockUnmappedKeys: blockUnmappedKeys,
                    activateIfMapped: profileID == nil
                )
                onClose()
            }
            .buttonStyle(.borderedProminent)
            .disabled(profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Helpers
    private func previewText(for symbols: [String]) -> String {
        guard !symbols.isEmpty else { return "·" }
        return symbols.prefix(3).map { IPASymbol.symbolOrFallback(for: $0).displayChar }.joined(separator: " ")
    }

    private func setCycle(_ symbols: [String], for keyCode: Int64) {
        let cleaned = symbols.filter { !$0.isEmpty }
        if isShiftLayer {
            if cleaned.isEmpty {
                shiftMappings.removeValue(forKey: keyCode)
            } else {
                shiftMappings[keyCode] = cleaned
            }
        } else {
            if cleaned.isEmpty {
                baseMappings.removeValue(forKey: keyCode)
            } else {
                baseMappings[keyCode] = cleaned
            }
        }
    }

    private func appendSymbolToSelectedKey(_ char: String) {
        var cycle = selectedCycle
        if !cycle.contains(char) {
            cycle.append(char)
            setCycle(cycle, for: selectedKeyCode)
        }
    }

    private func moveSymbol(at index: Int, direction: Int) {
        var cycle = selectedCycle
        let target = index + direction
        guard cycle.indices.contains(index), cycle.indices.contains(target) else { return }
        cycle.swapAt(index, target)
        setCycle(cycle, for: selectedKeyCode)
    }

    private func removeSymbol(at index: Int) {
        var cycle = selectedCycle
        guard cycle.indices.contains(index) else { return }
        cycle.remove(at: index)
        setCycle(cycle, for: selectedKeyCode)
    }

    private func addDraftCluster() {
        let trimmed = draftCluster.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        appendSymbolToSelectedKey(trimmed)
        draftCluster = ""
    }

    private func mergeProsodyAndTieBars() {
        for (key, list) in EventTapManager.prosodyAndTieBarBaseMappings {
            var existing = baseMappings[key] ?? []
            for char in list where !existing.contains(char) {
                existing.append(char)
            }
            baseMappings[key] = existing
        }
        for (key, list) in EventTapManager.prosodyAndTieBarShiftMappings {
            var existing = shiftMappings[key] ?? []
            for char in list where !existing.contains(char) {
                existing.append(char)
            }
            shiftMappings[key] = existing
        }
    }
}
