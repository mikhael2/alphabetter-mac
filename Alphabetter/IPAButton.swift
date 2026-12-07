import SwiftUI

// MARK: - Shared IPA Symbol Button
/// Shared interactive button wrapper for IPA symbols across charts, search cards, and diacritic rows.
/// Handles click-to-insert, recents tracking, hover tooltip updates, spring animation, and context menu.
struct IPASymbolButton<Label: View>: View {
    let symbol: IPASymbol
    @ViewBuilder let label: (_ isHovering: Bool) -> Label

    @Environment(HoverState.self) private var hoverState
    @Environment(RecentsManager.self) private var recentsManager
    @State private var isHovering = false

    var body: some View {
        Button {
            EventTapManager.shared.insertFromMenu(symbol.char)
            recentsManager.add(symbol)
        } label: {
            label(isHovering)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
            hoverState.isHovering = hovering
            if hovering {
                hoverState.info = symbol.tooltipInfo
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHovering)
        .ipaContextMenu(for: symbol)
    }
}

// MARK: - IPA Grid Cell Button
struct IPAButton: View {
    let symbol: IPASymbol
    var size: CGFloat = 24

    @Environment(ThemeManager.self) private var themeManager

    var body: some View {
        IPASymbolButton(symbol: symbol) { isHovering in
            Text(symbol.displayChar)
                .font(.system(size: size, weight: .regular, design: .default))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(isHovering ? themeManager.accentColor : .primary)
                .scaleEffect(isHovering ? 1.2 : 1.0)
                .zIndex(isHovering ? 1 : 0)
        }
    }
}
