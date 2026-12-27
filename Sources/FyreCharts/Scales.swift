import Charts
import FyreSwiftUI
import SwiftUI

extension FyreElementRegistry {
    func registerScales() {
        registerChartSetup("chartXScale", \.x.scale) { try PositionScale(axis: .horizontal, $0) }
        registerChartSetup("chartYScale", \.y.scale) { try PositionScale(axis: .vertical, $0) }
        registerChartSetup("chartForegroundStyleScale", \.color) { try ForegroundStyleScale($0) }
        registerChartSetup("chartSymbolSizeScale", \.size) { try SymbolSizeScale($0) }
        registerViewModifier("chartLineStyleScale", isInherited: true) { try LineStyleScale($0) }
        registerViewModifier("chartSymbolScale", isInherited: true) { try SymbolScale($0) }
    }
}

/// `chartXScale` or `chartYScale`
struct PositionScale {
    let axis: Axis
    let domain: ScaleValues?
    let type: PageScaleType?
    private let range: (any PositionScaleRange)?

    @MainActor
    init(axis: Axis, _ arguments: FyreArguments) throws {
        self.axis = axis
        domain = try arguments.domain()
        range = try arguments.plotRange()
        type = try arguments.scaleType()
    }

    /// `type` is the one of the scale, or `nil` if the values cannot have it.
    @MainActor
    func body(content: AnyView, type: ScaleType?) -> AnyView {
        func both(_ domain: some ScaleDomain, _ range: some PositionScaleRange) -> AnyView {
            axis == .horizontal
                ? AnyView(content.chartXScale(domain: domain, range: range, type: type))
                : AnyView(content.chartYScale(domain: domain, range: range, type: type))
        }
        func values(_ domain: some ScaleDomain) -> AnyView {
            axis == .horizontal ? AnyView(content.chartXScale(domain: domain, type: type)) : AnyView(content.chartYScale(domain: domain, type: type))
        }
        func points(_ range: some PositionScaleRange) -> AnyView {
            axis == .horizontal ? AnyView(content.chartXScale(range: range, type: type)) : AnyView(content.chartYScale(range: range, type: type))
        }
        return switch (domain?.domain, range) {
        case (let domain?, let range?): both(domain, range)
        case (let domain?, nil): values(domain)
        case (nil, let range?): points(range)
        case (nil, nil) where axis == .horizontal: AnyView(content.chartXScale(type: type))
        case (nil, nil): AnyView(content.chartYScale(type: type))
        }
    }
}

struct ForegroundStyleScale {
    let domain: ScaleValues?
    let type: PageScaleType?
    private let styles: [AnyShapeStyle]?
    private let gradient: Gradient?

    @MainActor
    init(_ arguments: FyreArguments) throws {
        domain = try arguments.domain(allowsDoubles: false)
        gradient = try? arguments.valueIfPresent("range")
        styles = gradient == nil ? try arguments.valueIfPresent("range") : nil
        guard styles?.isEmpty != true else { throw ChartError("The range has no color.") }
        type = try arguments.scaleType()
    }

    @MainActor
    func body(content: AnyView, type: ScaleType?) -> AnyView {
        func values(_ domain: some ScaleDomain) -> AnyView { AnyView(content.chartForegroundStyleScale(domain: domain, type: type)) }
        func scale<Range: ScaleRange>(_ range: Range) -> AnyView where Range.VisualValue: ShapeStyle {
            func both(_ domain: some ScaleDomain) -> AnyView { AnyView(content.chartForegroundStyleScale(domain: domain, range: range, type: type)) }
            return if let domain = domain?.domain { both(domain) } else { AnyView(content.chartForegroundStyleScale(range: range, type: type)) }
        }
        if let gradient { return scale(gradient) }
        if let styles { return scale(styles) }
        return if let domain = domain?.domain { values(domain) } else { AnyView(content.chartForegroundStyleScale(type: type)) }
    }
}

struct SymbolSizeScale {
    let domain: ScaleValues?
    let type: PageScaleType?
    private let range: SizeRange?

    @MainActor
    init(_ arguments: FyreArguments) throws {
        domain = try arguments.domain(allowsDoubles: false)
        range = try arguments.sizeRange()
        type = try arguments.scaleType()
    }

