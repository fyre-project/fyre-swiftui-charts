import Charts
import FyreSwiftUI
import SwiftUI

extension FyreElementRegistry {
    /// Lets the pages of your app show charts.
    ///
    /// ```swift
    /// let registry = FyreElementRegistry.standard()
    /// registry.registerCharts()
    /// ```
    ///
    /// A page then has `<Chart>`, the marks, the parts of an axis, and their modifiers, with the names of Swift Charts:
    ///
    /// ```vml
    /// <Chart style="chartYAxisLabel('Orders')">
    ///   <BarMark x:label="Day" x:value="Monday" y:label="Orders" y:value="12" style="foregroundStyle(.blue)"/>
    ///   <BarMark x:label="Day" x:value="Tuesday" y:label="Orders" y:value="19" style="foregroundStyle(.blue)"/>
    /// </Chart>
    /// ```
    public func registerCharts() {
        registerView("Chart") { ChartView(node: $0) }
        registerMarks()
        registerMarkModifiers()
        registerAxes()
        registerChartModifiers()
        registerScales()
    }
}

private struct ChartView: View {
    let node: FyreNode
    @Environment(\.fyreContext) private var page
    @Environment(\.chartSetup) private var setup

    var body: some View {
        let marks: [FyreContent<Mark>] = page.content(of: node)
        setup.apply(to: Chart(marks) { $0.content.content }, of: Mark(marks, page: page))
    }
}
