import IOKit
import IOKit.pwr_mgt
import os

private let logger = Logger(subsystem: "com.rabu.VolumePad", category: "lid")

/// Tells when the lid opens or closes.
final class LidMonitor {
    /// `kIOPMMessageClamshellStateChange` from IOPM.h, a macro that Swift can't import. The power
    /// manager sends it when the lid opens or closes, and also when only whether closing it sleeps
    /// the Mac changes, such as when a display or charger is connected.
    private static let clamshellStateChange: UInt32 = 0xE003_4100

    private let rootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
    private var port: IONotificationPortRef?
    private var notification = io_object_t(IO_OBJECT_NULL)
    private var onChange: ((Bool) -> Void)?

    /// Whether the lid is closed, as of the last change seen. Always false on a Mac without one.
    private(set) var isClosed = false

    init() {
        isClosed = readIsClosed()
    }

    deinit {
        if notification != IO_OBJECT_NULL { IOObjectRelease(notification) }
        if let port { IONotificationPortDestroy(port) }
        if rootDomain != IO_OBJECT_NULL { IOObjectRelease(rootDomain) }
    }

    /// - Parameter onChange: Called on the main thread with whether the lid is now closed.
    /// - Returns: Whether the lid is being watched.
    @discardableResult
    func start(onChange: @escaping (_ isClosed: Bool) -> Void) -> Bool {
        self.onChange = onChange
        guard port == nil else { return true }
        guard rootDomain != IO_OBJECT_NULL, let port = IONotificationPortCreate(kIOMainPortDefault) else {
            logger.error("Couldn't watch the lid: no power manager")
            return false
        }
        IONotificationPortSetDispatchQueue(port, .main)
        let result = IOServiceAddInterestNotification(
            port,
            rootDomain,
            kIOGeneralInterest,
            { context, _, message, argument in
                guard message == LidMonitor.clamshellStateChange, let context else { return }
                let monitor = Unmanaged<LidMonitor>.fromOpaque(context).takeUnretainedValue()
                monitor.update(isClosed: UInt(bitPattern: argument) & UInt(kClamshellStateBit) != 0)
            },
            Unmanaged.passUnretained(self).toOpaque(),
            &notification)
        guard result == KERN_SUCCESS else {
            logger.error("Couldn't watch the lid: \(UInt32(bitPattern: result), format: .hex)")
            IONotificationPortDestroy(port)
            return false
        }
        self.port = port
        return true
    }

    /// Catches a change that went unreported, such as one that happened while the Mac was asleep.
    func recheck() {
        update(isClosed: readIsClosed())
    }

    private func update(isClosed closed: Bool) {
        guard closed != isClosed else { return }
        isClosed = closed
        logger.notice("Lid \(closed ? "closed" : "opened", privacy: .public)")
        onChange?(closed)
    }

    private func readIsClosed() -> Bool {
        guard
            rootDomain != IO_OBJECT_NULL,
            let state = IORegistryEntryCreateCFProperty(rootDomain, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)
        else { return false }
        return state.takeRetainedValue() as? Bool ?? false
    }
}
