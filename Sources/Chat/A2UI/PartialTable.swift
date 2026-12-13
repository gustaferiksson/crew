import Foundation

nonisolated struct PartialTable: Equatable {
    let columns: [String]?
    let rows: [[String]]
}

nonisolated private let quoted = #"\s*"(?:[^"\\]|\\.)*"\s*,?"#

nonisolated func partialTable(in prefix: String) -> PartialTable? {
    guard !prefix.contains(/"component"\s*:\s*"Card"/),
          let marker = prefix.ranges(of: /"component"\s*:\s*"Table"/).last,
          let start = prefix[..<marker.lowerBound].lastIndex(of: "{")
    else { return nil }

    let text = prefix[start...]
    let columns = text.firstMatch(of: try! Regex(#""columns"\s*:\s*(\[(?:\#(quoted))*\s*\])"#)).flatMap { decodeStrings(String($0.output[1].substring ?? "")) }
    guard let rowsStart = text.firstMatch(of: /"rows"\s*:\s*\[/)?.range.upperBound else { return PartialTable(columns: columns, rows: []) }

    let rowsText = text[rowsStart...]
    let rowMatches = rowsText.matches(of: try! Regex(#"\[(?:\#(quoted))*\s*\]"#))
    let rows = rowMatches.compactMap { decodeStrings(String(rowsText[$0.range])) }
    let rest = rowMatches.last.map { rowsText[$0.range.upperBound...] } ?? rowsText
    guard !rest.drop(while: { $0 == "," || $0.isWhitespace }).hasPrefix("]") else { return nil }

    return PartialTable(columns: columns, rows: rows)
}

nonisolated private func decodeStrings(_ json: String) -> [String]? {
    try? JSONDecoder().decode([String].self, from: Data(json.utf8))
}