    @MainActor
    func body(content: AnyView, type: ScaleType?) -> AnyView {
        func values(_ domain: some ScaleDomain) -> AnyView { AnyView(content.chartSymbolSizeScale(domain: domain, type: type)) }
        func scale<Range: ScaleRange>(_ range: Range) -> AnyView where Range.VisualValue == CGFloat {
            func both(_ domain: some ScaleDomain) -> AnyView { AnyView(content.chartSymbolSizeScale(domain: domain, range: range, type: type)) }
            return if let domain = domain?.domain { both(domain) } else { AnyView(content.chartSymbolSizeScale(range: range, type: type)) }
        }
        return switch range {
        case .list(let sizes): scale(sizes)
        case .span(let sizes): scale(sizes)
        case nil: if let domain = domain?.domain { values(domain) } else { AnyView(content.chartSymbolSizeScale(type: type)) }
        }
    }
}

private struct LineStyleScale: ViewModifier {
    let domain: ScaleValues?
    let styles: [StrokeStyle]?

    init(_ arguments: FyreArguments) throws {
        domain = try arguments.domain(allowsDoubles: false)
        styles = domain == nil ? try arguments.value("range") : try arguments.valueIfPresent("range")
        guard styles?.isEmpty != true else { throw ChartError("The range has no line style.") }
    }

    func body(content: Content) -> some View {
        if let domain = domain?.domain { AnyView(values(content, domain)) } else { AnyView(content.chartLineStyleScale(range: styles ?? [])) }
    }

    private func values(_ content: Content, _ domain: some ScaleDomain) -> AnyView {
        if let styles { AnyView(content.chartLineStyleScale(domain: domain, range: styles)) } else { AnyView(content.chartLineStyleScale(domain: domain)) }
    }
}

private struct SymbolScale: ViewModifier {
    let domain: ScaleValues?
    let symbols: [any ChartSymbolShape]?

    init(_ arguments: FyreArguments) throws {
        domain = try arguments.domain(allowsDoubles: false)
        let list = arguments.listIfPresent("range")
        var symbols: [any ChartSymbolShape] = []
        while let next = try list?.symbol(at: symbols.count) { symbols.append(next) }
        guard !symbols.isEmpty || domain != nil && list == nil else { throw ChartError("The range has no symbol.") }
        self.symbols = symbols.isEmpty ? nil : symbols
    }

    func body(content: Content) -> some View {
        if let domain = domain?.domain { AnyView(values(content, domain)) } else { AnyView(content.chartSymbolScale(range: symbols ?? [])) }
    }

    private func values(_ content: Content, _ domain: some ScaleDomain) -> AnyView {
        if let symbols { AnyView(content.chartSymbolScale(domain: domain, range: symbols)) } else { AnyView(content.chartSymbolScale(domain: domain)) }
    }
}

// MARK: - Arguments

/// The values that a scale covers: `0...100`, `["Berlin", "Paris"]`, or `.automatic(includesZero: false)`.
struct ScaleValues {
    let domain: any ScaleDomain
    /// The first and the last number, or date in seconds. There are none for texts, and if the chart finds them itself.
    var bounds: ClosedRange<Double>?
    /// The texts, if these are some.
    var texts: [String]?
    /// What an automatic domain says about 0.
    var includesZero: Bool?
}

/// `.linear`, `.log` and so on, with what they do to a number.
struct PageScaleType {
    enum Kind {
        case linear, log, squareRoot, power(Double), symmetricLog(Double), date, category
    }

    let kind: Kind
    let type: ScaleType
}

private enum ScaleTypeName: String { case linear, log, squareRoot, symmetricLog, date, category }

private enum SizeRange {
    case list([CGFloat]), span(ClosedRange<CGFloat>)
}

