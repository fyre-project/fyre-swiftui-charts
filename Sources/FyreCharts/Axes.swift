import Charts
import FyreSwiftUI
import SwiftUI

extension FyreElementRegistry {
    func registerAxes() {
        registerAxis("chartXAxis", \.x.marks)
        registerAxis("chartYAxis", \.y.marks)
        registerContent("AxisMarks") { node, page in
            try axisMarks(node, page, page.content(of: node, as: AnyAxisMark.self).map(\.content))
        }
        registerContent("AxisGridLine") { node, page in
            AnyAxisMark(AxisGridLine(centered: node.flag("centered", in: page), stroke: node.stroke(in: page)))
        }
        registerContent("AxisTick") { node, page in axisTick(node, page) }
        registerContent("AxisValueLabel") { node, page in try axisValueLabel(node, page) }

        registerContentModifier("compositingLayer") { _ in
            { (axis: AxisPart) in AxisPart(content: AnyAxisContent(axis.content.compositingLayer()), step: axis.step) }
        }
        registerContentModifier("foregroundStyle") { arguments in
            let style: AnyShapeStyle = try arguments.value(at: 0)
            return { (mark: AnyAxisMark) in AnyAxisMark(mark.foregroundStyle(style)) }
        }
        registerContentModifier("font") { arguments in
            let font: Font? = try arguments.valueIfPresent(at: 0)
            return { (mark: AnyAxisMark) in AnyAxisMark(mark.font(font)) }
        }
        registerContentModifier("offset") { arguments in
            if let size: CGSize = try arguments.valueIfPresent(at: 0) {
                return { (mark: AnyAxisMark) in AnyAxisMark(mark.offset(size)) }
            }
            let x: CGFloat = try arguments.valueIfPresent("x") ?? 0, y: CGFloat = try arguments.valueIfPresent("y") ?? 0
            return { (mark: AnyAxisMark) in AnyAxisMark(mark.offset(x: x, y: y)) }
        }
    }
}

extension FyreElementRegistry {
    private func registerAxis(_ name: String, _ part: WritableKeyPath<ChartSetup, AxisContentOfPage?>) {
        registerViewModifier(name, isInherited: true) { arguments in
            let source = try axis(arguments)
            return SetUpChartOnPage(part: part) { AxisContentOfPage(source: source, page: $0) }
        }
    }
}

/// An `<AxisMarks>`.
struct AxisPart {
    let content: AnyAxisContent
    /// What lies between two values, as a number or in seconds, if the page says that.
    let step: Double?
}

/// `.hidden`, or the parts of the axis in a template.
@MainActor
private func axis(_ arguments: FyreArguments) throws -> AxisContentOfPage.Source {
    if let template: FyreTemplate = try arguments.valueIfPresent("content") { return .template(template) }
    return .visibility(try arguments.value(at: 0))
}

/// What a page says about an axis: `.hidden`, or its parts in a template.
struct AxisContentOfPage {
    enum Source {
        case visibility(Visibility), template(FyreTemplate)
    }

    let source: Source
    /// The one around the modifier, whose element has the template.
    let page: FyreRenderContext

    @MainActor
    func parts() -> [AxisPart] {
        if case .template(let template) = source { (template.content(in: page) as [FyreContent<AxisPart>]).map(\.content) } else { [] }
    }

    @MainActor
    func body(content: AnyView, axis: Axis, _ parts: [AxisPart]) -> AnyView {
        switch (source, axis) {
        case (.visibility(let visibility), .horizontal): AnyView(content.chartXAxis(visibility))
        case (.visibility(let visibility), .vertical): AnyView(content.chartYAxis(visibility))
        case (.template, .horizontal): AnyView(content.chartXAxis { all(parts) })
        case (.template, .vertical): AnyView(content.chartYAxis { all(parts) })
        }
    }
}

