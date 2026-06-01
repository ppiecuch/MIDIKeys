import AudioToolbox
import CoreAudio
import Foundation

// MARK: - AudioActions

enum AudioActions {

    // MARK: Volume

    static func getVolume() -> Float {
        guard let device = defaultOutputDevice() else { return 0 }
        return masterVolume(for: device) ?? channelVolume(for: device, channel: 1) ?? 0
    }

    static func setVolume(_ volume: Float) {
        let clamped = max(0, min(1, volume))
        guard let device = defaultOutputDevice() else { return }

        // Try master channel first, fall back to L+R
        if !setMasterVolume(clamped, for: device) {
            setChannelVolume(clamped, for: device, channel: 1)
            setChannelVolume(clamped, for: device, channel: 2)
        }
    }

    static func adjustVolume(by step: Float) {
        setVolume(getVolume() + step)
    }

    // MARK: Mute

    static func getMute() -> Bool {
        guard let device = defaultOutputDevice() else { return false }
        var mute: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &mute)
        return mute != 0
    }

    static func setMute(_ muted: Bool) {
        guard let device = defaultOutputDevice() else { return }
        var mute: UInt32 = muted ? 1 : 0
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
        let size = UInt32(MemoryLayout<UInt32>.size)
        AudioObjectSetPropertyData(device, &addr, 0, nil, size, &mute)
    }

    static func toggleMute() {
        setMute(!getMute())
    }

    // MARK: - Private helpers

    private static func defaultOutputDevice() -> AudioDeviceID? {
        var deviceID = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),
                                                &addr, 0, nil, &size, &deviceID)
        guard status == noErr, deviceID != kAudioObjectUnknown else { return nil }
        return deviceID
    }

    private static func masterVolume(for device: AudioDeviceID) -> Float? {
        var volume: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &volume) == noErr
        else { return nil }
        return volume
    }

    @discardableResult
    private static func setMasterVolume(_ volume: Float, for device: AudioDeviceID) -> Bool {
        var vol = volume
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
        let size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectSetPropertyData(device, &addr, 0, nil, size, &vol) == noErr
    }

    private static func channelVolume(for device: AudioDeviceID, channel: UInt32) -> Float? {
        var volume: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: channel)
        guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &volume) == noErr
        else { return nil }
        return volume
    }

    private static func setChannelVolume(_ volume: Float, for device: AudioDeviceID, channel: UInt32) {
        var vol = volume
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: channel)
        let size = UInt32(MemoryLayout<Float32>.size)
        AudioObjectSetPropertyData(device, &addr, 0, nil, size, &vol)
    }
}
