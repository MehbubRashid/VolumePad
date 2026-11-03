import AppKit

let delegate = AppDelegate()

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.first {
case "--diagnose":
    Diagnostics.report()
    exit(0)
case "--log-touches":
    Diagnostics.logTouches(seconds: arguments.dropFirst().first.flatMap(Double.init) ?? 30)
    exit(0)
#if DEBUG
case "--simulate-slide":
    let times = arguments.dropFirst().compactMap(Double.init)
    let rest = times.first ?? 3
    let delay = times.dropFirst().first ?? 0
    let x = Float(times.dropFirst(2).first ?? 0.96)
    delegate.simulatedInput = { Diagnostics.simulateSlide(into: $0, restSeconds: rest, startingAfter: delay, x: x) }
#endif
default:
    break
}

let app = NSApplication.shared
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
