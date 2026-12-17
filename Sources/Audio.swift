import Combine
import CoreAudio
import Foundation

@MainActor
final class Audio: ObservableObject {
    @Published private(set) var device = ""
    @Published private(set) var volume: Float?
    @Published private(set) var isHeadphones = false
    @Published private(set) var canSetVolume = false

    @Published private(set) var volumeError = false

    private var timer: Timer?
    private var outputDevice = AudioObjectID(kAudioObjectUnknown)
    private var volumeChannels: [AudioObjectPropertyElement] = []

    func setVolume(_ value: Float) {
        guard value.isFinite else { return }
        let previous = outputDevice
        refresh()
        guard canSetVolume, previous == outputDevice else { return }
        volumeError = false
        defer { refresh() }
        var level = min(1, max(0, value))
        for channel in volumeChannels {
            var address = volumeAddress(channel)
            if AudioObjectSetPropertyData(
                outputDevice, &address, 0, nil,
                UInt32(MemoryLayout<Float>.size), &level) != noErr
            {
                volumeError = true
                return
            }
        }
        let muted: UInt32? = read(outputDevice, kAudioDevicePropertyMute, output: true)
        if level > 0 && muted == 1 {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            var unmuted: UInt32 = 0
            volumeError =
                AudioObjectSetPropertyData(
                    outputDevice, &address, 0, nil,
                    UInt32(MemoryLayout<UInt32>.size), &unmuted) != noErr
        }
    }

    private func volumeAddress(_ channel: AudioObjectPropertyElement) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput, mElement: channel)
    }

    func start() {
        guard timer == nil else { return }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refresh() }
        }
        timer?.tolerance = 0.3
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func refresh() {
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard let output: UInt32 = read(system, kAudioHardwarePropertyDefaultOutputDevice),
            output != kAudioObjectUnknown
        else {
            device = ""
            volume = nil
            isHeadphones = false
            canSetVolume = false
            outputDevice = AudioObjectID(kAudioObjectUnknown)
            volumeChannels = []
            return
        }
        if outputDevice != output { configure(output) }
        let previous = volume
        let muted: UInt32? = read(output, kAudioDevicePropertyMute, output: true)
        if muted == 1 {
            if previous != 0 { volume = 0 }
        } else if let master: Float = read(output, kAudioDevicePropertyVolumeScalar, output: true) {
            if previous != master { volume = min(1, max(0, master)) }
        } else {
            // Some output devices expose only per-channel volume controls.
            let left: Float? = read(output, kAudioDevicePropertyVolumeScalar, output: true, channel: 1)
            let right: Float? = read(output, kAudioDevicePropertyVolumeScalar, output: true, channel: 2)
            if let left, let right {
                let value = min(1, max(0, (left + right) / 2))
                if previous != value { volume = value }
            } else {
                volume = nil
            }
        }
    }

    private func configure(_ output: AudioObjectID) {
        volumeError = false
        outputDevice = output
        volumeChannels = [kAudioObjectPropertyElementMain, 1, 2].filter { channel in
            var address = volumeAddress(channel)
            var settable = DarwinBoolean(false)
            return AudioObjectIsPropertySettable(output, &address, &settable) == noErr
                && settable.boolValue
        }
        if volumeChannels.contains(kAudioObjectPropertyElementMain) {
            volumeChannels = [kAudioObjectPropertyElementMain]
        } else if volumeChannels != [1, 2] {
            volumeChannels = []
        }
        canSetVolume = !volumeChannels.isEmpty

        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue: name))
        if AudioObjectGetPropertyData(output, &address, 0, nil, &size, &name) == noErr {
            device = name?.takeRetainedValue() as String? ?? ""
        } else {
            device = ""
        }

        let source: UInt32? = read(output, kAudioDevicePropertyDataSource, output: true)
        isHeadphones =
            source == 0x6864_706E || device.localizedCaseInsensitiveContains("AirPods")
            || device.localizedCaseInsensitiveContains("headphone")
    }

    private func read<T: Numeric>(
        _ object: AudioObjectID,
        _ selector: AudioObjectPropertySelector,
        output: Bool = false,
        channel: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
    ) -> T? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: output ? kAudioDevicePropertyScopeOutput : kAudioObjectPropertyScopeGlobal,
            mElement: channel
        )
        var value: T = 0
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutableBytes(of: &value) { buffer in
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, buffer.baseAddress!)
        }
        return status == noErr && size == MemoryLayout<T>.size ? value : nil
    }
}