/// All parts of an axis in one.
private func all(_ parts: [AxisPart]) -> AnyAxisContent {
    // Swift Charts has no `ForEach` for them.
    func both(_ first: AnyAxisContent, _ second: AxisPart) -> AnyAxisContent {
        @AxisContentBuilder var both: some AxisContent {
            first
            second.content
        }
        return AnyAxisContent(both)
    }
    @AxisContentBuilder var nothing: some AxisContent {}
    guard let first = parts.first else { return AnyAxisContent(nothing) }
    return parts.dropFirst().reduce(first.content, both)
}

/// `<AxisMarks>` with what each value gets, or without anything inside for a grid line, a tick and a label.
@MainActor
private func axisMarks(_ node: FyreNode, _ page: FyreRenderContext, _ marks: [AnyAxisMark]) throws -> AxisPart {
    let values = try AxisValues(of: node, in: page)
    let step: Double? = if case .marks(_, let step) = values { step } else { nil }
    return AxisPart(content: try axisContent(node, page, values, marks), step: step)
}

@MainActor
private func axisContent(
    _ node: FyreNode, _ page: FyreRenderContext, _ values: AxisValues, _ marks: [AnyAxisMark]
) throws -> AnyAxisContent {
    let preset = (node.word("preset", in: page) as Preset?)?.value ?? .automatic
    let position = (node.word("position", in: page) as Position?)?.value ?? .automatic
    let format = try ChartFormat(of: node, in: page), stroke = node.stroke(in: page)

    func content<Value: PageValue>(_ values: [Value]) -> AnyAxisContent {
        AnyAxisContent(AxisMarks(preset: preset, position: position, values: values) { all(marks) })
    }
    func plain<Value: PageValue>(_ values: [Value]) -> AnyAxisContent {
        AnyAxisContent(AxisMarks(preset: preset, position: position, values: values, stroke: stroke))
    }
    func formatted<Format: FormatStyle>(_ format: Format, _ values: [Format.FormatInput]) -> AnyAxisContent
    where Format.FormatInput: Plottable, Format.FormatOutput == String {
        AnyAxisContent(AxisMarks(format: format, preset: preset, position: position, values: values, stroke: stroke))
    }
    func formatted<Format: FormatStyle>(_ format: Format, _ values: AxisMarkValues) -> AnyAxisContent
    where Format.FormatInput: Plottable, Format.FormatOutput == String {
        AnyAxisContent(AxisMarks(format: format, preset: preset, position: position, values: values, stroke: stroke))
    }

    if !marks.isEmpty {
        return switch values {
        case .marks(let values, _): AnyAxisContent(AxisMarks(preset: preset, position: position, values: values) { all(marks) })
        case .list(.texts(let texts)): content(texts)
        case .list(.wholes(let numbers)): content(numbers)
        case .list(.numbers(let numbers)): content(numbers)
        case .list(.dates(let dates)): content(dates)
        }
    }
    return switch (values, format) {
    case (.list(.wholes(let numbers)), .number(let format)): formatted(format, numbers.map(Double.init))
    case (.list(.wholes(let numbers)), .percent(let format)): formatted(format, numbers.map(Double.init))
    case (.list(.wholes(let numbers)), .currency(let format)): formatted(format, numbers.map(Double.init))
    case (.list(.wholes(let numbers)), nil): plain(numbers)
    case (.marks(let values, _), nil): AnyAxisContent(AxisMarks(preset: preset, position: position, values: values, stroke: stroke))
    case (.marks(let values, _), .number(let format)): formatted(format, values)
    case (.marks(let values, _), .percent(let format)): formatted(format, values)
    case (.marks(let values, _), .currency(let format)): formatted(format, values)
    case (.marks(let values, _), .date(let format)): formatted(format, values)
    case (.list(.numbers(let numbers)), .number(let format)): formatted(format, numbers)
    case (.list(.numbers(let numbers)), .percent(let format)): formatted(format, numbers)
    case (.list(.numbers(let numbers)), .currency(let format)): formatted(format, numbers)
    case (.list(.dates(let dates)), .date(let format)): formatted(format, dates)
    case (.list(.texts(let texts)), nil): plain(texts)
    case (.list(.numbers(let numbers)), nil): plain(numbers)
    case (.list(.dates(let dates)), nil): plain(dates)
    case (.list, _): throw ChartError("The 'format' is for another type than the 'values'.")
    }
}

