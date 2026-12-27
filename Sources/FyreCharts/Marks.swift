import Charts
import FyreSwiftUI
import SwiftUI

extension FyreElementRegistry {
    func registerMarks() {
        registerMark("BarMark", fromZero: true) { try AnyChartContent(bar: $0) }
        registerMark("RectangleMark") { try AnyChartContent(rectangle: $0) }
        registerMark("RuleMark") { try AnyChartContent(rule: $0) }
        registerMark("PointMark") { try AnyChartContent(point: $0) }
        registerMark("LineMark") { try AnyChartContent(line: $0) }
        registerMark("AreaMark", fromZero: true) { try AnyChartContent(area: $0) }
        registerMark("SectorMark") { try AnyChartContent(sector: $0) }
        registerContent("Plot") { node, page in Mark(page.content(of: node, as: Mark.self), page: page) }
    }

    /// `fromZero` says that the mark goes from 0 to its value.
    private func registerMark(_ name: String, fromZero: Bool = false, _ make: @escaping @MainActor (MarkAttributes) throws -> AnyChartContent) {
        registerContent(name) { node, page in
            let attributes = MarkAttributes(node: node, page: page)
            return Mark(try make(attributes), values: try attributes.scaleValues(), axesFromZero: fromZero ? attributes.axesWithOneValue : [], page: page)
        }
    }
}

// MARK: - Where a Mark Is

/// Two values of one type.
private protocol PlottableEnds {
    associatedtype Value: PageValue
    var start: PlottableValue<Value> { get }
    var end: PlottableValue<Value> { get }
}

private struct Ends<Value: PageValue>: PlottableEnds {
    let start, end: PlottableValue<Value>
}

/// Where a mark is on one axis, by the attributes `x`, `xStart` and `xEnd`, or `y`, `yStart` and `yEnd`.
private enum Place {
    /// `x:label="Day" x:value="Monday"`
    case value(any PlottableBox)
    /// `xStart:label="Start" xStart:value="8" xEnd:label="End" xEnd:value="17"`
    case values(any PlottableEnds)
    /// `xStart="10" xEnd="40"`, in points from the edge of the plot. Without both, it is everything.
    case points(start: CGFloat?, end: CGFloat?)
    /// `x="20"`, which only a rule has.
    case point(CGFloat)
}

/// Either a value or a number of points.
private enum PlaceValue {
    case value(ChartValue), points(CGFloat)

    var points: CGFloat? { if case .points(let points) = self { points } else { nil } }
}

/// What a page says about a mark.
@MainActor
private struct MarkAttributes {
    let node: FyreNode
    let page: FyreRenderContext

    /// `x:label="Day" x:value="2026-12-26" x:unit="day"`. The value is a date, or else a number, or else a text.
    func valueIfPresent(_ name: String) throws -> ChartValue? {
        let (text, label) = (node.attributeValue(for: "\(name):value"), node.attributeValue(for: "\(name):label"))
        guard text != nil || label != nil else { return nil }
        guard let text else { throw ChartError("'\(name):value' is missing.") }
        guard let label else { throw ChartError("'\(name):label' is missing. VoiceOver reads it.") }
        let units = "a part of a date, such as \"day\" or \"month\""
        let unit = node.attributeValue(for: "\(name):unit", expected: units, session: page.session, parse: CalendarUnit.init)
        let plotted = FyreArguments.Plotted(inPage: text)
        if unit != nil, case .date = plotted {} else if unit != nil { throw ChartError("'\(name):value' has to be a date, because it has a unit.") }
        return switch plotted {
        case .date(let date): ChartValue(Text(label), date, unit: unit?.component)
        case .whole(let whole): ChartValue(Text(label), whole)
        case .number(let number): try ChartValue(Text(label), number)
        case .text(let text): ChartValue(Text(label), text)
        }
    }

    func value(_ name: String) throws -> ChartValue {
        guard let value = try valueIfPresent(name) else { throw ChartError("'\(name):value' is missing.") }
        return value
    }

