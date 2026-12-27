import Charts
import FyreSwiftUI
import SwiftUI

extension FyreElementRegistry {
    func registerMarkModifiers() {
        registerLooks()
        registerPlaces()
        registerScaledStyles()
        registerAccessibility()
    }

    // MARK: - Looks

    private func registerLooks() {
        registerContentModifier("alignsMarkStylesWithPlotArea") { arguments in
            let aligns: Bool = try arguments.valueIfPresent(at: 0) ?? true
            return { (mark: Mark) in mark.with { $0.alignsMarkStylesWithPlotArea(aligns) } }
        }
        registerContentModifier("blur") { arguments in
            let radius: CGFloat = try arguments.value("radius")
            return { (mark: Mark) in mark.with { $0.blur(radius: radius) } }
        }
        registerContentModifier("clipShape") { arguments in
            let shape: AnyShape = try arguments.value(at: 0), style: FillStyle = try arguments.valueIfPresent("style") ?? FillStyle()
            return { (mark: Mark) in mark.with { $0.clipShape(shape, style: style) } }
        }
        registerContentModifier("compositingLayer") { _ in { (mark: Mark) in mark.with { $0.compositingLayer() } } }
        registerContentModifier("cornerRadius") { arguments in
            let radius: CGFloat = try arguments.value(at: 0), style: RoundedCornerStyle = try arguments.valueIfPresent("style") ?? .continuous
            return { (mark: Mark) in mark.with { $0.cornerRadius(radius, style: style) } }
        }
        registerContentModifier("interpolationMethod") { arguments in
            let method = try arguments.interpolationMethod()
            return { (mark: Mark) in mark.with { $0.interpolationMethod(method) } }
        }
        registerContentModifier("mask") { arguments in
            let template: FyreTemplate = try arguments.value("content")
            return { (mark: Mark) in
                let marks: [FyreContent<Mark>] = template.content(in: mark.page)
                return mark.with { $0.mask { ForEach(marks) { $0.content.content } } }
            }
        }
        registerContentModifier("opacity") { arguments in
            let opacity: Double = try arguments.value(at: 0)
            return { (mark: Mark) in mark.with { $0.opacity(opacity) } }
        }
        registerContentModifier("shadow") { arguments in
            let color: Color = try arguments.valueIfPresent("color") ?? Color(.sRGBLinear, white: 0, opacity: 0.33)
            let radius: CGFloat = try arguments.value("radius")
            let x: CGFloat = try arguments.valueIfPresent("x") ?? 0, y: CGFloat = try arguments.valueIfPresent("y") ?? 0
            return { (mark: Mark) in mark.with { $0.shadow(color: color, radius: radius, x: x, y: y) } }
        }
        registerContentModifier("annotation") { arguments in
            let position = try arguments.annotationPosition(), alignment: Alignment = try arguments.valueIfPresent("alignment") ?? .center
            let spacing: CGFloat? = try arguments.valueIfPresent("spacing"), overflow = try arguments.overflowResolution()
            let views: FyreTemplate = try arguments.value("content")
            return { (mark: Mark) in
                mark.with { content -> AnyChartContent in
                    if let overflow {
                        return AnyChartContent(content.annotation(
                            position: position, alignment: alignment, spacing: spacing, overflowResolution: overflow
                        ) { views.inChart(of: mark.page) })
                    }
                    return AnyChartContent(content.annotation(position: position, alignment: alignment, spacing: spacing) { views.inChart(of: mark.page) })
                }
            }
        }
    }

    // MARK: - Places

    private func registerPlaces() {
        registerContentModifier("offset") { arguments in
            if let size: CGSize = try arguments.valueIfPresent(at: 0) { return { (mark: Mark) in mark.with { $0.offset(size) } } }
            let x: CGFloat = try arguments.valueIfPresent("x") ?? 0, y: CGFloat = try arguments.valueIfPresent("y") ?? 0
            let xStart: CGFloat = try arguments.valueIfPresent("xStart") ?? x, xEnd: CGFloat = try arguments.valueIfPresent("xEnd") ?? x
            let yStart: CGFloat = try arguments.valueIfPresent("yStart") ?? y, yEnd: CGFloat = try arguments.valueIfPresent("yEnd") ?? y
            return { (mark: Mark) in mark.with { $0.offset(xStart: xStart, xEnd: xEnd, yStart: yStart, yEnd: yEnd) } }
        }
        registerContentModifier("position") { arguments in
            guard let value = try arguments.chartValue("by") else { throw ChartError("'position' needs a value: by: .value(…).") }
            let axis: Axis? = try arguments.valueIfPresent("axis"), span = try arguments.dimension("span") ?? .automatic
            func position(_ mark: AnyChartContent, _ value: some PlottableBox) -> AnyChartContent {
                AnyChartContent(mark.position(by: value.plottable, axis: axis, span: span))
            }
            return { (mark: Mark) in mark.with { position($0, value.box) } }
        }
        registerContentModifier("zIndex") { arguments in
            let index: Double = try arguments.value(at: 0)
            return { (mark: Mark) in mark.with { $0.zIndex(index) } }
        }
    }