extension FyreArguments {
    /// Version 26 ends the app if a scale gives something to a text, such as a color, and the text is there twice. Then `allowsDoubles` is false.
    fileprivate func domain(allowsDoubles: Bool = true) throws -> ScaleValues? {
        if let automatic = callIfPresent("domain", named: "automatic") {
            let includesZero: Bool? = try automatic.valueIfPresent("includesZero"), reversed: Bool? = try automatic.valueIfPresent("reversed")
            return ScaleValues(domain: .automatic(includesZero: includesZero, reversed: reversed), includesZero: includesZero)
        }
        if let list = listIfPresent("domain") { return try ScaleValues(try list.plottedList(), allowsDoubles: allowsDoubles) }
        if let range = try? valueIfPresent("domain", as: ClosedRange<Int>.self) {
            return ScaleValues(domain: range, bounds: Double(range.lowerBound)...Double(range.upperBound))
        }
        if let range = try? valueIfPresent("domain", as: ClosedRange<Date>.self) {
            return ScaleValues(
                domain: range, bounds: range.lowerBound.timeIntervalSinceReferenceDate...range.upperBound.timeIntervalSinceReferenceDate
            )
        }
        guard let range = try valueIfPresent("domain", as: ClosedRange<Double>.self) else { return nil }
        guard range.lowerBound >= -1e300, range.upperBound <= 1e300 else { throw ChartError("The domain is too large for a chart.") }
        return ScaleValues(domain: range, bounds: range)
    }

    /// Where the values lie in the plot: `.plotDimension(padding: 20)`, `20...300` or `[20, 300]`, in points.
    fileprivate func plotRange() throws -> (any PositionScaleRange)? {
        if let plot = callIfPresent("range", named: "plotDimension") {
            if let padding: CGFloat = try plot.valueIfPresent("padding") { return .plotDimension(padding: padding) }
            return .plotDimension(startPadding: try plot.valueIfPresent("startPadding") ?? 0, endPadding: try plot.valueIfPresent("endPadding") ?? 0)
        }
        if let points = try? valueIfPresent("range", as: [CGFloat].self) {
            // With any other number, Swift Charts ends the app.
            guard points.count == 2 else { throw ChartError("A range of points has two of them: the first and the last one.") }
            return points
        }
        return try valueIfPresent("range", as: ClosedRange<CGFloat>.self)
    }

    fileprivate func sizeRange() throws -> SizeRange? {
        if let sizes = try? valueIfPresent("range", as: [CGFloat].self), !sizes.isEmpty { return .list(sizes) }
        return try valueIfPresent("range", as: ClosedRange<CGFloat>.self).map { .span($0) }
    }

    fileprivate func scaleType() throws -> PageScaleType? {
        if let power = callIfPresent("type", named: "power") {
            let exponent: Double = try power.value("exponent")
            return PageScaleType(kind: .power(exponent), type: .power(exponent: exponent))
        }
        if let log = callIfPresent("type", named: "symmetricLog"), let slope: Double = try log.valueIfPresent("slopeAtZero") {
            return PageScaleType(kind: .symmetricLog(slope), type: .symmetricLog(slopeAtZero: slope))
        }
        return switch try valueIfPresent("type", as: ScaleTypeName.self) {
        case .linear: PageScaleType(kind: .linear, type: .linear)
        case .log: PageScaleType(kind: .log, type: .log)
        case .squareRoot: PageScaleType(kind: .squareRoot, type: .squareRoot)
        case .symmetricLog: PageScaleType(kind: .symmetricLog(1), type: .symmetricLog)
        case .date: PageScaleType(kind: .date, type: .date)
        case .category: PageScaleType(kind: .category, type: .category)
        case nil: nil
        }
    }
}

extension ScaleValues {
    init(_ list: PlottedList, allowsDoubles: Bool) throws {
        // Swift Charts ends the app if numbers or dates are more or less than two: they are the ends of a range.
        func ends(_ values: [Double]) throws -> ClosedRange<Double> {
            guard values.count == 2 else { throw ChartError("A domain of numbers or dates has two values: the first and the last one.") }
            return min(values[0], values[1])...max(values[0], values[1])
        }
        switch list {
        case .texts(let names):
            var known: Set<String> = []
            if !allowsDoubles, let double = names.first(where: { !known.insert($0).inserted }) {
                throw ChartError("'\(double)' is in the domain twice.")
            }
            self.init(domain: names, texts: names)
        case .wholes(let numbers): self.init(domain: numbers, bounds: try ends(numbers.map(Double.init)))
        case .numbers(let numbers): self.init(domain: numbers, bounds: try ends(numbers))
        case .dates(let dates): self.init(domain: dates, bounds: try ends(dates.map(\.timeIntervalSinceReferenceDate)))
        }
    }
}