    func points(_ name: String) -> CGFloat? {
        node.attributeValue(for: name, expected: "a number of points, or a value with \(name):label and \(name):value", session: page.session) { text in
            Double(inPage: text).map { CGFloat($0) }
        }
    }

    func pointOrValue(_ name: String) throws -> PlaceValue? { try valueIfPresent(name).map { .value($0) } ?? points(name).map { .points($0) } }

    func place(_ axis: String) throws -> Place {
        if let value = try valueIfPresent(axis) { return .value(value.box) }
        guard node.attributeValue(for: axis) == nil else {
            throw ChartError("'\(axis)' has to be a value with a name here, such as \(axis):label=\"Day\" \(axis):value=\"Monday\".")
        }
        switch (try pointOrValue("\(axis)Start"), try pointOrValue("\(axis)End")) {
        case (.value(let start), .value(let end)): return .values(try ends(start, end, of: axis))
        case (.value, _), (_, .value):
            throw ChartError("'\(axis)Start' and '\(axis)End' both have to be a value, or both a number of points.")
        case (let start, let end): return .points(start: start?.points, end: end?.points)
        }
    }

    /// For a rule, a number of points can also be a single place.
    func pointOrPlace(_ axis: String) throws -> Place {
        if try valueIfPresent(axis) == nil, let point = points(axis) { return .point(point) }
        return try place(axis)
    }

    private func ends(_ start: ChartValue, _ end: ChartValue, of axis: String) throws -> any PlottableEnds {
        func ends<Box: PlottableBox>(_ start: Box, _ end: any PlottableBox) -> (any PlottableEnds)? {
            (end as? PlottableValue<Box.Value>).map { Ends(start: start.plottable, end: $0) }
        }
        if let ends = ends(start.box, end.box) ?? ends(start.fraction, end.fraction) { return ends }
        throw ChartError("'\(axis)Start' and '\(axis)End' have to be values of the same type.")
    }

    /// `50%` of what is there, `-4` for 4 points less on each side, `20` points, or `automatic`
    func dimension(_ name: String) -> MarkDimension {
        let forms = "\"automatic\", a number of points, a share such as \"50%\", or \"-4\" for 4 points less on each side"
        return node.attributeValue(for: name, expected: forms, session: page.session) { text in
            if text == "automatic" { return .automatic }
            if text.hasSuffix("%") { return Double(inPage: String(text.dropLast())).map { .ratio($0 / 100) } }
            if text.hasPrefix("-") { return Double(inPage: String(text.dropFirst())).map { .inset($0) } }
            return Double(inPage: text).map { .fixed($0) }
        } ?? .automatic
    }

    var stacking: MarkStackingMethod {
        let words = "\"standard\", \"normalized\", \"center\" or \"unstacked\""
        return switch node.attributeValue(for: "stacking", expected: words, session: page.session, parse: Stacking.init) {
        case .standard, nil: .standard
        case .normalized: .normalized
        case .center: .center
        case .unstacked: .unstacked
        }
    }

    private enum Stacking: String { case standard, normalized, center, unstacked }

    // MARK: - For the Scales

    func scaleValues() throws -> [ChartScale: [ChartValue]] {
        func values(_ names: String...) throws -> [ChartValue] { try names.compactMap(valueIfPresent) }
        return [
            .x: try values("x", "xStart", "xEnd"), .y: try values("y", "yStart", "yEnd"), .angle: try values("angle"),
        ].filter { !$0.value.isEmpty }
    }

    var axesWithOneValue: Set<ChartScale> {
        Set([("x", ChartScale.x), ("y", .y)].filter { node.attributeValue(for: "\($0.0):value") != nil }.map(\.1))
    }
}

// MARK: - The Marks

extension AnyChartContent {
    /// The message for places that a mark does not have in Swift Charts.
    private static func noPlace(_ mark: String, _ needs: String) -> ChartError {
        ChartError("\(mark) needs \(needs).")
    }

