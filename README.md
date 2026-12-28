<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/fyre-project/fyre-brand/main/svg/fyre-lockup-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/fyre-project/fyre-brand/main/svg/fyre-lockup-light.svg" />
    <img alt="fyre" src="https://raw.githubusercontent.com/fyre-project/fyre-brand/main/svg/fyre-lockup-dark.svg" height="64" />
  </picture>
</p>

# Fyre SwiftUI Charts

An add-on for [Fyre SwiftUI](https://github.com/fyre-project/fyre-swiftui) that adds `<Chart>` to its pages, and does nothing without it.

A page can use the `<Chart>` of Swift Charts then, with its marks, axes, scales and modifiers, on iPhone, iPad, Mac, Apple TV, Apple Watch and Apple Vision Pro.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/sales-iphone-dark.jpg" />
    <img alt="The sales of two shops in a bar chart, on an iPhone" src="docs/images/sales-iphone.jpg" width="18%" />
  </picture>
  <img alt="The sales of two shops in a bar chart, on an iPad" src="docs/images/sales-ipad.jpg" width="27%" />
  <img alt="The sales of two shops in a bar chart, on a Mac" src="docs/images/sales-mac.jpg" width="53%" />
</p>
<p align="center">
  <img alt="The sales of two shops in a bar chart, on an Apple TV" src="docs/images/sales-tv.jpg" width="39%" />
  <img alt="The sales of two shops in a bar chart, on an Apple Vision Pro" src="docs/images/sales-vision.jpg" width="39%" />
  <img alt="The sales of two shops in a bar chart, on an Apple Watch" src="docs/images/sales-watch.jpg" width="18%" />
</p>

One page draws all of these, with the views of each system:

```vml
<VStack alignment="leading" style="padding()">
    <Text style="font(.title2).bold()">This week</Text>
    <Text style="foregroundStyle(.secondary)">Above the goal every day</Text>
    <Chart style="chartYAxis(content: :money).chartLegend(position: .top)">
        <BarMark x:label="Day" x:value="Mon" y:label="Sales" y:value="1240" style='foregroundStyle(by: .value("Shop", "Lisbon"))' />
        <BarMark x:label="Day" x:value="Tue" y:label="Sales" y:value="1580" style='foregroundStyle(by: .value("Shop", "Lisbon"))' />
        <BarMark x:label="Day" x:value="Wed" y:label="Sales" y:value="1320" style='foregroundStyle(by: .value("Shop", "Lisbon"))' />
        <BarMark x:label="Day" x:value="Thu" y:label="Sales" y:value="1910" style='foregroundStyle(by: .value("Shop", "Lisbon"))' />
        <BarMark x:label="Day" x:value="Fri" y:label="Sales" y:value="2350" style='foregroundStyle(by: .value("Shop", "Lisbon"))' />
        <BarMark x:label="Day" x:value="Mon" y:label="Sales" y:value="860" style='foregroundStyle(by: .value("Shop", "Porto"))' />
        <BarMark x:label="Day" x:value="Tue" y:label="Sales" y:value="940" style='foregroundStyle(by: .value("Shop", "Porto"))' />
        <BarMark x:label="Day" x:value="Wed" y:label="Sales" y:value="1120" style='foregroundStyle(by: .value("Shop", "Porto"))' />
        <BarMark x:label="Day" x:value="Thu" y:label="Sales" y:value="1050" style='foregroundStyle(by: .value("Shop", "Porto"))' />
        <BarMark x:label="Day" x:value="Fri" y:label="Sales" y:value="1490" style='foregroundStyle(by: .value("Shop", "Porto"))' />
        <RuleMark y:label="Goal" y:value="2000" style="foregroundStyle(.orange).lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))" />
        <AxisMarks template="money" values="0,1000,2000,3000,4000" format="currency" currencyCode="EUR" format:fractionLength="0" />
    </Chart>
</VStack>
```

## Quick Start

You need an app that already shows its pages with Fyre SwiftUI. Its [Quick Start](https://github.com/fyre-project/fyre-swiftui#quick-start) makes one.

In Xcode, open that app, choose **File > Add Package Dependencies…**, and enter `https://github.com/fyre-project/fyre-swiftui-charts` with the branch `main`. The target of the app then needs two libraries: **FyreSwiftUI** from fyre-swiftui, which it has already, and **FyreCharts** from this package. Register the charts before the engine starts:

```swift
import FyreCharts
import FyreSwiftUI

let registry = FyreElementRegistry.standard()
registry.registerCharts()
let engine = FyreEngine(host: host, registry: registry)
```

A page can then show a chart:

```vml
<Chart style="chartYAxisLabel('Orders'); frame(height: 240)">
    <BarMark x:label="Day" x:value="Monday" y:label="Orders" y:value="12" style="foregroundStyle(.blue)" />
    <BarMark x:label="Day" x:value="Tuesday" y:label="Orders" y:value="19" style="cornerRadius(4)" />
    <RuleMark y:label="Goal" y:value="15" />
</Chart>
```

When the page changes a value, its bar grows or shrinks. If something is wrong with one mark, only this one is missing, and the console says why.

## The Values of a Mark

A value has a name in `x:label`, which VoiceOver reads, and in `x:value` what the chart shows. That is a date if it is written as one, or else a number, or else a text:

| Value | What it is |
| --- | --- |
| `x:value="Monday"` | A text |
| `x:value="12"` | A number. As in Swift, `12` is a whole number and `12.5` is not, and the axis of whole numbers has only whole ones. In a chart with both, version 26 goes by the first number of the axis |
| `x:value="2026-12-26T18:30"` | A moment |
| `x:value="2026-12-26" x:unit="day"` | A whole day, or with another `unit` an hour, a month and so on. A year is one, too: `x:value="2026-01-01" x:unit="year"`. As `2026`, it would be the number 2,026 |

Give all marks of a chart the same type on an axis.

## Marks

| Element | Attributes |
| --- | --- |
| `<BarMark>`, `<RectangleMark>` | `x` and `y`. Instead of one of them, there can be a start and an end, such as `yStart` and `yEnd`: two values, or two numbers of points, as in `yStart="10" yEnd="40"`. `width` and `height` are `automatic`, a number of points, a share such as `50%`, or `-4` for 4 points less on each side. A bar also has `stacking` |
| `<LineMark>` | `x`, `y`, and `series` if there are several lines |
| `<AreaMark>` | `x` and `y`, one of them also as a start and an end, `series` and `stacking` |
| `<PointMark>` | `x` and `y`. One of them can be a number of points: `y="20"` |
| `<RuleMark>` | `x` or `y`, and for the other one a start and an end if the line does not go through the whole chart |
| `<SectorMark>` | `angle`, `innerRadius`, `outerRadius`, `angularInset` |
| `<Plot>` | None. It puts marks together, so that they can have one style |

`stacking` is `standard`, `normalized`, `center` or `unstacked`. A mark takes the modifiers of Swift Charts, for example `foregroundStyle(by: .value("City", "Berlin"))`, `symbol(.diamond)`, `interpolationMethod(.catmullRom)` or `annotation(position: .top, content: :note)`. It is no view, so `:hover` does nothing on it.

## Axes

`chartXAxis` and `chartYAxis` take `.hidden`, or the parts of the axis from a template:

```vml
<Chart style="chartYAxis(content: :sales)">
    <BarMark x:label="Day" x:value="Monday" y:label="Sales" y:value="1200" />
    <AxisMarks template="sales" position="leading" values="0,500,1000,1500">
        <AxisGridLine stroke="1" stroke:dash="2,4" />
        <AxisValueLabel format="currency" currencyCode="EUR" />
    </AxisMarks>
</Chart>
```

- `values` is a list, `automatic` with a `desiredCount` or a `minimumStride`, or `stride`. Its `stride` is a number or a part of a date: `values="stride" stride="month" count="3"`.
- Inside, `<AxisGridLine>`, `<AxisTick>` and `<AxisValueLabel>` say what each value gets. Without anything inside, it gets all three.
- `format` is `number`, `percent`, `currency` with a `currencyCode`, or `dateTime`. The parts of it have the names that they have in Swift:

| Format | Its parts |
| --- | --- |
| `number`, `percent`, `currency` | `format:fractionLength`, `format:significantDigits`, `format:integerLength`, `format:grouping`, `format:notation`, `format:scale`, and for an amount of money `format:presentation` |
| `dateTime` | `format:year`, `format:quarter`, `format:month`, `format:week`, `format:day`, `format:weekday`, `format:hour`, `format:minute`, `format:second`. Each can have a form, such as `format:month="wide"`, or none: `format:day` |

- The `length` of an `<AxisTick>` is a number of points, `label` or `longestLabel`, and `length:extendPastBy` makes it longer.
- An `<AxisValueLabel>` can also have views inside. They are the same for each value. With `collisionResolution="greedy"`, it has `collisionResolution:priority` and `collisionResolution:minimumSpacing`.

## Scales

A scale says which values an axis covers, and which color a value gets:

```vml
<Chart style='chartYScale(domain: 0...100); chartForegroundStyleScale(domain: ["Berlin", "Paris"], range: [.blue, .orange])'>
    <LineMark x:label="Week" x:value="1" y:label="Sold" y:value="40" style='foregroundStyle(by: .value("City", "Berlin"))' />
    <LineMark x:label="Week" x:value="2" y:label="Sold" y:value="70" style='foregroundStyle(by: .value("City", "Berlin"))' />
</Chart>
```

There are `chartXScale`, `chartYScale`, `chartForegroundStyleScale`, `chartSymbolScale`, `chartSymbolSizeScale` and `chartLineStyleScale`. A color for each value stands in `domain` and `range`, in the same order.

## What the User Chooses

An attribute of the `<Chart>` says what is chosen. When the user touches the chart, the page hears `change` with the new value, and writes it into the attribute if it agrees:

```vml
<VStack alignment="leading" style="padding()">
    <Text style="font(.title2).bold()">Visitors today</Text>
    <Text style="foregroundStyle(.secondary)">Choose an hour in the chart</Text>
    <Chart hour="14" style="chartXSelection(value: attr(hour)).chartXScale(domain: 9...18).chartYScale(domain: 0...100)">
        <LineMark x:label="Hour" x:value="9" y:label="Visitors" y:value="12" style="interpolationMethod(.monotone).symbol(.circle)" />
        <LineMark x:label="Hour" x:value="10" y:label="Visitors" y:value="28" style="interpolationMethod(.monotone).symbol(.circle)" />
        <LineMark x:label="Hour" x:value="11" y:label="Visitors" y:value="41" style="interpolationMethod(.monotone).symbol(.circle)" />
        <LineMark x:label="Hour" x:value="12" y:label="Visitors" y:value="67" style="interpolationMethod(.monotone).symbol(.circle)" />
        <LineMark x:label="Hour" x:value="13" y:label="Visitors" y:value="58" style="interpolationMethod(.monotone).symbol(.circle)" />
        <LineMark x:label="Hour" x:value="14" y:label="Visitors" y:value="73" style="interpolationMethod(.monotone).symbol(.circle)" />
        <LineMark x:label="Hour" x:value="15" y:label="Visitors" y:value="62" style="interpolationMethod(.monotone).symbol(.circle)" />
        <LineMark x:label="Hour" x:value="16" y:label="Visitors" y:value="49" style="interpolationMethod(.monotone).symbol(.circle)" />
        <LineMark x:label="Hour" x:value="17" y:label="Visitors" y:value="35" style="interpolationMethod(.monotone).symbol(.circle)" />
        <LineMark x:label="Hour" x:value="18" y:label="Visitors" y:value="18" style="interpolationMethod(.monotone).symbol(.circle)" />
        <RuleMark x:label="Chosen" x:value="14" style="foregroundStyle(.orange).annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart)), content: :chosen)">
            <Text template="chosen" style="font(.headline).padding(6).background(.background, in: .rect(cornerRadius: 8))">73 visitors at 14:00</Text>
        </RuleMark>
    </Chart>
</VStack>
```

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/visitors-iphone-dark.jpg" />
    <img alt="A line chart with a chosen hour" src="docs/images/visitors-iphone.jpg" width="30%" />
  </picture>
</p>

- `chartXSelection`, `chartYSelection` and `chartAngleSelection` do that. The first two also have `range`, whose value is a list with the first and the last one, such as `[9.5, 12]`. On an iPhone or iPad, two fingers on the chart choose everything between them, and when they leave it, nothing is chosen any more. Swift Charts does that on an axis with numbers or dates, and not on one with words.
- With `chartScrollableAxes(.horizontal)` and `chartXVisibleDomain(length: 7)`, the user can scroll. `chartScrollPosition(x: attr(hour))` works the same way, but the chart does not wait for the page. `chartScrollPosition(initialX: 20)` only says where it begins.

## Limits

- **Many marks take time.** When one mark changes, the chart makes all its marks anew, and so does Swift Charts. A hundred changes at once take no longer than one. So let a script change all marks in one go, and not one after the other, and show only as many as people can tell apart.
- **Some values are refused.** Swift Charts ends the app over some, for example over a logarithmic scale for a chart with a 0 in it. A page must not do that to your app, so the library looks at the values first. If a scale, an axis or a scroll view cannot show them, the chart stays without it, and the console says why. An axis has 1000 values at most, and a chart that scrolls is 200 times as long as its visible part at most.
- **On version 26, a view in a chart is not always measured again.** That is so for the title of an axis, a label or an annotation if only a stylesheet makes it larger, for example with another font. When its text or one of its attributes changes, it gets the room that it needs. From version 27 on, it always does.
- **A page cannot write what needs code:** `ChartProxy`, a chart of a function, and what a `mapping` works out. For a whole set of data at once, such as a `BarPlot`, write the marks themselves.

## Versions

The library follows Fyre SwiftUI: Swift 6.4 (Xcode 27) or later, and version 26 or later of iOS, iPadOS, macOS, tvOS, watchOS and visionOS. Nothing is released yet, and every change on `main` can break your code.

## Links

- [Fyre SwiftUI](https://github.com/fyre-project/fyre-swiftui): the client, with its [Discussions](https://github.com/fyre-project/fyre-swiftui/discussions) for questions and ideas
- [Write an Add-on Library](https://github.com/fyre-project/fyre-swiftui/blob/main/Sources/FyreSwiftUI/FyreSwiftUI.docc/WritingALibrary.md): how to make one for another framework
- [AGENTS.md](AGENTS.md): the rules for the code
