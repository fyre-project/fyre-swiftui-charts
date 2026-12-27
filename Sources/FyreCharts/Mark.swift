import Charts
import FyreBridge
import FyreSwiftUI
import SwiftUI

/// A mark of a chart, with what the chart itself has to know about it.
struct Mark {
    /// The page, with the element of this mark.
    let page: FyreRenderContext
    private(set) var content: AnyChartContent
    /// What the scales have to show because of it. A `<Plot>` has the values of all marks inside.
    private(set) var values: [ChartScale: [ChartValue]]
    /// The axes on which it goes from 0 to its value, as a bar does.
    let axesFromZero: Set<ChartScale>

    init(_ content: some ChartContent, values: [ChartScale: [ChartValue]] = [:], axesFromZero: Set<ChartScale> = [], page: FyreRenderContext) {
        self.content = AnyChartContent(content)
        (self.values, self.axesFromZero, self.page) = (values, axesFromZero, page)
    }

    /// All `marks` in one.
    init(_ marks: [FyreContent<Mark>], page: FyreRenderContext) {
        self.init(
            Plot { ForEach(marks) { $0.content.content } },
            values: marks.reduce(into: [:]) { $0.merge($1.content.values, uniquingKeysWith: +) },
            axesFromZero: marks.reduce(into: []) { $0.formUnion($1.content.axesFromZero) }, page: page
        )
    }

    func with(_ change: (AnyChartContent) -> some ChartContent) -> Mark {
        var mark = self
        mark.content = AnyChartContent(change(content))
        return mark
    }

    /// The same for a modifier that gives a scale one more value.
    func with(_ value: ChartValue, for scale: ChartScale, _ change: (AnyChartContent) -> some ChartContent) -> Mark {
        var mark = with(change)
        mark.values[scale, default: []].append(value)
        return mark
    }
}

/// A scale of a chart: one axis, the colors, or the sizes of the symbols.
enum ChartScale {
    case x, y, angle, color, size
}

// MARK: - Views in a Chart

// Swift Charts of version 26 builds a view in a chart once without anything from around the chart, to find out how large it is. A label of an axis never
// gets more. So the views bring their page along. Swift Charts also asks for the size only once, until the `body` around it gives it another view. So on
// version 26, that `body` follows the elements in the view, too, and the view has their state as a value.
//
// One thing gets lost there: if only a stylesheet changes how large such a view is, and neither an attribute nor a text, version 26 does not measure it again.

extension View {
    /// This view for a part of a chart. Call it in the `body` that makes the chart. `page` is the one around the modifier or the element, and `elements` are
    /// those in the view.
    @MainActor
    func inChart(of page: FyreRenderContext, showing elements: @autoclosure () -> [FyreNode]) -> some View {
        var state: [ElementInChart] = []
        if #unavailable(iOS 27.0, macOS 27.0, tvOS 27.0, watchOS 27.0, visionOS 27.0) { state = ElementInChart.all(elements()) }
        return environment(\.elementsInChart, state)
            .environment(page.node)
            .environment(page.session)
            .environment(page.session?.engine)
            .environment(\.fyreContext, page)
    }
}

extension FyreTemplate {
    /// The content in the template, which is no view.
    @MainActor
    func content<Content>(in page: FyreRenderContext) -> [FyreContent<Content>] {
        guard let node = page.node else { return [] }
        if !node.hasTemplate(name) {
            page.report("There is no element with template=\"\(name)\" in <\(node.tagName)>.", hint: "Write one, or leave out the modifier that names it.")
        }
        return page.content(of: node, in: name)
    }

    /// The elements in the template, for a part of a chart.
    @MainActor
    func inChart(of page: FyreRenderContext) -> some View { inChart(of: page, showing: page.node?.childNodes(in: name) ?? []) }
}

/// Whatever can change the size of an element.
private struct ElementInChart: Equatable {
    let id: FyreNodeID
    let text: String
    let attributes: [String: String]
    let control: FyreControlState

    /// These elements and those inside.
    @MainActor
    static func all(_ elements: [FyreNode]) -> [Self] {
        var all: [Self] = [], rest = elements
        while let node = rest.popLast() {
            all.append(Self(id: node.id, text: node.textValue, attributes: node.attributes, control: node.controlState))
            rest += node.children
        }
        return all
    }
}

extension EnvironmentValues {
    /// No view reads it. With another value, the view is another one for Swift Charts of version 26.
    @Entry fileprivate var elementsInChart: [ElementInChart] = []
}
