import Charts
import Foundation
import FyreSwiftUI
import SwiftUI

/// What is wrong with a chart, in words for the author of the page.
struct ChartError: LocalizedError {
    let errorDescription: String?

    init(_ description: String) { errorDescription = description }
}

/// A type that a value in a chart can have. A page also writes it in an attribute, and gets it in an event.
protocol PageValue: Plottable, Comparable, Encodable, Sendable {
    init?(inPage text: String)
}

extension String: PageValue {
    init(inPage text: String) { self = text }
}

extension Int: PageValue {
    init?(inPage text: String) {
        guard let number = Double(inPage: text), let whole = Int(exactly: number.rounded()) else { return nil }
        self = whole
    }
}

extension Double: PageValue {
    init?(inPage text: String) {
        guard let number = Double(text), number.isFinite else { return nil }
        self = number
    }
}

extension Date: PageValue {
    init?(inPage text: String) {
        guard let date = try? FyreDateStrategy().parse(text) else { return nil }
        self = date
    }
}

/// A value whose type is only known when the page is there: a text, a number or a date.
protocol PlottableBox {
    associatedtype Value: PageValue
    var plottable: PlottableValue<Value> { get }
}

extension PlottableValue: PlottableBox where Value: PageValue {
    var plottable: Self { self }
}

/// A value with its name, such as `.value("City", "Berlin")`.
struct ChartValue {
    /// A number that has no decimal point is whole, as in Swift. The marks at an axis with whole numbers are whole, too.
    enum Kind { case text, whole, number, date }

    let box: any PlottableBox
    let kind: Kind
    let text: String?
    /// The number, or the date in seconds. A text has none.
    let number: Double?
    private let label: Text

    /// The same value for a mark whose other end is not a whole number.
    var fraction: any PlottableBox { if kind == .whole, let number { PlottableValue.value(label, number) } else { box } }

    init(_ label: Text, _ text: String) {
        self.label = label
        (box, kind, self.text, number) = (PlottableValue.value(label, text), .text, text, nil)
    }

    init(_ label: Text, _ whole: Int) {
        self.label = label
        (box, kind, text, number) = (PlottableValue.value(label, whole), .whole, nil, Double(whole))
    }

    /// Swift Charts ends the app if it cannot count from one end of an axis to the other.
    init(_ label: Text, _ number: Double) throws {
        guard abs(number) <= 1e300 else { throw ChartError("\(number) is too large for a chart.") }
        self.label = label
        (box, kind, text, self.number) = (PlottableValue.value(label, number), .number, nil, number)
    }

    init(_ label: Text, _ date: Date, unit: Calendar.Component? = nil) {
        self.label = label
        box = if let unit { PlottableValue.value(label, date, unit: unit) } else { PlottableValue.value(label, date) }
        (kind, text, number) = (.date, nil, date.timeIntervalSinceReferenceDate)
    }
}

// MARK: - In a Style

extension FyreArguments {
    /// `by: .value("City", attr(city))`. This is `nil` if there is something else.
    func chartValue(_ label: String) throws -> ChartValue? {
        guard let value = callIfPresent(label, named: "value") else { return nil }
        let name: Text = try value.value(at: 0)
        if let unit = try value.valueIfPresent("unit", as: CalendarUnit.self) {
            return ChartValue(name, try value.value(at: 1, as: Date.self), unit: unit.component)
        }
        guard let plotted = try value.plottedIfPresent(at: 1) else { throw ChartError("A .value(…) has a name and a value.") }
        return switch plotted {
        case .whole(let whole): ChartValue(name, whole)
        case .number(let number): try ChartValue(name, number)
        case .text(let text): ChartValue(name, text)
        case .date(let date): ChartValue(name, date)
        }
    }

    enum Plotted {
        case whole(Int), number(Double), text(String), date(Date)

        /// The value of an attribute is a date, or else a number, or else a text.
        init(inPage text: String) {
            self = if let date = Date(inPage: text) {
                .date(date)
            } else if let whole = Int(text) {
                .whole(whole)
            } else if let number = Double(inPage: text) {
                .number(number)
            } else {
                .text(text)
            }
        }
    }

    /// A value of any type that a chart can show. Where a text can stand, a date is `Date("2026-12-26", strategy: .iso8601)`.
    func plottedIfPresent(at position: Int) throws -> Plotted? {
        if let whole = try? valueIfPresent(at: position, as: Int.self) { return .whole(whole) }
        if let number = try? valueIfPresent(at: position, as: Double.self) { return .number(number) }
        if let text = try? valueIfPresent(at: position, as: String.self) { return .text(text) }
        return try valueIfPresent(at: position, as: Date.self).map { .date($0) }
    }

    /// The elements of a list, which all have one type.
    func plottedList() throws -> PlottedList {
        var all: [Plotted] = []
        while let next = try plottedIfPresent(at: all.count) { all.append(next) }
        guard let list = PlottedList(all) else { throw ChartError("All values of a list need the same type: texts, numbers or dates.") }
        return list
    }
}

/// Several values of one type, such as the `domain` of a scale.
enum PlottedList {
    case texts([String]), wholes([Int]), numbers([Double]), dates([Date])

    /// `0,50,100`, `2026-12-01,2026-12-08` or `Berlin,Paris`. As for a mark, a value is a date, or else a number, or else a text.
    init(inPage text: String) throws {
        let list = Self(text.split(separator: ",").map { .init(inPage: $0.trimmingCharacters(in: .whitespaces)) })
        guard let list else { throw ChartError("All 'values' need the same type: texts, numbers or dates.") }
        self = list
    }

    init?(_ values: [FyreArguments.Plotted]) {
        let wholes = values.compactMap { if case .whole(let whole) = $0 { whole } else { nil } }
        let numbers = values.compactMap {
            switch $0 {
            case .whole(let whole): Double(whole)
            case .number(let number) where abs(number) <= 1e300: number
            default: nil
            }
        }
        let texts = values.compactMap { if case .text(let text) = $0 { text } else { nil } }
        let dates = values.compactMap { if case .date(let date) = $0 { date } else { nil } }
        if wholes.count == values.count {
            self = .wholes(wholes)
        } else if numbers.count == values.count {
            self = .numbers(numbers)
        } else if texts.count == values.count {
            self = .texts(texts)
        } else if dates.count == values.count {
            self = .dates(dates)
        } else {
            return nil
        }
    }
}

/// A part of a date, such as `.month`.
enum CalendarUnit: String {
    case era, year, yearForWeekOfYear, quarter, month, weekOfYear, weekOfMonth, weekday, weekdayOrdinal, dayOfYear, day, hour, minute, second
    case nanosecond

    var component: Calendar.Component {
        switch self {
        case .era: .era
        case .year: .year
        case .yearForWeekOfYear: .yearForWeekOfYear
        case .quarter: .quarter
        case .month: .month
        case .weekOfYear: .weekOfYear
        case .weekOfMonth: .weekOfMonth
        case .weekday: .weekday
        case .weekdayOrdinal: .weekdayOrdinal
        case .dayOfYear: .dayOfYear
        case .day: .day
        case .hour: .hour
        case .minute: .minute
        case .second: .second
        case .nanosecond: .nanosecond
        }
    }
}