    // MARK: - Styles That a Scale Can Choose

    private func registerScaledStyles() {
        registerContentModifier("foregroundStyle") { arguments in
            func by(_ mark: AnyChartContent, _ value: some PlottableBox) -> AnyChartContent {
                AnyChartContent(mark.foregroundStyle(by: value.plottable))
            }
            if let value = try arguments.chartValue("by") { return { (mark: Mark) in mark.with(value, for: .color) { by($0, value.box) } } }
            let style: AnyShapeStyle = try arguments.value(at: 0)
            return { (mark: Mark) in mark.with { $0.foregroundStyle(style) } }
        }
        registerContentModifier("lineStyle") { arguments in
            func by(_ mark: AnyChartContent, _ value: some PlottableBox) -> AnyChartContent {
                AnyChartContent(mark.lineStyle(by: value.plottable))
            }
            if let value = try arguments.chartValue("by") { return { (mark: Mark) in mark.with { by($0, value.box) } } }
            let style: StrokeStyle = try arguments.value(at: 0)
            return { (mark: Mark) in mark.with { $0.lineStyle(style) } }
        }
        registerContentModifier("symbol") { arguments in
            func by(_ mark: AnyChartContent, _ value: some PlottableBox) -> AnyChartContent {
                AnyChartContent(mark.symbol(by: value.plottable))
            }
            if let value = try arguments.chartValue("by") { return { (mark: Mark) in mark.with { by($0, value.box) } } }
            if let views: FyreTemplate = try arguments.valueIfPresent("symbol") {
                return { (mark: Mark) in mark.with { $0.symbol { views.inChart(of: mark.page) } } }
            }
            // Not as an `AnyChartSymbolShape`: a line only gets hollow symbols from the shapes that Swift Charts knows.
            func symbol(_ mark: AnyChartContent, _ shape: some ChartSymbolShape) -> AnyChartContent { AnyChartContent(mark.symbol(shape)) }
            guard let shape = try arguments.symbol(at: 0) else { throw ChartError("'symbol' needs a shape, such as .circle.") }
            return { (mark: Mark) in mark.with { symbol($0, shape) } }
        }
        registerContentModifier("symbolSize") { arguments in
            func by(_ mark: AnyChartContent, _ value: some PlottableBox) -> AnyChartContent {
                AnyChartContent(mark.symbolSize(by: value.plottable))
            }
            if let value = try arguments.chartValue("by") { return { (mark: Mark) in mark.with(value, for: .size) { by($0, value.box) } } }
            // A number is an area.
            if let area = try? arguments.valueIfPresent(at: 0, as: CGFloat.self) { return { (mark: Mark) in mark.with { $0.symbolSize(area) } } }
            let size: CGSize = try arguments.value(at: 0)
            return { (mark: Mark) in mark.with { $0.symbolSize(size) } }
        }
    }

    // MARK: - Accessibility

    private func registerAccessibility() {
        registerContentModifier("accessibilityHidden") { arguments in
            let isHidden: Bool = try arguments.value(at: 0)
            return { (mark: Mark) in mark.with { $0.accessibilityHidden(isHidden) } }
        }
        registerContentModifier("accessibilityIdentifier") { arguments in
            let identifier: String = try arguments.value(at: 0)
            return { (mark: Mark) in mark.with { $0.accessibilityIdentifier(identifier) } }
        }
        registerContentModifier("accessibilityLabel") { arguments in
            let label: Text = try arguments.value(at: 0)
            return { (mark: Mark) in mark.with { $0.accessibilityLabel(label) } }
        }
        registerContentModifier("accessibilityValue") { arguments in
            let value: Text = try arguments.value(at: 0)
            return { (mark: Mark) in mark.with { $0.accessibilityValue(value) } }
        }
    }
}

