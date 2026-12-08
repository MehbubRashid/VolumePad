import AudioToolbox
import CoreAudio
import Dispatch
import VolumePadCore
import os

private let logger = Logger(subsystem: "com.rabu.VolumePad", category: "audio")

/// Reads and sets the system output volume.
final class VolumeController: LevelControl {
    private static var volumeAddress = AudioObjectPropertyAddress(
        mSelector: AudioObjectPropertySelector(kAudioHardwareServiceDeviceProperty_VirtualMainVolume),
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)

    private static var muteAddress = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)

    private let queue = DispatchQueue(label: "VolumePad.audio", qos: .userInitiated)
    private let latest = LatestLevel()

    // Confined to `queue`.
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var isMuted = false

    /// Latches the current output device and returns its level, which is 0 if it's muted.
    /// Returns nil for devices with no software volume, such as most HDMI and DisplayPort outputs.
    func beginSlide() -> Float? {
        queue.sync {
            device = Self.defaultOutputDevice()
            var settable: DarwinBoolean = false
            guard
                device != kAudioObjectUnknown,
                AudioObjectIsPropertySettable(device, &Self.volumeAddress, &settable) == noErr,
                settable.boolValue,
                let volume: Float32 = Self.read(&Self.volumeAddress, from: device)
            else {
                device = AudioObjectID(kAudioObjectUnknown)
                return nil
            }
            let mute: UInt32? = Self.read(&Self.muteAddress, from: device)
            isMuted = mute == 1
            return isMuted ? 0 : volume
        }
    }

    func set(_ level: Float) {
        latest.submit(level, on: queue) { [self] in apply($0) }
    }

    private func apply(_ level: Float) {
        guard device != kAudioObjectUnknown else { return }
        Self.write(Float32(level), to: &Self.volumeAddress, of: device)
        let shouldMute = level <= 0
        if shouldMute != isMuted {
            Self.write(UInt32(shouldMute ? 1 : 0), to: &Self.muteAddress, of: device)
            isMuted = shouldMute
        }
    }

    fileprivate static let defaultOutputAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)

    fileprivate static func defaultOutputDevice() -> AudioObjectID {
        var address = defaultOutputAddress
        return read(&address, from: AudioObjectID(kAudioObjectSystemObject)) ?? AudioObjectID(kAudioObjectUnknown)
    }

    fileprivate static func read<Value>(_ address: inout AudioObjectPropertyAddress, from object: AudioObjectID) -> Value? {
        guard AudioObjectHasProperty(object, &address) else { return nil }
        var size = UInt32(MemoryLayout<Value>.size)
        let storage = UnsafeMutablePointer<Value>.allocate(capacity: 1)
        defer { storage.deallocate() }
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, storage) == noErr else { return nil }
        return storage.pointee
    }

    @discardableResult
    fileprivate static func write<Value>(_ value: Value, to address: inout AudioObjectPropertyAddress, of object: AudioObjectID) -> Bool {
        guard AudioObjectHasProperty(object, &address) else { return false }
        return withUnsafeBytes(of: value) { bytes in
            AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(bytes.count), bytes.baseAddress!) == noErr
        }
    }
}

/// The output that sound plays through, for muting while the lid is closed. Used on the main thread.
struct SystemOutputs: OutputMuting {
    // Its own copy rather than VolumeController's, which the audio queue passes around during slides.
    private static let muteAddress = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)

    var currentOutput: AudioObjectID? {
        let device = VolumeController.defaultOutputDevice()
        return device == kAudioObjectUnknown ? nil : device
    }

    /// Nil for devices with no mute, such as most HDMI and DisplayPort outputs.
    func isMuted(_ device: AudioObjectID) -> Bool? {
        var address = Self.muteAddress
        var settable: DarwinBoolean = false
        guard
            AudioObjectHasProperty(device, &address),
            AudioObjectIsPropertySettable(device, &address, &settable) == noErr,
            settable.boolValue,
            let mute: UInt32 = VolumeController.read(&address, from: device)
        else { return nil }
        return mute != 0
    }

    func setMuted(_ muted: Bool, _ device: AudioObjectID) -> Bool {
        var address = Self.muteAddress
        let changed = VolumeController.write(UInt32(muted ? 1 : 0), to: &address, of: device)
        if changed {
            logger.notice("\(muted ? "Muted" : "Unmuted", privacy: .public) \(Self.name(of: device), privacy: .public)")
        } else {
            logger.error("Couldn't \(muted ? "mute" : "unmute", privacy: .public) \(Self.name(of: device), privacy: .public)")
        }
        return changed
    }

    /// Calls `handler` on the main thread whenever sound moves to a different output.
    static func observeCurrentOutput(_ handler: @escaping () -> Void) {
        var address = VolumeController.defaultOutputAddress
        let status = AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main) { _, _ in
            handler()
        }
        if status != noErr {
            logger.error("Couldn't watch for output changes: \(status)")
        }
    }

    private static func name(of device: AudioObjectID) -> String {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &name) == noErr, let name else {
            return "output \(device)"
        }
        return name.takeRetainedValue() as String
    }
}
