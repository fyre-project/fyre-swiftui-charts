import Charts
import Combine
import FyreSwiftUI
import SwiftUI

extension FyreElementRegistry {
    func registerSelections() {
        registerSelection("chartXSelection", \.x.selection, labels: ["value", "range"])
        registerSelection("chartYSelection", \.y.selection, labels: ["value", "range"])
        registerSelection("chartAngleSelection", \.angleSelection, labels: ["value"])
    }

    private func registerSelection(_ name: String, _ part: WritableKeyPath<ChartSetup, SelectionOfPage?>, labels: [String]) {
        registerViewModifier(name, isInherited: true, attributeLabels: labels) { arguments in
            let range: FyreAttribute? = labels.contains("range") ? try arguments.valueIfPresent("range") : nil
            let chosen = try range ?? arguments.value("value")
            return SetUpChartOnPage(part: part) { SelectionOfPage(attribute: chosen, isRange: range != nil, page: $0) }
        }
    }

    func registerScrolling() {
        registerViewModifier("chartScrollableAxes", isInherited: true) { ScrollableAxes(axes: try $0.value(at: 0)) }
        registerChartSetup("chartXVisibleDomain", \.x.visibleLength, visibleLength)
        registerChartSetup("chartYVisibleDomain", \.y.visibleLength, visibleLength)
        registerViewModifier("chartScrollPosition", isInherited: true, attributeLabels: ["x", "y"]) { try ScrollPosition($0) }
        registerViewModifier("chartScrollTargetBehavior", isInherited: true) { ScrollTarget(behavior: try $0.scrollTarget()) }
    }
}

/// Notes something for the chart that needs the page around the modifier.
struct SetUpChartOnPage<Part>: ViewModifier {
    let part: WritableKeyPath<ChartSetup, Part?>
    let make: (FyreRenderContext) -> Part
    @Environment(\.fyreContext) private var page

    func body(content: Content) -> some View { content.transformEnvironment(\.chartSetup) { $0[keyPath: part] = make(page) } }
}

// MARK: - Selections

/// `chartXSelection(value: attr(day))` or `chartXSelection(range: attr(days))`
struct SelectionOfPage {
    let attribute: FyreAttribute
    let isRange: Bool
    /// The one around the modifier, whose element has the attribute.
    let page: FyreRenderContext

    @MainActor
    func body<Box: PlottableBox>(content: AnyView, on scale: ChartScale, like _: Box) -> AnyView {
        let text = attribute.text(in: page)
        if isRange {
            let selected = text.flatMap { ClosedRange<Box.Value>(inPage: $0) }
            let binding = Binding { selected } set: { attribute.sendChange(to: $0.map { [$0.lowerBound, $0.upperBound] }, in: page) }
            return scale == .x ? AnyView(content.chartXSelection(range: binding)) : AnyView(content.chartYSelection(range: binding))
        }
        let selected = text.flatMap(Box.Value.init(inPage:))
        let binding = Binding { selected } set: { attribute.sendChange(to: $0, in: page) }
        return switch scale {
        case .x: AnyView(content.chartXSelection(value: binding))
        case .y: AnyView(content.chartYSelection(value: binding))
        default: AnyView(content.chartAngleSelection(value: binding))
        }
    }
}

extension ClosedRange where Bound: PageValue {
    /// `[1, 5]` or `["Monday", "Friday"]`, as in the event.
    fileprivate init?(inPage text: String) {
        let ends = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [Any] ?? []
        guard ends.count == 2, let first = Bound(inPage: "\(ends[0])"), let last = Bound(inPage: "\(ends[1])"), first <= last else { return nil }
        self = first...last
    }
}

// MARK: - Scrolling

private struct ScrollableAxes: ViewModifier {
    let axes: Axis.Set

    func body(content: Content) -> some View { content.chartScrollableAxes(axes) }
}

@MainActor
private func visibleLength(_ arguments: FyreArguments) throws -> Double {
    let length: Double = try arguments.value("length")
    guard length > 0, length.isFinite else { throw ChartError("The length has to be above 0.") }
    return length
}

/// `chartScrollPosition(initialX: 20)`, or `chartScrollPosition(x: attr(day))`, which also tells the page where the user has scrolled to.
private struct ScrollPosition: ViewModifier {
    private enum Position { case initial(any PageValue), attribute(FyreAttribute) }

    private let axis: Axis
    private let position: Position
    @Environment(\.fyreContext) private var page

    init(_ arguments: FyreArguments) throws {
        if let start = try arguments.start("initialX") {
            (axis, position) = (.horizontal, .initial(start))
        } else if let start = try arguments.start("initialY") {
            (axis, position) = (.vertical, .initial(start))
        } else if let attribute = try arguments.valueIfPresent("x", as: FyreAttribute.self) {
            (axis, position) = (.horizontal, .attribute(attribute))
        } else {
            (axis, position) = (.vertical, .attribute(try arguments.value("y")))
        }
    }

    func body(content: Content) -> some View {
        switch position {
        case .initial(let value): starting(content, at: value)
        case .attribute(let attribute): content.transformEnvironment(\.chartSetup) { note(attribute, in: &$0) }
        }
    }

    private func note(_ attribute: FyreAttribute, in setup: inout ChartSetup) {
        let position = ScrollPositionOfPage(attribute: attribute, page: page)
        if axis == .horizontal { setup.x.scrollPosition = position } else { setup.y.scrollPosition = position }
    }

