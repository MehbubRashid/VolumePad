import CPrivateAPIs
import Foundation
import VolumePadCore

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
            return nil
        }

        frameHandler = onFrame
        VPDeviceRegisterCallback(device, contactCallback)
        guard VPDeviceStart(device) == 0 else {
            VPDeviceUnregisterCallback(device, contactCallback)
            frameHandler = nil
            return nil
        }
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
