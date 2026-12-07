import SwiftUI

struct VowelChartView: View {
    private let heights = IPAHeight.allCases
    private let backnesses = IPABackness.allCases
    @Environment(ThemeManager.self) private var themeManager

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            Grid(horizontalSpacing: 1, verticalSpacing: 1) {
                GridRow {
                    Color.clear.frame(width: 80, height: 30)
                    ForEach(backnesses) { back in
                        Text(back.rawValue.capitalized).font(.caption).fontWeight(.bold)
                            .frame(width: 60, height: 30)
                            .background(themeManager.accentColor.opacity(0.15))
                    }
                }
                ForEach(heights) { height in
                    GridRow {
                        Text(height.rawValue.capitalized).font(.caption).fontWeight(.bold)
                            .frame(width: 80, height: 40, alignment: .trailing)
                            .padding(.trailing, 5)
                            .background(themeManager.accentColor.opacity(0.15))
                        ForEach(backnesses) { back in
                            let pair = IPASymbol.vowelsByCell[VowelCellKey(height: height, backness: back)]
                            let unrounded = pair?.unrounded
                            let rounded = pair?.rounded
                            HStack(spacing: 0) {
                                if let s = unrounded { IPAButton(symbol: s) } else { Color.clear }
                                if let s = rounded { IPAButton(symbol: s) } else { Color.clear }
                            }
                            .frame(width: 60, height: 40)
                            .background((unrounded != nil || rounded != nil) ? Color.clear : Color.primary.opacity(0.05))
                            .border(Color.gray.opacity(0.2))
                        }
                    }
                }
            }.padding()
        }
    }
}
