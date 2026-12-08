/// The system's audio outputs, as far as `LidMute` needs them, so its rules can be tested without
/// real hardware.
public protocol OutputMuting {
    associatedtype Output: Equatable

    /// The output that sound plays through now, if there is one.
    var currentOutput: Output? { get }

    /// Whether the output is muted, or nil if it has no mute that can be changed.
    func isMuted(_ output: Output) -> Bool?

    /// Returns whether the output took the change.
    func setMuted(_ muted: Bool, _ output: Output) -> Bool
}

/// Keeps the sound muted while the lid is closed, and gives it back when the lid opens.
///
/// It only undoes its own muting. An output that was already muted when the lid closed stays muted,
/// and one that's been unmuted in the meantime is left as it is. If sound moves to another output
/// while the lid is closed, such as when headphones disconnect, that one is muted too.
public struct LidMute<Outputs: OutputMuting> {
    private let outputs: Outputs
    private var isLidClosed: Bool
    /// From the lid closing while this is enabled until it opens, or until this is turned off.
    private var isMuting = false
    /// What to unmute when muting ends.
    private var mutedOutputs: [Outputs.Output] = []

    /// Turning this off while the lid is closed unmutes straight away. Turning it on waits for the
    /// lid to close, so the sound never cuts out at the flick of a switch.
    public var isEnabled: Bool {
        didSet {
            if !isEnabled { release() }
        }
    }

    public init(outputs: Outputs, isEnabled: Bool, isLidClosed: Bool) {
        self.outputs = outputs
        self.isEnabled = isEnabled
        self.isLidClosed = isLidClosed
    }

    /// Repeats of the current state are ignored, since the system also reports the lid when only
    /// whether closing it sleeps the Mac has changed.
    public mutating func lidChanged(closed: Bool) {
        guard closed != isLidClosed else { return }
        isLidClosed = closed
        if closed {
            isMuting = isEnabled
            muteCurrentOutput()
        } else {
            release()
        }
    }

    /// For when sound starts playing through a different output.
    public mutating func currentOutputChanged() {
        muteCurrentOutput()
    }

    /// Stops muting, and unmutes every output this muted that's still muted. Also for quitting.
    public mutating func release() {
        isMuting = false
        for output in mutedOutputs where outputs.isMuted(output) == true {
            _ = outputs.setMuted(false, output)
        }
        mutedOutputs = []
    }

    private mutating func muteCurrentOutput() {
        guard
            isMuting,
            let output = outputs.currentOutput,
            !mutedOutputs.contains(output),
            outputs.isMuted(output) == false,
            outputs.setMuted(true, output)
        else { return }
        mutedOutputs.append(output)
    }
}