    fileprivate init(bar mark: MarkAttributes) throws {
        let x = try mark.place("x"), y = try mark.place("y")
        let width = mark.dimension("width")
        let height = mark.dimension("height")
        let stacking = mark.stacking
        func both(_ x: some PlottableBox, _ y: some PlottableBox) -> BarMark {
            BarMark(x: x.plottable, y: y.plottable, width: width, height: height, stacking: stacking)
        }
        func valueAndPoints(_ x: some PlottableBox, _ yStart: CGFloat?, _ yEnd: CGFloat?) -> BarMark {
            BarMark(x: x.plottable, yStart: yStart, yEnd: yEnd, width: width, stacking: stacking)
        }
        func pointsAndValue(_ xStart: CGFloat?, _ xEnd: CGFloat?, _ y: some PlottableBox) -> BarMark {
            BarMark(xStart: xStart, xEnd: xEnd, y: y.plottable, height: height, stacking: stacking)
        }
        func valuesAndValue(_ x: some PlottableEnds, _ y: some PlottableBox) -> BarMark {
            BarMark(xStart: x.start, xEnd: x.end, y: y.plottable, height: height)
        }
        func valueAndValues(_ x: some PlottableBox, _ y: some PlottableEnds) -> BarMark {
            BarMark(x: x.plottable, yStart: y.start, yEnd: y.end, width: width)
        }
        func valuesAndPoints(_ x: some PlottableEnds, _ yStart: CGFloat?, _ yEnd: CGFloat?) -> BarMark {
            BarMark(xStart: x.start, xEnd: x.end, yStart: yStart, yEnd: yEnd)
        }
        func pointsAndValues(_ xStart: CGFloat?, _ xEnd: CGFloat?, _ y: some PlottableEnds) -> BarMark {
            BarMark(xStart: xStart, xEnd: xEnd, yStart: y.start, yEnd: y.end)
        }
        let mark = switch (x, y) {
        case (.value(let x), .value(let y)): both(x, y)
        case (.value(let x), .points(let start, let end)): valueAndPoints(x, start, end)
        case (.points(let start, let end), .value(let y)): pointsAndValue(start, end, y)
        case (.values(let x), .value(let y)): valuesAndValue(x, y)
        case (.value(let x), .values(let y)): valueAndValues(x, y)
        case (.values(let x), .points(let start, let end)): valuesAndPoints(x, start, end)
        case (.points(let start, let end), .values(let y)): pointsAndValues(start, end, y)
        default: throw Self.noPlace("BarMark", "an 'x' or a 'y' with a value")
        }
        self.init(mark)
    }