/// All marks in one.
private func all(_ marks: [AnyAxisMark]) -> AnyAxisMark {
    // Swift Charts has no `ForEach` for them.
    func both(_ first: some AxisMark, _ second: some AxisMark) -> AnyAxisMark {
        @AxisMarkBuilder var both: some AxisMark {
            first
            second
        }
        return AnyAxisMark(both)
    }
    @AxisMarkBuilder var nothing: some AxisMark {}
    guard let first = marks.first else { return AnyAxisMark(nothing) }
    return marks.dropFirst().reduce(first, both)
}

@MainActor
private func axisTick(_ node: FyreNode, _ page: FyreRenderContext) -> AnyAxisMark {
    let centered = node.flag("centered", in: page), stroke = node.stroke(in: page)
    let forms = "a number of points, \"automatic\", \"label\" or \"longestLabel\""
    let length = node.attributeValue(for: "length", expected: forms, session: page.session) { text -> TickLength? in
        TickLength.Label(rawValue: text).map { .label($0) } ?? Double(inPage: text).map { .points($0) }
    }
    let more = node.points("length:extendPastBy", in: page) ?? 0
    return switch length {
    case .points(let length): AnyAxisMark(AxisTick(centered: centered, length: length, stroke: stroke))
    case .label(.label): AnyAxisMark(AxisTick(centered: centered, length: .label(extendPastBy: more), stroke: stroke))
    case .label(.longestLabel): AnyAxisMark(AxisTick(centered: centered, length: .longestLabel(extendPastBy: more), stroke: stroke))
    case .label(.automatic), nil: AnyAxisMark(AxisTick(centered: centered, length: .automatic, stroke: stroke))
    }
}

@MainActor
private func axisValueLabel(_ node: FyreNode, _ page: FyreRenderContext) throws -> AnyAxisMark {
    let centered = node.flag("centered", in: page), anchor = node.point("anchor", in: page)
    let alignment = node.alignment("multiLabelAlignment", in: page), collisions = collisionResolution(node, page)
    let offsetsMarks = node.flag("offsetsMarks", in: page), orientation = (node.word("orientation", in: page) as Orientation?)?.value ?? .automatic
    let horizontal = node.points("horizontalSpacing", in: page), vertical = node.points("verticalSpacing", in: page)

    func formatted<Format: FormatStyle>(_ format: Format) -> AnyAxisMark where Format.FormatInput: Plottable, Format.FormatOutput == String {
        AnyAxisMark(AxisValueLabel(
            format: format, centered: centered, anchor: anchor, multiLabelAlignment: alignment, collisionResolution: collisions,
            offsetsMarks: offsetsMarks, orientation: orientation, horizontalSpacing: horizontal, verticalSpacing: vertical
        ))
    }

    if node.hasViews {
        return AnyAxisMark(AxisValueLabel(
            centered: centered, anchor: anchor, multiLabelAlignment: alignment, collisionResolution: collisions,
            offsetsMarks: offsetsMarks, orientation: orientation, horizontalSpacing: horizontal, verticalSpacing: vertical
        ) { node.childrenViews().inChart(of: page, showing: node.children) })
    }
    return switch try ChartFormat(of: node, in: page) {
    case .number(let format): formatted(format)
    case .percent(let format): formatted(format)
    case .currency(let format): formatted(format)
    case .date(let format): formatted(format)
    case nil:
        AnyAxisMark(AxisValueLabel(
            centered: centered, anchor: anchor, multiLabelAlignment: alignment, collisionResolution: collisions,
            offsetsMarks: offsetsMarks, orientation: orientation, horizontalSpacing: horizontal, verticalSpacing: vertical
        ))
    }
}

/// `collisionResolution="greedy" collisionResolution:priority="2"`
@MainActor
private func collisionResolution(_ node: FyreNode, _ page: FyreRenderContext) -> AxisValueLabelCollisionResolution {
    switch node.word("collisionResolution", in: page) as Collision? {
    case .automatic, nil: .automatic
    case .truncate: .truncate
    case .disabled: .disabled
    case .greedy: .greedy(
        priority: node.finiteDouble(for: "collisionResolution:priority", session: page.session) ?? 0,
        minimumSpacing: node.points("collisionResolution:minimumSpacing", in: page)
    )
    }
}

