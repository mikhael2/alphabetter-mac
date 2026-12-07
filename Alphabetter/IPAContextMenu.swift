import SwiftUI

// MARK: - Shared IPA Symbol Context Menu
/// Applies the standard IPA symbol context menu (phonological features + profile management)
/// to any view.
struct IPAContextMenu: ViewModifier {
    let symbol: IPASymbol
    @Environment(ProfileManager.self) private var profileManager

    func body(content: Content) -> some View {
        content.contextMenu {
            if let features = symbol.features {
                VStack(alignment: .leading) {
                    Text("Phonological Features").font(.headline)
                    ForEach(features.activeFeatures, id: \.name) { feat in
                        Text("\(feat.value == .plus ? "+" : "-")\(feat.name)")
                    }
                }
            } else {
                Text("No feature data available")
            }

            Divider()

            Button("Copy Character (\(symbol.char))") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(symbol.char, forType: .string)
            }

            if let latex = symbol.latexCommand {
                Button("Copy LaTeX (\(latex))") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(latex, forType: .string)
                }
            }

            Divider()

            Menu("Add to Profile...") {
                if profileManager.profiles.isEmpty {
                    Text("No profiles found")
                } else {
                    ForEach(profileManager.profiles) { profile in
                        Button(action: {
                            profileManager.toggleSymbol(char: symbol.char, in: profile.id)
                        }) {
                            HStack {
                                Text(profile.name)
                                if profile.characters.contains(symbol.char) {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

extension View {
    func ipaContextMenu(for symbol: IPASymbol) -> some View {
        modifier(IPAContextMenu(symbol: symbol))
    }
}
