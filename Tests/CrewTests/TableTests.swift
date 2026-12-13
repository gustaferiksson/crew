import AppKit
import SwiftUI
import Testing

@MainActor private func size(_ view: some View, in proposal: CGSize) -> CGSize {
    NSHostingController(rootView: view).sizeThatFits(in: proposal)
}

private func layout(available: CGFloat?, rows: [[String]]) -> some View {
    TableLayout(columnCount: rows[0].count, cap: 240, availableWidth: available, trailingColumns: rows[0].map { _ in false }, hairline: 1) {
        ForEach(rows.indices, id: \.self) { row in
            ForEach(rows[row].indices, id: \.self) { Text(rows[row][$0]).font(.subheadline) }
        }
        ForEach(1..<rows.count, id: \.self) { _ in Rectangle() }
    }
}

private let giftCards = [
    ["Presentkort", "Märkt belopp", "Utgångsdatum"],
    ["Åhléns, rosa", "400 kr", "14 december 2026"],
    ["Filmstaden, blå text", "400 kr", "Troligen 13 oktober 2027, om inköpsåret är 2025 enligt de handskrivna anteckningarna"],
]

@Suite struct TableTests {
    @MainActor @Test func aNarrowTableIsAsWideAsItsContentNotAsItsProposal() {
        let rows = [["A", "B"], ["x", "y"]]
        let wide = size(layout(available: nil, rows: rows), in: CGSize(width: 1000, height: 400))
        let narrow = size(layout(available: nil, rows: rows), in: CGSize(width: 100, height: 400))

        #expect(wide.width < 60, "\(wide)")
        #expect(wide == narrow)
    }

    @MainActor @Test func aFittedTableWrapsItsLongColumnInsteadOfOverflowing() {
        let natural = size(layout(available: nil, rows: giftCards), in: CGSize(width: 1000, height: 1000))
        let fitted = size(layout(available: 400, rows: giftCards), in: CGSize(width: 400, height: 1000))

        #expect(fitted.width <= 400, "\(fitted)")
        #expect(fitted.height > natural.height, "wrapped rows are taller: \(fitted) vs \(natural)")
    }

    @MainActor @Test func aTableThatCannotWrapEnoughKeepsItsIdealWidthSoItScrolls() {
        let fitted = size(layout(available: 40, rows: giftCards), in: CGSize(width: 1000, height: 1000))
        let natural = size(layout(available: nil, rows: giftCards), in: CGSize(width: 1000, height: 1000))

        #expect(fitted.height == natural.height, "\(fitted) vs \(natural)")
    }

    @MainActor @Test func aMarkdownTableGrowsTallerWhenItWrapsAndTheHostSeesEveryRow() throws {
        let source = giftCards.map { "| " + $0.joined(separator: " | ") + " |" }
        let gfm = ([source[0], "|---|---:|---|"] + source.dropFirst()).joined(separator: "\n")
        guard case .table(let table)? = markdownBlocks(from: gfm).first?.kind else { throw CocoaError(.coderReadCorrupt) }

        func hostedHeight(width: CGFloat) -> CGFloat {
            let host = NSHostingView(rootView: CrewTable(table).frame(width: width))
            let window = OffscreenWindow(size: NSSize(width: width, height: 600), styleMask: [.borderless])
            window.isRestorable = false
            window.contentView = host
            window.orderBack(nil)
            defer { window.orderOut(nil) }
            settle(0.1)
            return host.fittingSize.height.rounded()
        }
        let roomy = hostedHeight(width: 1600)
        let tight = hostedHeight(width: 360)

        #expect(roomy > 100, "roomy \(roomy)")
        #expect(tight > roomy + 15, "tight \(tight) roomy \(roomy)")
    }

    @Test func aStreamingTableGivesItsHeaderThenItsCompleteRowsUntilItCloses() {
        let block = #"[{"updateComponents":{"components":[{"id":"root","component":"Column","children":["t"]},{"id":"t","component":"Table","columns":["Kort","Belopp"],"rows":[["Åhléns, rosa","400 kr"],["Rituals","200 \"kr\""],["Filmstaden""#

        #expect(partialTable(in: String(block.prefix(120))) == nil || partialTable(in: String(block.prefix(120)))?.columns == nil)
        let open = partialTable(in: block)
        #expect(open?.columns == ["Kort", "Belopp"])
        #expect(open?.rows == [["Åhléns, rosa", "400 kr"], ["Rituals", "200 \"kr\""]])
        #expect(partialTable(in: block + #","1"]]},{"id":"x"#) == nil)
        #expect(partialTable(in: block.replacingOccurrences(of: #""component":"Column""#, with: #""component":"Card""#)) == nil)
    }
}
