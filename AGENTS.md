# AGENTS.md

**Fyre SwiftUI Charts** is an add-on for [Fyre SwiftUI](https://github.com/fyre-project/fyre-swiftui), and does nothing without it. Its library `FyreCharts` gives the pages of Fyre SwiftUI the elements and modifiers of Swift Charts.

**The rules of [fyre-swiftui](https://github.com/fyre-project/fyre-swiftui/blob/main/AGENTS.md) hold here, too**, for the code, the tests and the commits. [Write an Add-on Library](https://github.com/fyre-project/fyre-swiftui/blob/main/Sources/FyreSwiftUI/FyreSwiftUI.docc/WritingALibrary.md) says what such a library can use of the client. What follows only holds here.

- **It only uses what is public in fyre-swiftui, and never has a copy of its code.** If something is missing there, it goes into fyre-swiftui first.
- **An attribute is plain data, without any Swift.** Only a style has Swift syntax.
- **All names are those of Swift Charts.** Invent none, neither elements nor attributes, modifiers or events.
- **A page must never end the app.** Swift Charts ends it over a scale that cannot show its values, and never comes back from millions of grid lines, so `ChartData` looks at the values first. Try such a value in a process with a limit for its time and its memory first.
- **What concerns a scale or an axis is only noted by its modifier.** The chart applies it together with its marks (`ChartSetup`). Otherwise there would be a moment with the new values and the old scale.
- **The pictures in the README are real ones**, and the page next to them is the one in `Example/Sources/ExamplePages/Pages`. Take them again when something looks different, and look at each before you commit it.

## Commands

```bash
swift test                                    # Run the tests on a Mac, with the newest commit of the client
FYRE_SWIFTUI=../fyre-swiftui swift test       # The same with a client on this computer
./scripts/test-simulators.sh                  # Run them in simulators of an iPhone, an Apple TV and an Apple Vision Pro. FYRE_SWIFTUI works here, too
./scripts/lint.sh                             # Check the code with SwiftLint. --fix repairs most of it
./scripts/screenshots.sh                      # Take the pictures of the README again, in simulators and in a window that nobody sees
./scripts/xcode-project.sh                    # Make the Xcode project of the example app again, after a change in Example/project.yml
```