    fileprivate init(rectangle mark: MarkAttributes) throws {
        let x = try mark.place("x"), y = try mark.place("y")
        let width = mark.dimension("width")
        let height = mark.dimension("height")
        func both(_ x: some PlottableBox, _ y: some PlottableBox) -> RectangleMark {
            RectangleMark(x: x.plottable, y: y.plottable, width: width, height: height)
        }
        func valueAndPoints(_ x: some PlottableBox, _ yStart: CGFloat?, _ yEnd: CGFloat?) -> RectangleMark {
            RectangleMark(x: x.plottable, yStart: yStart, yEnd: yEnd, width: width)
        }
        func pointsAndValue(_ xStart: CGFloat?, _ xEnd: CGFloat?, _ y: some PlottableBox) -> RectangleMark {
            RectangleMark(xStart: xStart, xEnd: xEnd, y: y.plottable, height: height)
        }
        func valuesAndValue(_ x: some PlottableEnds, _ y: some PlottableBox) -> RectangleMark {
            RectangleMark(xStart: x.start, xEnd: x.end, y: y.plottable, height: height)
        }
        func valueAndValues(_ x: some PlottableBox, _ y: some PlottableEnds) -> RectangleMark {
            RectangleMark(x: x.plottable, yStart: y.start, yEnd: y.end, width: width)
        }
        func valuesAndPoints(_ x: some PlottableEnds, _ yStart: CGFloat?, _ yEnd: CGFloat?) -> RectangleMark {
            RectangleMark(xStart: x.start, xEnd: x.end, yStart: yStart, yEnd: yEnd)
        }
        func pointsAndValues(_ xStart: CGFloat?, _ xEnd: CGFloat?, _ y: some PlottableEnds) -> RectangleMark {
            RectangleMark(xStart: xStart, xEnd: xEnd, yStart: y.start, yEnd: y.end)
        }
        func allValues(_ x: some PlottableEnds, _ y: some PlottableEnds) -> RectangleMark {
            RectangleMark(xStart: x.start, xEnd: x.end, yStart: y.start, yEnd: y.end)
        }
        let mark = switch (x, y) {
        case (.value(let x), .value(let y)): both(x, y)
        case (.value(let x), .points(let start, let end)): valueAndPoints(x, start, end)
        case (.points(let start, let end), .value(let y)): pointsAndValue(start, end, y)
        case (.values(let x), .value(let y)): valuesAndValue(x, y)
        case (.value(let x), .values(let y)): valueAndValues(x, y)
        case (.values(let x), .points(let start, let end)): valuesAndPoints(x, start, end)
        case (.points(let start, let end), .values(let y)): pointsAndValues(start, end, y)
        case (.values(let x), .values(let y)): allValues(x, y)
        case (.points(let xStart, let xEnd), .points(let yStart, let yEnd)):
            RectangleMark(xStart: xStart, xEnd: xEnd, yStart: yStart, yEnd: yEnd)
        default: throw Self.noPlace("RectangleMark", "a start and an end")
        }
        self.init(mark)
    }

    fileprivate init(rule mark: MarkAttributes) throws {
        func across(_ xStart: CGFloat?, _ xEnd: CGFloat?, _ y: some PlottableBox) -> RuleMark {
            RuleMark(xStart: xStart, xEnd: xEnd, y: y.plottable)
        }
        func across(_ x: some PlottableEnds, _ y: some PlottableBox) -> RuleMark {
            RuleMark(xStart: x.start, xEnd: x.end, y: y.plottable)
        }
        func across(_ x: some PlottableEnds, _ y: CGFloat?) -> RuleMark {
            RuleMark(xStart: x.start, xEnd: x.end, y: y)
        }
        func up(_ x: some PlottableBox, _ yStart: CGFloat?, _ yEnd: CGFloat?) -> RuleMark {
            RuleMark(x: x.plottable, yStart: yStart, yEnd: yEnd)
        }
        func up(_ x: some PlottableBox, _ y: some PlottableEnds) -> RuleMark {
            RuleMark(x: x.plottable, yStart: y.start, yEnd: y.end)
        }
        func up(_ x: CGFloat?, _ y: some PlottableEnds) -> RuleMark {
            RuleMark(x: x, yStart: y.start, yEnd: y.end)
        }
        let mark = switch (try mark.pointOrPlace("x"), try mark.pointOrPlace("y")) {
        case (.points(let start, let end), .value(let y)): across(start, end, y)
        case (.values(let x), .value(let y)): across(x, y)
        case (.values(let x), .points(nil, nil)): across(x, nil)
        case (.values(let x), .point(let y)): across(x, y)
        case (.value(let x), .points(let start, let end)): up(x, start, end)
        case (.value(let x), .values(let y)): up(x, y)
        case (.points(nil, nil), .values(let y)): up(nil, y)
        case (.point(let x), .values(let y)): up(x, y)
        default: throw Self.noPlace("RuleMark", "one 'x' or one 'y' with a value, or a start and an end")
        }
        self.init(mark)
    }

