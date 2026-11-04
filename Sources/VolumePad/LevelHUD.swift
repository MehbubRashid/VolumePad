import AppKit

/// The on-screen level, shown at the side of the display that mirrors the finger on the pad.
///
/// Setting these levels directly doesn't bring up the system's own indicators, and with the cursor
/// hidden this is the only visual sign of a slide. Main thread only.
final class LevelHUD {
    enum Style {
        case volume
        case brightness
    }

    private static let size = NSSize(width: 44, height: 208)
    private static let cornerRadius: CGFloat = 22
    private static let screenMargin: CGFloat = 12
    private static let lingerAfterSlide = 0.8

    private let levelView = LevelView(frame: NSRect(origin: .zero, size: size))
    private lazy var panel = makePanel()
    private var pendingFade: DispatchWorkItem?
    private var visibilityChanges = 0

    /// - Parameter level: nil when the level can't be changed, such as an output device with no software volume.
    func show(_ style: Style, level: Float?) {
        pendingFade?.cancel()
        visibilityChanges += 1
        levelView.style = style
        levelView.level = level
        move(for: style)
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 1
        }
    }

    func update(level: Float) {
        levelView.level = level
    }

    func hide() {
        pendingFade?.cancel()
        let fade = DispatchWorkItem { [self] in
            visibilityChanges += 1
            let change = visibilityChanges
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.25
                panel.animator().alphaValue = 0
            }, completionHandler: { [self] in
                if change == visibilityChanges { panel.orderOut(nil) }
            })
        }
        pendingFade = fade
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.lingerAfterSlide, execute: fade)
    }

    private func move(for style: Style) {
        let mouse = NSEvent.mouseLocation
        let current = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main
        // Brightness only ever changes the built-in display, so that's where the eye will be.
        let builtIn = style == .brightness ? NSScreen.screens.first(where: \.isBuiltIn) : nil
        guard let area = (builtIn ?? current)?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(
            x: style == .brightness ? area.minX + Self.screenMargin : area.maxX - Self.size.width - Self.screenMargin,
            y: area.midY - Self.size.height / 2))
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        // The app hides itself whenever the settings popover closes, and this has to keep working after that.
        panel.canHide = false
        panel.isReleasedWhenClosed = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.alphaValue = 0
        panel.contentView = makeBackground()
        return panel
    }

    private func makeBackground() -> NSView {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            let glass = NSGlassEffectView(frame: NSRect(origin: .zero, size: Self.size))
            glass.cornerRadius = Self.cornerRadius
            glass.contentView = levelView
            return glass
        }
        #endif
        let blur = NSVisualEffectView(frame: NSRect(origin: .zero, size: Self.size))
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = Self.cornerRadius
        blur.layer?.masksToBounds = true
        levelView.autoresizingMask = [.width, .height]
        blur.addSubview(levelView)
        return blur
    }
}

private extension NSScreen {
    var isBuiltIn: Bool {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
        return CGDisplayIsBuiltin(number.uint32Value) != 0
    }
}

private final class LevelView: NSView {
    private static let padding: CGFloat = 12
    private static let trackWidth: CGFloat = 6
    private static let labelHeight: CGFloat = 16
    private static let iconHeight: CGFloat = 18
    private static let gap: CGFloat = 8

    private let percentLabel = NSTextField(labelWithString: "")
    private let iconView = NSImageView()
    private let track = CALayer()
    private let fill = CALayer()
    private var symbolName = ""

    var style = LevelHUD.Style.volume {
        didSet { refresh() }
    }

    var level: Float? {
        didSet { refresh() }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(track)
        track.addSublayer(fill)
        track.masksToBounds = true
        track.cornerRadius = Self.trackWidth / 2

        percentLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        percentLabel.alignment = .center
        addSubview(percentLabel)

        iconView.imageScaling = .scaleNone
        iconView.imageAlignment = .alignCenter
        iconView.contentTintColor = .labelColor
        iconView.symbolConfiguration = .init(pointSize: 13, weight: .semibold)
        addSubview(iconView)

        updateColors()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layout() {
        super.layout()
        iconView.frame = NSRect(x: 0, y: Self.padding, width: bounds.width, height: Self.iconHeight)
        percentLabel.frame = NSRect(x: 0, y: bounds.height - Self.padding - Self.labelHeight, width: bounds.width, height: Self.labelHeight)

        let trackBottom = iconView.frame.maxY + Self.gap
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        track.frame = NSRect(
            x: (bounds.width - Self.trackWidth) / 2,
            y: trackBottom,
            width: Self.trackWidth,
            height: percentLabel.frame.minY - Self.gap - trackBottom)
        CATransaction.commit()
        refresh()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    private func updateColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            track.backgroundColor = NSColor.tertiaryLabelColor.cgColor
            fill.backgroundColor = NSColor.labelColor.cgColor
        }
    }

    private func refresh() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fill.frame = NSRect(x: 0, y: 0, width: track.bounds.width, height: track.bounds.height * CGFloat(level ?? 0))
        CATransaction.commit()

        percentLabel.stringValue = level.map { "\(Int(($0 * 100).rounded()))%" } ?? "–"

        let name = Self.symbolName(for: style, level: level)
        if name != symbolName {
            symbolName = name
            iconView.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        }
    }

    private static func symbolName(for style: LevelHUD.Style, level: Float?) -> String {
        if style == .brightness {
            return (level ?? 0) < 0.5 ? "sun.min.fill" : "sun.max.fill"
        }
        guard let level, level > 0 else { return "speaker.slash.fill" }
        if level < 0.34 { return "speaker.wave.1.fill" }
        if level < 0.67 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }
}
