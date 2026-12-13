import SwiftUI

struct TableLayout: Layout {
    let columnCount: Int
    let cap: CGFloat
    let availableWidth: CGFloat?
    let trailingColumns: [Bool]
    let hairline: CGFloat

    private let columnGap: CGFloat = 16
    private let rowPadding: CGFloat = 8
    private let minimumColumn: CGFloat = 72

    struct Metrics {
        var ideal: [CGFloat]
        var minimum: [CGFloat]
    }

    func makeCache(subviews: Subviews) -> Metrics {
        let cells = subviews.prefix(rowCount(subviews) * columnCount)
        let ideal = (0..<columnCount).map { column in
            stride(from: column, to: cells.count, by: columnCount).map { min(cap, cells[$0].sizeThatFits(.unspecified).width) }.max() ?? 0
        }
        return Metrics(ideal: ideal, minimum: ideal.map { min($0, minimumColumn) })
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Metrics) -> CGSize {
        guard columnCount > 0 else { return .zero }
        let widths = columnWidths(cache)
        let heights = rowHeights(subviews, widths: widths)
        return CGSize(width: widths.reduce(0, +) + columnGap * CGFloat(columnCount - 1), height: heights.reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Metrics) {
        guard columnCount > 0 else { return }
        let widths = columnWidths(cache)
        let heights = rowHeights(subviews, widths: widths)
        let cellCount = heights.count * columnCount
        let tableWidth = widths.reduce(0, +) + columnGap * CGFloat(columnCount - 1)
        var top = bounds.minY
        for (row, height) in heights.enumerated() {
            if row > 0 {
                subviews[cellCount + row - 1].place(at: CGPoint(x: bounds.minX, y: top), anchor: .topLeading, proposal: ProposedViewSize(width: tableWidth, height: hairline))
            }
            var left = bounds.minX
            for column in 0..<columnCount {
                let cell = subviews[row * columnCount + column]
                let size = cell.sizeThatFits(ProposedViewSize(width: widths[column], height: nil))
                let offset = trailingColumns[column] ? widths[column] - size.width : 0
                cell.place(at: CGPoint(x: left + offset, y: top + rowPadding), anchor: .topLeading, proposal: ProposedViewSize(width: size.width, height: nil))
                left += widths[column] + columnGap
            }
            top += height
        }
    }

    private func rowCount(_ subviews: Subviews) -> Int {
        guard columnCount > 0 else { return 0 }
        return (subviews.count + 1) / (columnCount + 1)
    }

    private func rowHeights(_ subviews: Subviews, widths: [CGFloat]) -> [CGFloat] {
        (0..<rowCount(subviews)).map { row in
            let tallest = (0..<columnCount).map { subviews[row * columnCount + $0].sizeThatFits(ProposedViewSize(width: widths[$0], height: nil)).height }.max() ?? 0
            return tallest + rowPadding * 2
        }
    }

    private func columnWidths(_ metrics: Metrics) -> [CGFloat] {
        let budget = (availableWidth ?? .infinity) - columnGap * CGFloat(columnCount - 1)
        guard metrics.ideal.reduce(0, +) > budget, metrics.minimum.reduce(0, +) <= budget else { return metrics.ideal }

        var low: CGFloat = 0
        var high = metrics.ideal.max() ?? 0
        for _ in 0..<24 {
            let level = (low + high) / 2
            let total = zip(metrics.ideal, metrics.minimum).map { min($0, max($1, level)) }.reduce(0, +)
            if total > budget { high = level } else { low = level }
        }
        return zip(metrics.ideal, metrics.minimum).map { min($0, max($1, low)) }
    }
}