    fileprivate init(point mark: MarkAttributes) throws {
        func point(_ x: some PlottableBox, _ y: some PlottableBox) -> PointMark { PointMark(x: x.plottable, y: y.plottable) }
        func point(_ x: some PlottableBox, _ y: CGFloat?) -> PointMark { PointMark(x: x.plottable, y: y) }
        func point(_ x: CGFloat?, _ y: some PlottableBox) -> PointMark { PointMark(x: x, y: y.plottable) }
        let x = try mark.pointOrValue("x"), y = try mark.pointOrValue("y")
        let mark = switch (x, y) {
        case (.value(let x), .value(let y)): point(x.box, y.box)
        case (.value(let x), _): point(x.box, y?.points)
        case (_, .value(let y)): point(x?.points, y.box)
        default: throw Self.noPlace("PointMark", "an 'x' or a 'y' with a value")
        }
        self.init(mark)
    }

    fileprivate init(line mark: MarkAttributes) throws {
        func line(_ x: some PlottableBox, _ y: some PlottableBox) -> LineMark { LineMark(x: x.plottable, y: y.plottable) }
        func line(_ x: some PlottableBox, _ y: some PlottableBox, _ series: some PlottableBox) -> LineMark {
            LineMark(x: x.plottable, y: y.plottable, series: series.plottable)
        }
        let x = try mark.value("x"), y = try mark.value("y")
        if let series = try mark.valueIfPresent("series") {
            self.init(line(x.box, y.box, series.box))
        } else {
            self.init(line(x.box, y.box))
        }
    }

    fileprivate init(sector mark: MarkAttributes) throws {
        let innerRadius = mark.dimension("innerRadius")
        let outerRadius = mark.dimension("outerRadius")
        let angularInset = mark.points("angularInset")
        func sector(_ angle: some PlottableBox) -> SectorMark {
            SectorMark(angle: angle.plottable, innerRadius: innerRadius, outerRadius: outerRadius, angularInset: angularInset)
        }
        let angle = try mark.value("angle")
        guard angle.kind == .number || angle.kind == .whole else { throw ChartError("'angle' has to be a number.") }
        self.init(sector(angle.box))
    }

    fileprivate init(area mark: MarkAttributes) throws {
        let stacking = mark.stacking
        func area(_ x: some PlottableBox, _ y: some PlottableBox) -> AreaMark {
            AreaMark(x: x.plottable, y: y.plottable, stacking: stacking)
        }
        func area(_ x: some PlottableBox, _ y: some PlottableBox, _ series: some PlottableBox) -> AreaMark {
            AreaMark(x: x.plottable, y: y.plottable, series: series.plottable, stacking: stacking)
        }
        func area(_ x: some PlottableEnds, _ y: some PlottableBox) -> AreaMark { AreaMark(xStart: x.start, xEnd: x.end, y: y.plottable) }
        func area(_ x: some PlottableEnds, _ y: some PlottableBox, _ series: some PlottableBox) -> AreaMark {
            AreaMark(xStart: x.start, xEnd: x.end, y: y.plottable, series: series.plottable)
        }
        func area(_ x: some PlottableBox, _ y: some PlottableEnds) -> AreaMark { AreaMark(x: x.plottable, yStart: y.start, yEnd: y.end) }
        func area(_ x: some PlottableBox, _ y: some PlottableEnds, _ series: some PlottableBox) -> AreaMark {
            AreaMark(x: x.plottable, yStart: y.start, yEnd: y.end, series: series.plottable)
        }
        let series = try mark.valueIfPresent("series")
        let mark = switch (try mark.place("x"), try mark.place("y"), series?.box) {
        case (.value(let x), .value(let y), nil): area(x, y)
        case (.value(let x), .value(let y), let series?): area(x, y, series)
        case (.values(let x), .value(let y), nil): area(x, y)
        case (.values(let x), .value(let y), let series?): area(x, y, series)
        case (.value(let x), .values(let y), nil): area(x, y)
        case (.value(let x), .values(let y), let series?): area(x, y, series)
        default: throw Self.noPlace("AreaMark", "an 'x' and a 'y' with a value, and for one of them it can be a start and an end")
        }
        self.init(mark)
    }
}