    private func starting(_ content: Content, at value: some PageValue) -> AnyView {
        axis == .horizontal
            ? AnyView(content.chartScrollPosition(initialX: value)) : AnyView(content.chartScrollPosition(initialY: value))
    }
}

struct ScrollPositionOfPage {
    let attribute: FyreAttribute
    /// The one around the modifier, whose element has the attribute.
    let page: FyreRenderContext

    @MainActor
    func body<Box: PlottableBox>(content: AnyView, axis: Axis, like _: Box) -> AnyView {
        guard let position = attribute.text(in: page).flatMap(Box.Value.init(inPage:)) else { return content }
        return AnyView(content.modifier(FollowedPosition(axis: axis, wanted: position, attribute: attribute, page: page)))
    }
}

/// The user scrolls without waiting for the page. It only moves the chart when it writes another value.
private struct FollowedPosition<Value: PageValue>: ViewModifier {
    let axis: Axis
    let wanted: Value
    let attribute: FyreAttribute
    let page: FyreRenderContext
    @State private var position: Value
    /// What the page has written last.
    @State private var asked: Value
    @State private var telling: Task<Void, Never>?

    init(axis: Axis, wanted: Value, attribute: FyreAttribute, page: FyreRenderContext) {
        (self.axis, self.wanted, self.attribute, self.page) = (axis, wanted, attribute, page)
        _position = State(initialValue: wanted)
        _asked = State(initialValue: wanted)
    }

    func body(content: Content) -> some View {
        Group {
            if axis == .horizontal { content.chartScrollPosition(x: shown) } else { content.chartScrollPosition(y: shown) }
        }
        // Not `onChange`: when a page writes several values in one frame, SwiftUI never tells it of the last one.
        .onReceive(Just(wanted)) { new in
            guard new != asked else { return }
            (asked, position) = (new, new)
        }
        .onDisappear { telling?.cancel() }
    }

    /// Where the user has scrolled to. The page hears of it when the chart has stood still for a moment, and not for every frame.
    private var shown: Binding<Value> {
        Binding { position } set: { new in
            position = new
            telling?.cancel()
            telling = Task {
                guard (try? await Task.sleep(for: .milliseconds(100))) != nil else { return }
                attribute.sendChange(to: new, in: page)
            }
        }
    }
}

private struct ScrollTarget: ViewModifier {
    let behavior: ValueAlignedChartScrollTargetBehavior

    func body(content: Content) -> some View { content.chartScrollTargetBehavior(behavior) }
}

private enum Limit: String { case automatic, always, never }
private enum Page: String { case page }

extension FyreArguments {
    /// A text, a number or a date.
    fileprivate func start(_ label: String) throws -> (any PageValue)? {
        if let whole = try? valueIfPresent(label, as: Int.self) { return whole }
        if let number = try? valueIfPresent(label, as: Double.self) { return number }
        if let text = try? valueIfPresent(label, as: String.self) { return text }
        return try valueIfPresent(label, as: Date.self)
    }

    /// `.valueAligned(unit: 10, majorAlignment: .page)`, or for dates `.valueAligned(matching: DateComponents(hour: 0))`
    fileprivate func scrollTarget() throws -> ValueAlignedChartScrollTargetBehavior {
        guard let aligned = callIfPresent(at: 0, named: "valueAligned") else { throw ChartError("The only behavior is .valueAligned(…).") }
        let limit: ValueAlignedLimitBehavior = switch try aligned.valueIfPresent("limitBehavior", as: Limit.self) {
        case .automatic, nil: .automatic
        case .always: .always
        case .never: .never
        }
        if let parts = try aligned.dateComponents("matching") {
            var major: MajorValueAlignment<Date>?
            if let match = aligned.callIfPresent("majorAlignment", named: "matching") {
                major = try match.dateComponents(at: 0).map { .matching($0) }
            } else if try aligned.valueIfPresent("majorAlignment", as: Page.self) != nil {
                major = .page
            }
            return .valueAligned(matching: parts, majorAlignment: major, limitBehavior: limit)
        }
        let unit: Double = try aligned.value("unit")
        guard unit > 0 else { throw ChartError("The unit has to be above 0.") }
        var major: MajorValueAlignment<Double>?
        if let units = aligned.callIfPresent("majorAlignment", named: "unit") {
            let unit: Double = try units.value(at: 0)
            guard unit > 0 else { throw ChartError("The unit has to be above 0.") }
            major = .unit(unit)
        } else if try aligned.valueIfPresent("majorAlignment", as: Page.self) != nil {
            major = .page
        }
        return .valueAligned(unit: unit, majorAlignment: major, limitBehavior: limit)
    }

    private func dateComponents(_ label: String) throws -> DateComponents? {
        try callIfPresent(label, named: "DateComponents")?.dateComponents()
    }

    private func dateComponents(at position: Int) throws -> DateComponents? {
        try callIfPresent(at: position, named: "DateComponents")?.dateComponents()
    }

    private func dateComponents() throws -> DateComponents {
        DateComponents(
            year: try valueIfPresent("year"), month: try valueIfPresent("month"), day: try valueIfPresent("day"), hour: try valueIfPresent("hour"),
            minute: try valueIfPresent("minute"), second: try valueIfPresent("second"), weekday: try valueIfPresent("weekday")
        )
    }
}
