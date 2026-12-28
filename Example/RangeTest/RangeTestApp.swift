import Charts
import FyreBridge
import FyreCharts
import FyreCraneMock
import FyreSwiftUI
import SwiftUI

/// One chart that fills the screen, for `RangeUITests`: written in Swift, or with `-chart page` on a page. Below it stands what the user has chosen, one
/// range after the other. `-axis y` swaps the axes, and `-values dates` or `-values words` puts something else than numbers on the one with the ranges.
@main
struct RangeTestApp: App {
    @State private var chosen: [String] = []

    var body: some Scene {
        WindowGroup {
            VStack {
                Group {
                    if UserDefaults.standard.string(forKey: "chart") == "page" {
                        PageChart(chosen: $chosen)
                    } else {
                        PlainChart(chosen: $chosen)
                    }
                }
                // XCTest only finds room for two fingers on an element without others in it.
                .accessibilityElement(children: .ignore).accessibilityIdentifier("chart")
                Text(chosen.joined(separator: ";")).lineLimit(1).accessibilityIdentifier("chosen")
            }
            .padding()
        }
    }
}

private let isOnY = UserDefaults.standard.string(forKey: "axis") == "y"
private let values = UserDefaults.standard.string(forKey: "values") ?? "numbers"
private let orders = [12, 19, 7, 15]
private let numbers = [1.5, 2.5, 3.5, 4.5]
private let words = ["Monday", "Tuesday", "Wednesday", "Thursday"]
private let dates = [21, 22, 23, 24].map { Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: $0))! }

/// A date is the number of days since the first one here.
private func text(_ value: Any) -> String {
    switch value {
    case let date as Date: "\(date.timeIntervalSince(dates[0]) / 86_400)"
    case let date as String where values == "dates": (try? FyreDateStrategy().parse(date)).map { text($0) } ?? date
    default: "\(value)"
    }
}

private struct PlainChart: View {
    @Binding var chosen: [String]
    @State private var chosenNumbers: ClosedRange<Double>?
    @State private var chosenWords: ClosedRange<String>?
    @State private var chosenDates: ClosedRange<Date>?

    var body: some View {
        switch values {
        case "words": chart(words, chosen: $chosenWords)
        case "dates": chart(dates, chosen: $chosenDates)
        default: chart(numbers, chosen: $chosenNumbers)
        }
    }

    @ViewBuilder private func chart<Value: Plottable & Comparable & Hashable>(_ values: [Value], chosen range: Binding<ClosedRange<Value>?>) -> some View {
        let marks = Array(zip(values, orders))
        let noted = Binding { range.wrappedValue } set: { new in
            guard new != range.wrappedValue else { return }
            range.wrappedValue = new
            chosen.append(new.map { "\(text($0.lowerBound)) \(text($0.upperBound))" } ?? "nothing")
        }
        if isOnY {
            Chart(marks, id: \.0) { PointMark(x: .value("Orders", $0.1), y: .value("Time", $0.0)) }.chartYSelection(range: noted)
        } else {
            Chart(marks, id: \.0) { PointMark(x: .value("Time", $0.0), y: .value("Orders", $0.1)) }.chartXSelection(range: noted)
        }
    }
}

private struct PageChart: View {
    @Binding var chosen: [String]
    @State private var session: FyreTabSession?

    var body: some View {
        ZStack {
            if let session { FyreView(session: session) }
        }
        .task { session = try? await open() }
    }

    private func open() async throws -> FyreTabSession {
        let registry = FyreElementRegistry.standard()
        registry.registerCharts()
        let host = LocalVMLMockHost()
        let (time, count, style) = isOnY ? ("y", "x", "chartYSelection") : ("x", "y", "chartXSelection")
        let times = switch values {
        case "words": words
        case "dates": ["2026-12-21T00:00", "2026-12-22T00:00", "2026-12-23T00:00", "2026-12-24T00:00"]
        default: numbers.map { "\($0)" }
        }
        let marks = zip(times, orders).map { value, orders in
            #"<PointMark \#(time):label="Time" \#(time):value="\#(value)" \#(count):label="Orders" \#(count):value="\#(orders)"/>"#
        }.joined()
        host.registerRoute("/", vml: #"<Chart style="\#(style)(range: attr(chosen))">\#(marks)</Chart>"#)
        host.onInput { host, tab, event in
            guard case .customEvent(let node, "change", let detail?, true) = event,
                  let change = try? JSONSerialization.jsonObject(with: Data(detail.utf8)) as? [String: Any], change["attribute"] as? String == "chosen"
            else { return }
            // The page agrees.
            guard let range = change["value"] as? [Any], let json = try? JSONSerialization.data(withJSONObject: range) else {
                Task { @MainActor in chosen.append("nothing") }
                host.emitOps(tabID: tab, ops: [.removeAttribute(nodeID: node, name: "chosen")])
                return
            }
            let ends = range.map(text).joined(separator: " ")
            Task { @MainActor in chosen.append(ends) }
            host.emitOps(tabID: tab, ops: [.setAttribute(nodeID: node, name: "chosen", value: String(decoding: json, as: UTF8.self))])
        }
        return try await FyreEngine(host: host, registry: registry).openTab(url: URL(string: "https://fyre.local/"))
    }
}
