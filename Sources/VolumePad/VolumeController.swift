import AudioToolbox
import CoreAudio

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

    private static func defaultOutputDevice() -> AudioObjectID {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        return read(&address, from: AudioObjectID(kAudioObjectSystemObject)) ?? AudioObjectID(kAudioObjectUnknown)
    }

    private static func read<Value>(_ address: inout AudioObjectPropertyAddress, from object: AudioObjectID) -> Value? {
        guard AudioObjectHasProperty(object, &address) else { return nil }
        var size = UInt32(MemoryLayout<Value>.size)
        let storage = UnsafeMutablePointer<Value>.allocate(capacity: 1)
        defer { storage.deallocate() }
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, storage) == noErr else { return nil }
        return storage.pointee
    }

    private static func write<Value>(_ value: Value, to address: inout AudioObjectPropertyAddress, of object: AudioObjectID) {
        guard AudioObjectHasProperty(object, &address) else { return }
        withUnsafeBytes(of: value) { bytes in
            _ = AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(bytes.count), bytes.baseAddress!)
        }
    }
}
