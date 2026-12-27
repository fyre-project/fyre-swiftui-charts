import Charts
import Foundation
import FyreSwiftUI

/// The values that one scale of a chart gets.
///
/// Swift Charts ends the app if a scale cannot show its values, or never comes back from millions of grid lines. In Swift, the author of the chart
/// finds that at once. The values of a page come from a server, and can change at any time. So the library looks at them first, and leaves out a modifier
/// that would end the app.
struct ChartData {
    private(set) var kinds: Set<ChartValue.Kind> = []
    /// Each text takes as much room on an axis as the number 1.
    private var texts: Set<String> = []
    private(set) var lowest = Double.infinity
    private(set) var highest = -Double.infinity
    /// Whether a bar or an area goes from 0 to its value here.
    let goesFromZero: Bool
    /// Whether the chart itself says which values the scale covers.
    private(set) var hasDomain = false
    /// Without a domain, an axis of numbers begins at 0. `chartYScale(domain: .automatic(includesZero: false))` says that it does not.
    private var includesZero = true

    /// `domain` is what the chart itself says about the scale.
    init(for scale: ChartScale, of marks: Mark, domain: ScaleValues?) {
        goesFromZero = marks.axesFromZero.contains(scale)
        for value in marks.values[scale] ?? [] {
            kinds.insert(value.kind == .whole ? .number : value.kind)
            if let text = value.text { texts.insert(text) }
            guard let number = value.number else { continue }
            (lowest, highest) = (min(lowest, number), max(highest, number))
        }
        includesZero = domain?.includesZero ?? true
        if let names = domain?.texts {
            kinds.insert(.text)
            texts = Set(names)
        }
        if let bounds = domain?.bounds {
            hasDomain = true
            (lowest, highest) = (bounds.lowerBound, bounds.upperBound)
        }
    }

    /// How much an axis can cover at most, in numbers or in seconds.
    var length: Double {
        guard highest >= lowest else { return Double(texts.count) }
        return Double(texts.count) + numbersLength
    }

    private var numbersLength: Double {
        hasDomain || !includesZero || kinds == [.date] ? highest - lowest : max(highest, 0) - min(lowest, 0)
    }

    /// Why a scale of this type cannot show these values, or `nil`.
    func problem(with type: PageScaleType.Kind) -> String? {
        // Version 26 ends the app over a text with any other type, and over this one if there is something else, too. Version 27 makes no use of the type then.
        if kinds.contains(.text) {
            guard case .category = type else { return "Texts can only have the type .category, which they also have without saying so." }
            return kinds == [.text] ? nil : "Only texts can have the type .category, and here is something else, too."
        }
        let lowest = goesFromZero && !hasDomain ? min(lowest, 0) : lowest
        switch type {
        case .linear:
            return nil
        case .date:
            return "Swift Charts shows no chart with the type .date. An axis with dates needs no type."
        case .category:
            return kinds.isEmpty ? nil : "Only texts can have the type .category."
        case .log:
            guard lowest <= 0 else { return nil }
            let reason = goesFromZero && !hasDomain ? "A bar and an area begin at 0" : "There is a value that is not above 0"
            return "\(reason), which a scale of the type .log does not have. Say a domain that begins above 0."
        case .squareRoot:
            return lowest < 0 ? "There is a value below 0, which has no square root." : nil
        case .power(let exponent):
            guard exponent > 0 else { return "The exponent has to be above 0." }
            guard lowest >= 0 || hasDomain && exponent == exponent.rounded() else {
                return "There is a value below 0. Say a domain, and take a whole exponent."
            }
            let largest = max(abs(lowest), abs(highest), 10)
            return !largest.isFinite || exponent * log10(largest) < 300 ? nil : "The exponent is too large for these values."
        case .symmetricLog(let slope):
            return slope > 0 ? nil : "The slope has to be above 0."
        }
    }
}