extension FyreNode {
    /// Whether there is anything to see inside, apart from what is in a template.
    fileprivate var hasViews: Bool {
        nonTemplateChildren().contains { $0.kind == .element || $0.kind == .text && !$0.textValue.allSatisfy(\.isWhitespace) }
    }
}

// MARK: - Types

/// The values that get a mark: `values="automatic" desiredCount="5"`, `values="stride" stride="month"`, or a list such as `values="0,50,100"`.
private enum AxisValues {
    /// `step` is what lies between two of them, as a number or in seconds.
    case marks(AxisMarkValues, step: Double?), list(PlottedList)

    @MainActor
    init(of node: FyreNode, in page: FyreRenderContext) throws {
        let lower = node.flag("roundLowerBound", in: page), upper = node.flag("roundUpperBound", in: page)
        switch node.attributeValue(for: "values")?.trimmingCharacters(in: .whitespaces) {
        case nil, "", "automatic":
            let count = node.count("desiredCount", in: 0...Int(AxisSetup.maxValues), page)
            if let stride = node.finiteDouble(for: "minimumStride", session: page.session) {
                self = .marks(.automatic(minimumStride: stride, desiredCount: count, roundLowerBound: lower, roundUpperBound: upper), step: nil)
            } else {
                self = .marks(.automatic(desiredCount: count, roundLowerBound: lower, roundUpperBound: upper), step: nil)
            }
        case "stride":
            if let text = node.attributeValue(for: "stride"), let step = Double(inPage: text) {
                guard step > 0 else { throw ChartError("A stride has to be above 0.") }
                self = .marks(.stride(by: step, roundLowerBound: lower, roundUpperBound: upper), step: step)
            } else {
                guard let step: Step = node.word("stride", in: page) else { throw ChartError("'stride' has to be a number, or a part of a date.") }
                let count = node.count("count", in: 1...100_000, page) ?? 1
                self = .marks(.stride(by: step.unit, count: count, roundLowerBound: lower, roundUpperBound: upper), step: step.seconds * Double(count))
            }
        case let text?:
            self = .list(try PlottedList(inPage: text))
        }
    }

    /// Swift Charts ends the app if a stride goes by another part of a date.
    private enum Step: String, CaseIterable {
        case year, month, weekOfYear, day, hour, minute, second

        var unit: Calendar.Component {
            switch self {
            case .year: .year
            case .month: .month
            case .weekOfYear: .weekOfYear
            case .day: .day
            case .hour: .hour
            case .minute: .minute
            case .second: .second
            }
        }

        var seconds: Double {
            switch self {
            case .year: 31_536_000
            case .month: 2_592_000
            case .weekOfYear: 604_800
            case .day: 86_400
            case .hour: 3600
            case .minute: 60
            case .second: 1
            }
        }
    }
}

private enum TickLength {
    enum Label: String { case automatic, label, longestLabel }

    case points(CGFloat), label(Label)
}

private enum Collision: String, CaseIterable { case automatic, greedy, truncate, disabled }

private enum Preset: String, CaseIterable {
    case automatic, extended, aligned, inset

    var value: AxisMarkPreset {
        switch self {
        case .automatic: .automatic
        case .extended: .extended
        case .aligned: .aligned
        case .inset: .inset
        }
    }
}

private enum Position: String, CaseIterable {
    case automatic, leading, trailing, top, bottom

    var value: AxisMarkPosition {
        switch self {
        case .automatic: .automatic
        case .leading: .leading
        case .trailing: .trailing
        case .top: .top
        case .bottom: .bottom
        }
    }
}

private enum Orientation: String, CaseIterable {
    case automatic, horizontal, vertical, verticalReversed

    var value: AxisValueLabelOrientation {
        switch self {
        case .automatic: .automatic
        case .horizontal: .horizontal
        case .vertical: .vertical
        case .verticalReversed: .verticalReversed
        }
    }
}
