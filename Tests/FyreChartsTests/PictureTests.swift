#if os(macOS)
import AppKit
import Testing
import FyreCharts
import FyreCraneMock
import FyreSwiftUI
import FyreTestSupport

/// Takes the pictures of a Mac for the README, in the folder `FYRE_PICTURES`. `./scripts/screenshots.sh take mac` starts it.
@MainActor
@Suite("Pictures", .oneAtATime, .enabled(if: ProcessInfo.processInfo.environment["FYRE_PICTURES"] != nil))
struct PictureTests {
    @Test("A window with each page", arguments: ExamplePage.all)
    func picture(page: ExamplePage) async throws {
        let registry = FyreElementRegistry.standard()
        registry.registerCharts()
        let host = LocalVMLMockHost()
        host.registerRoute("/page", vml: page.text)
        let engine = FyreEngine(host: host, registry: registry)
        let session = try await engine.openTab(url: URL(string: "https://fyre.local/page"))
        let window = HostedWindow(FyreView(session: session), size: CGSize(width: 640, height: 440))
        window.window.title = "Sales"
        #expect(await waitUntil { window.hasAppeared && session.hasRenderedBody })
        _ = await settledDrawing(patience: .seconds(1)) { window.draw() }
        // The view around the content has the title bar.
        let frame = try #require(window.window.contentView?.superview)
        let bitmap = try #require(frame.bitmapImageRepForCachingDisplay(in: frame.bounds))
        frame.cacheDisplay(in: frame.bounds, to: bitmap)
        let folder = try #require(ProcessInfo.processInfo.environment["FYRE_PICTURES"])
        try #require(bitmap.representation(using: .png, properties: [:])).write(to: URL(filePath: folder).appending(path: "\(page.name).png"))
        window.close()
        await engine.shutdown()
    }
}
#endif
