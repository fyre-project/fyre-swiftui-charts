import Charts
import FyreSwiftUI
import SwiftUI

// An attribute is plain data. What is wrong with one is reported by the client, and the element goes on without it.

extension FyreNode {
    /// `position="leading"`: one of the words of `Word`.
    func word<Word: RawRepresentable<String> & CaseIterable>(_ name: String, in page: FyreRenderContext) -> Word? {
        let words = Word.allCases.map { "\"\($0.rawValue)\"" }.joined(separator: ", ")
        return attributeValue(for: name, expected: "one of \(words)", session: page.session) { Word(rawValue: $0) }
    }

    /// `centered`, or `centered="false"`. Without the attribute, this is `nil`, and Swift Charts decides.
    func flag(_ name: String, in page: FyreRenderContext) -> Bool? { explicitBool(for: name, session: page.session) }

    func points(_ name: String, in page: FyreRenderContext) -> CGFloat? { finiteDouble(for: name, session: page.session).map { CGFloat($0) } }

    /// A whole number from `range`.
    func count(_ name: String, in range: ClosedRange<Int>, _ page: FyreRenderContext) -> Int? {
        attributeValue(for: name, expected: "a whole number from \(range.lowerBound) to \(range.upperBound)", session: page.session) { text in
            Int(text).flatMap { range.contains($0) ? $0 : nil }
        }
    }

    /// `stroke="2"`, and the other parts of a `StrokeStyle`: `stroke:dash="2,4"`, `stroke:lineCap="round"` and so on.
    func stroke(in page: FyreRenderContext) -> StrokeStyle? {
        let parts = ["lineCap", "lineJoin", "miterLimit", "dash", "dashPhase"].map { "stroke:\($0)" }
        guard (["stroke"] + parts).contains(where: { attributeValue(for: $0) != nil }) else { return nil }
        let dash = attributeValue(for: "stroke:dash", expected: "lengths with commas in between, such as \"2,4\"", session: page.session) { text in
            let lengths = text.split(separator: ",").map { Double(inPage: $0.trimmingCharacters(in: .whitespaces)) }
            return lengths.contains { $0 == nil || $0! < 0 } ? nil : lengths.compactMap { $0.map { CGFloat($0) } }
        }
        let cap: LineCap? = word("stroke:lineCap", in: page), join: LineJoin? = word("stroke:lineJoin", in: page)
        return StrokeStyle(
            lineWidth: points("stroke", in: page) ?? 1, lineCap: cap?.value ?? .butt, lineJoin: join?.value ?? .miter,
            miterLimit: points("stroke:miterLimit", in: page) ?? 10, dash: dash ?? [], dashPhase: points("stroke:dashPhase", in: page) ?? 0
        )
    }

    /// `anchor="bottom"`, or `anchor="0.5,1"`
    func point(_ name: String, in page: FyreRenderContext) -> UnitPoint? {
        attributeValue(for: name, expected: "a word such as \"bottom\", or two numbers such as \"0.5,1\"", session: page.session) { text in
            if text == "zero" { return .zero }
            if let place = Place(rawValue: text) { return place.point }
            let numbers = text.split(separator: ",", omittingEmptySubsequences: false).map { Double(inPage: $0.trimmingCharacters(in: .whitespaces)) }
            guard numbers.count == 2, let x = numbers[0], let y = numbers[1] else { return nil }
            return UnitPoint(x: x, y: y)
        }
    }

    /// `multiLabelAlignment="topLeading"`
    func alignment(_ name: String, in page: FyreRenderContext) -> Alignment? { (word(name, in: page) as Place?)?.alignment }
}

private enum LineCap: String, CaseIterable {
    case butt, round, square

    var value: CGLineCap {
        switch self {
        case .butt: .butt
        case .round: .round
        case .square: .square
        }
    }
}

private enum LineJoin: String, CaseIterable {
    case miter, round, bevel

    var value: CGLineJoin {
        switch self {
        case .miter: .miter
        case .round: .round
        case .bevel: .bevel
        }
    }
}

private enum Place: String, CaseIterable {
    case center, leading, trailing, top, bottom, topLeading, topTrailing, bottomLeading, bottomTrailing

    var alignment: Alignment {
        switch self {
        case .center: .center
        case .leading: .leading
        case .trailing: .trailing
        case .top: .top
        case .bottom: .bottom
        case .topLeading: .topLeading
        case .topTrailing: .topTrailing
        case .bottomLeading: .bottomLeading
        case .bottomTrailing: .bottomTrailing
        }
    }

    var point: UnitPoint {
        switch self {
        case .center: .center
        case .leading: .leading
        case .trailing: .trailing
        case .top: .top
        case .bottom: .bottom
        case .topLeading: .topLeading
        case .topTrailing: .topTrailing
        case .bottomLeading: .bottomLeading
        case .bottomTrailing: .bottomTrailing
        }
    }
}
