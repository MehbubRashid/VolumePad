import CPrivateAPIs
import Foundation
import IOKit
import VolumePadCore
import os

private let logger = Logger(subsystem: "com.rabu.VolumePad", category: "trackpad")

private var frameHandler: (([TouchSample], Double) -> Void)?

private let contactCallback: MTFrameCallback = { _, touches, count, timestamp, _ in
    var contacts: [TouchSample] = []
    if let touches {
        for index in 0..<Int(count) {
            let touch = touches[index]
            guard touch.stage == .makeTouch || touch.stage == .touching else { continue }
            contacts.append(TouchSample(
                id: touch.pathIndex,
                x: touch.normalized.position.x,
                y: touch.normalized.position.y,
                size: touch.majorAxis))
        }
    }
    frameHandler?(contacts, timestamp)
    return 0
}

/// Streams raw finger positions from the built-in trackpad.
final class TouchMonitor {
    struct Trackpad {
        let deviceID: UInt64
        /// Width over height of the touch surface.
        let aspect: Float
    }

    // Owns the device list; the device pointer is only valid while this is alive.
    private var devices: CFArray?
    private var device: MTDeviceRef?

    private var changePort: IONotificationPortRef?
    private var changeNotifications: [io_iterator_t] = []
    private var onChange: (() -> Void)?

    deinit {
        changeNotifications.forEach { IOObjectRelease($0) }
        if let changePort { IONotificationPortDestroy(changePort) }
    }

    /// Tells when a trackpad appears or goes away.
    ///
    /// macOS swaps the built-in trackpad for a new device whenever the trackpad's controller resets, which can
    /// happen while the Mac is awake. The old device never delivers another frame, so call `start` again to
    /// move to the new one.
    /// - Parameter onChange: Called on the main thread.
    func watchForChanges(onChange: @escaping () -> Void) {
        self.onChange = onChange
        guard changePort == nil, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        IONotificationPortSetDispatchQueue(port, .main)
        changePort = port

        // Both, because the new device can appear before the old one has gone.
        for event in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator = io_iterator_t(IO_OBJECT_NULL)
            let result = IOServiceAddMatchingNotification(
                port,
                event,
                IOServiceMatching("AppleMultitouchDevice"),
                { context, iterator in
                    TouchMonitor.drain(iterator)
                    guard let context else { return }
                    Unmanaged<TouchMonitor>.fromOpaque(context).takeUnretainedValue().onChange?()
                },
                Unmanaged.passUnretained(self).toOpaque(),
                &iterator)
            guard result == KERN_SUCCESS else {
                logger.error("Couldn't watch for trackpad changes: \(UInt32(bitPattern: result), format: .hex)")
                continue
            }
            changeNotifications.append(iterator)
            // Nothing is reported until the devices that are already there have been read.
            Self.drain(iterator)
        }
    }

    private static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != IO_OBJECT_NULL {
            IOObjectRelease(service)
        }
    }

    /// - Parameter onFrame: Called on a private thread for every sensor frame while any finger is near the pad.
    /// - Returns: The trackpad now being monitored, or nil if there's no usable one.
    func start(onFrame: @escaping ([TouchSample], Double) -> Void) -> Trackpad? {
        stop()
        guard let list = VPDeviceCreateList() else { return nil }

        // A Touch Bar is also a built-in multitouch device. The trackpad is the tall one.
        let builtIn = (0..<CFArrayGetCount(list))
            .compactMap { CFArrayGetValueAtIndex(list, $0) }
            .filter { VPDeviceIsBuiltIn($0) }
        guard let device = builtIn.max(by: { Self.surfaceSize(of: $0).height < Self.surfaceSize(of: $1).height }) else {
            logger.error("No built-in trackpad to open")
            return nil
        }

        frameHandler = onFrame
        VPDeviceRegisterCallback(device, contactCallback)
        let result = VPDeviceStart(device)
        guard result == 0 else {
            logger.error("Couldn't open the trackpad: \(UInt32(bitPattern: result), format: .hex)")
            VPDeviceUnregisterCallback(device, contactCallback)
            frameHandler = nil
            return nil
        }
        logger.notice("Trackpad opened")
        self.devices = list
        self.device = device

        let size = Self.surfaceSize(of: device)
        return Trackpad(deviceID: VPDeviceGetID(device), aspect: size.width / max(size.height, 1))
    }

    func stop() {
        guard let device else { return }
        VPDeviceUnregisterCallback(device, contactCallback)
        VPDeviceStop(device)
        self.device = nil
        devices = nil
    }

    private static func surfaceSize(of device: MTDeviceRef) -> (width: Float, height: Float) {
        var width: Int32 = 0
        var height: Int32 = 0
        VPDeviceGetSurfaceSize(device, &width, &height)
        return (Float(width), Float(height))
    }
}
