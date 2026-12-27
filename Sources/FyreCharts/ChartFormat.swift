import Foundation
import FyreSwiftUI

/// How an axis writes its values: `format="currency" currencyCode="EUR"`, `format="number" format:fractionLength="1"`, or
/// `format="dateTime" format:month="wide"`. The parts have the names of the format styles in Swift.
enum ChartFormat {
    case number(FloatingPointFormatStyle<Double>)
    case percent(FloatingPointFormatStyle<Double>.Percent)
    case currency(FloatingPointFormatStyle<Double>.Currency)
    case date(Date.FormatStyle)

    private enum Kind: String, CaseIterable { case number, percent, currency, dateTime }

    @MainActor
    init?(of node: FyreNode, in page: FyreRenderContext) throws {
        let kind: Kind? = node.word("format", in: page)
        switch kind {
        case nil:
            return nil
        case .number:
            self = .number(node.numberFormat(.number, in: page))
        case .percent:
            self = .percent(node.numberFormat(.percent, in: page))
        case .currency:
            guard let code = node.attributeValue(for: "currencyCode"), !code.isEmpty else { throw ChartError("'currencyCode' is missing, such as EUR.") }
            let format = node.numberFormat(FloatingPointFormatStyle<Double>.Currency(code: code), in: page)
            let presentation: Presentation? = node.word("format:presentation", in: page)
            self = .currency(presentation.map { format.presentation($0.value) } ?? format)
        case .dateTime:
            self = .date(node.dateFormat(in: page))
        }
    }
}

/// What the formats for a number, a percentage and an amount of money have in common.
private protocol NumberFormat {
    func precision(_ precision: NumberFormatStyleConfiguration.Precision) -> Self
    func grouping(_ grouping: NumberFormatStyleConfiguration.Grouping) -> Self
    func notation(_ notation: NumberFormatStyleConfiguration.Notation) -> Self
    func scale(_ multiplicand: Double) -> Self
}

extension FloatingPointFormatStyle: NumberFormat {}
extension FloatingPointFormatStyle.Percent: NumberFormat {}
extension FloatingPointFormatStyle.Currency: NumberFormat {}

private enum Grouping: String, CaseIterable { case automatic, never }
private enum Notation: String, CaseIterable { case automatic, compactName, scientific }

private enum Presentation: String, CaseIterable {
    case standard, narrow, isoCode, fullName

    var value: CurrencyFormatStyleConfiguration.Presentation {
        switch self {
        case .standard: .standard
        case .narrow: .narrow
        case .isoCode: .isoCode
        case .fullName: .fullName
        }
    }
}

extension FyreNode {
    fileprivate func numberFormat<Format: NumberFormat>(_ format: Format, in page: FyreRenderContext) -> Format {
        var format = format
        // Foundation ends the app if a number has more digits than it can count.
        if let digits = count("format:fractionLength", in: 0...30, page) {
            format = format.precision(.fractionLength(digits))
        } else if let digits = count("format:significantDigits", in: 1...30, page) {
            format = format.precision(.significantDigits(digits))
        } else if let digits = count("format:integerLength", in: 0...30, page) {
            format = format.precision(.integerLength(digits))
        }
        if let grouping: Grouping = word("format:grouping", in: page) { format = format.grouping(grouping == .never ? .never : .automatic) }
        switch word("format:notation", in: page) as Notation? {
        case .compactName: format = format.notation(.compactName)
        case .scientific: format = format.notation(.scientific)
        case .automatic, nil: break
        }
        return finiteDouble(for: "format:scale", session: page.session).map(format.scale) ?? format
    }

    /// Without any part, a date is written as the language of the user does it. A part without a word, such as `format:day`, has the form that Swift gives it.
    fileprivate func dateFormat(in page: FyreRenderContext) -> Date.FormatStyle {
        var format = Date.FormatStyle.dateTime
        switch part("year", in: page) as Year? {
        case .plain: format = format.year()
        case .defaultDigits: format = format.year(.defaultDigits)
        case .twoDigits: format = format.year(.twoDigits)
        case nil: break
        }
        switch part("quarter", in: page) as Quarter? {
        case .plain: format = format.quarter()
        case .abbreviated: format = format.quarter(.abbreviated)
        case .wide: format = format.quarter(.wide)
        case .narrow: format = format.quarter(.narrow)
        case .oneDigit: format = format.quarter(.oneDigit)
        case .twoDigits: format = format.quarter(.twoDigits)
        case nil: break
        }
        switch part("month", in: page) as Month? {
        case .plain: format = format.month()
        case .abbreviated: format = format.month(.abbreviated)
        case .wide: format = format.month(.wide)
        case .narrow: format = format.month(.narrow)
        case .defaultDigits: format = format.month(.defaultDigits)
        case .twoDigits: format = format.month(.twoDigits)
        case nil: break
        }
        switch part("week", in: page) as Week? {
        case .plain: format = format.week()
        case .defaultDigits: format = format.week(.defaultDigits)
        case .twoDigits: format = format.week(.twoDigits)
        case .weekOfMonth: format = format.week(.weekOfMonth)
        case nil: break
        }
        switch part("day", in: page) as Digits? {
        case .plain: format = format.day()
        case .defaultDigits: format = format.day(.defaultDigits)
        case .twoDigits: format = format.day(.twoDigits)
        case nil: break
        }
        switch part("weekday", in: page) as Weekday? {
        case .plain: format = format.weekday()
        case .abbreviated: format = format.weekday(.abbreviated)
        case .wide: format = format.weekday(.wide)
        case .narrow: format = format.weekday(.narrow)
        case .short: format = format.weekday(.short)
        case nil: break
        }
        if (part("hour", in: page) as Plain?) != nil { format = format.hour() }
        switch part("minute", in: page) as Digits? {
        case .plain: format = format.minute()
        case .defaultDigits: format = format.minute(.defaultDigits)
        case .twoDigits: format = format.minute(.twoDigits)
        case nil: break
        }
        switch part("second", in: page) as Digits? {
        case .plain: format = format.second()
        case .defaultDigits: format = format.second(.defaultDigits)
        case .twoDigits: format = format.second(.twoDigits)
        case nil: break
        }
        return format
    }

    /// `format:month="wide"`, or `format:month` without a form.
    private func part<Word: RawRepresentable<String> & CaseIterable>(_ name: String, in page: FyreRenderContext) -> Word? {
        let name = "format:\(name)"
        guard let text = attributeValue(for: name) else { return nil }
        return text.allSatisfy(\.isWhitespace) || text == "true" ? Word(rawValue: "true") : word(name, in: page)
    }
}

// The parts of a date. `plain` stands for the part without a word, as `.month()` in Swift.

private enum Plain: String, CaseIterable { case plain = "true" }
private enum Digits: String, CaseIterable { case plain = "true", defaultDigits, twoDigits }
private typealias Year = Digits
private enum Quarter: String, CaseIterable { case plain = "true", abbreviated, wide, narrow, oneDigit, twoDigits }
private enum Month: String, CaseIterable { case plain = "true", abbreviated, wide, narrow, defaultDigits, twoDigits }
private enum Week: String, CaseIterable { case plain = "true", defaultDigits, twoDigits, weekOfMonth }
private enum Weekday: String, CaseIterable { case plain = "true", abbreviated, wide, narrow, short }