// MARK: - Arguments

extension FyreArguments {
    /// `.circle`, or only its line: `.circle.strokeBorder(lineWidth: 2)`. `nil` if there is nothing at this position.
    func symbol(at position: Int) throws -> (any ChartSymbolShape)? {
        for symbol in Symbol.allCases {
            guard let border = callIfPresent(at: position, named: "\(symbol.rawValue).strokeBorder") else { continue }
            return symbol.shape.strokeBorder(lineWidth: try border.valueIfPresent("lineWidth") ?? 1)
        }
        return try valueIfPresent(at: position, as: Symbol.self)?.shape
    }

    /// `.automatic`, a number of points, `.fixed(20)`, `.ratio(0.5)` or `.inset(4)`
    func dimension(_ label: String) throws -> MarkDimension? {
        if let ratio = callIfPresent(label, named: "ratio") { return .ratio(try ratio.value(at: 0)) }
        if let inset = callIfPresent(label, named: "inset") { return .inset(try inset.value(at: 0)) }
        if let fixed = callIfPresent(label, named: "fixed") { return .fixed(try fixed.value(at: 0)) }
        if callIfPresent(label, named: "automatic") != nil { return .automatic }
        return try valueIfPresent(label, as: CGFloat.self).map { .fixed($0) }
    }

    fileprivate func interpolationMethod() throws -> InterpolationMethod {
        if let cardinal = callIfPresent(at: 0, named: "cardinal") { return .cardinal(tension: try cardinal.valueIfPresent("tension") ?? 0) }
        if let catmullRom = callIfPresent(at: 0, named: "catmullRom") { return .catmullRom(alpha: try catmullRom.valueIfPresent("alpha") ?? 0.5) }
        return switch try value(at: 0, as: Interpolation.self) {
        case .linear: .linear
        case .monotone: .monotone
        case .stepStart: .stepStart
        case .stepCenter: .stepCenter
        case .stepEnd: .stepEnd
        }
    }

    func annotationPosition() throws -> AnnotationPosition {
        switch try valueIfPresent("position", as: Position.self) {
        case .automatic, nil: .automatic
        case .overlay: .overlay
        case .top: .top
        case .bottom: .bottom
        case .leading: .leading
        case .trailing: .trailing
        case .topLeading: .topLeading
        case .topTrailing: .topTrailing
        case .bottomLeading: .bottomLeading
        case .bottomTrailing: .bottomTrailing
        }
    }

    /// `.automatic`, or `.init(x: .fit(to: .chart), y: .disabled)`
    fileprivate func overflowResolution() throws -> AnnotationOverflowResolution? {
        let label = "overflowResolution"
        if callIfPresent(label, named: "automatic") != nil { return .automatic }
        if let both = callIfPresent(label, named: "init") ?? callIfPresent(label, named: "AnnotationOverflowResolution") {
            return .init(x: try both.overflowStrategy("x"), y: try both.overflowStrategy("y"))
        }
        return nil
    }

    private func overflowStrategy(_ axis: String) throws -> AnnotationOverflowResolution.Strategy {
        if let fit = callIfPresent(axis, named: "fit") {
            return switch try fit.valueIfPresent("to", as: Boundary.self) {
            case .automatic: .fit(to: .automatic)
            case .plot: .fit(to: .plot)
            case .chart: .fit(to: .chart)
            case nil: .fit
            }
        }
        return switch try valueIfPresent(axis, as: Overflow.self) {
        case .automatic, nil: .automatic
        case .padScale: .padScale
        case .disabled: .disabled
        }
    }
}

enum Symbol: String, CaseIterable {
    case circle, square, triangle, diamond, pentagon, plus, cross, asterisk

    var shape: BasicChartSymbolShape {
        switch self {
        case .circle: .circle
        case .square: .square
        case .triangle: .triangle
        case .diamond: .diamond
        case .pentagon: .pentagon
        case .plus: .plus
        case .cross: .cross
        case .asterisk: .asterisk
        }
    }
}

private enum Interpolation: String { case linear, monotone, stepStart, stepCenter, stepEnd }
private enum Position: String {
    case automatic, overlay, top, bottom, leading, trailing, topLeading, topTrailing, bottomLeading, bottomTrailing
}
private enum Overflow: String { case automatic, padScale, disabled }
private enum Boundary: String { case automatic, plot, chart }
