import AppKit
import ApplicationServices
import AudioToolbox
import CoreAudio
import CoreGraphics
import Foundation

@MainActor
public final class HardwareHUDMonitor: HardwareHUDMonitoring {
    public var onEvent: ((HardwareHUDKeyEvent) -> Void)?

    public var isAccessibilityGranted: Bool { AXIsProcessTrusted() }

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var watchdogTimer: Timer?
    private var interceptEnabled = true

    private typealias DSGetBrightnessFn = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias DSSetBrightnessFn = @convention(c) (UInt32, Float) -> Int32
    private var dsGetBrightness: DSGetBrightnessFn?
    private var dsSetBrightness: DSSetBrightnessFn?

    // NX_KEYTYPE constants from IOKit/hidsystem/ev_keymap.h
    private enum KeyCode {
        static let soundUp: Int32 = 0
        static let soundDown: Int32 = 1
        static let brightnessUp: Int32 = 2
        static let brightnessDown: Int32 = 3
        static let mute: Int32 = 7
        static let keyboardIllumUp: Int32 = 21
        static let keyboardIllumDown: Int32 = 22
    }

    public init() {
        if let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW) {
            dsGetBrightness = dlsym(handle, "DisplayServicesGetBrightness").map { unsafeBitCast($0, to: DSGetBrightnessFn.self) }
            dsSetBrightness = dlsym(handle, "DisplayServicesSetBrightness").map { unsafeBitCast($0, to: DSSetBrightnessFn.self) }
        }
    }

    public func start(intercept: Bool) {
        interceptEnabled = intercept
        if intercept {
            installTapIfTrusted()
        }
        if watchdogTimer == nil {
            let t = Timer(timeInterval: 3.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.ensureTapAlive()
                }
            }
            t.tolerance = 0.5
            RunLoop.main.add(t, forMode: .common)
            watchdogTimer = t
        }
    }

    public func stop() {
        watchdogTimer?.invalidate()
        watchdogTimer = nil
        removeTap()
    }

    public func setInterceptEnabled(_ enabled: Bool) {
        interceptEnabled = enabled
        if enabled {
            installTapIfTrusted()
        } else {
            removeTap()
        }
    }

    public func requestAccessibilityPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func ensureTapAlive() {
        guard interceptEnabled else { return }
        if let tap = eventTap {
            if !CGEvent.tapIsEnabled(tap: tap) {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
        } else {
            installTapIfTrusted()
        }
    }

    private func installTapIfTrusted() {
        guard eventTap == nil, AXIsProcessTrusted() else { return }
        let mask = CGEventMask(1) << 14 // NX_SYSDEFINED
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let monitor = Unmanaged<HardwareHUDMonitor>.fromOpaque(refcon).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let tap = monitor.eventTap {
                        CGEvent.tapEnable(tap: tap, enable: true)
                    }
                    return Unmanaged.passUnretained(event)
                }
                let consumed = MainActor.assumeIsolated {
                    monitor.handleSystemDefinedEvent(event)
                }
                return consumed ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: userInfo
        ) else { return }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        eventTap = port
        runLoopSource = source
    }

    private func removeTap() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    private func handleSystemDefinedEvent(_ cgEvent: CGEvent) -> Bool {
        guard interceptEnabled, let nsEvent = NSEvent(cgEvent: cgEvent), nsEvent.type == .systemDefined, nsEvent.subtype.rawValue == 8 else {
            return false
        }
        let data1 = nsEvent.data1
        let keyCode = Int32((data1 & 0xFFFF_0000) >> 16)
        let keyFlags = data1 & 0x0000_FFFF
        let keyState = ((keyFlags & 0xFF00) >> 8)
        let isKeyDown = (keyState == 0x0A)
        let isRepeat = (keyFlags & 0x1) != 0

        guard isKeyDown || isRepeat else {
            return [KeyCode.soundUp, KeyCode.soundDown, KeyCode.mute, KeyCode.brightnessUp, KeyCode.brightnessDown].contains(keyCode)
        }

        let fineStep = nsEvent.modifierFlags.contains(.option) && nsEvent.modifierFlags.contains(.shift)
        let delta: Float = fineStep ? (1.0 / 64.0) : (1.0 / 16.0)

        switch keyCode {
        case KeyCode.soundUp:
            let (vol, muted) = adjustVolume(delta: delta)
            onEvent?(.volume(level: Double(vol), muted: muted))
            return true
        case KeyCode.soundDown:
            let (vol, muted) = adjustVolume(delta: -delta)
            onEvent?(.volume(level: Double(vol), muted: muted))
            return true
        case KeyCode.mute:
            let (vol, muted) = toggleMute()
            onEvent?(.volume(level: Double(vol), muted: muted))
            return true
        case KeyCode.brightnessUp:
            let level = adjustBrightness(delta: delta)
            onEvent?(.brightness(level: Double(level)))
            return true
        case KeyCode.brightnessDown:
            let level = adjustBrightness(delta: -delta)
            onEvent?(.brightness(level: Double(level)))
            return true
        default:
            return false
        }
    }

    // MARK: - Brightness & Audio Control

    private func adjustBrightness(delta: Float) -> Float {
        let displayID = CGMainDisplayID()
        var current: Float = 0.5
        _ = dsGetBrightness?(displayID, &current)
        let next = max(0.0, min(1.0, current + delta))
        _ = dsSetBrightness?(displayID, next)
        return next
    }

    private func defaultOutputDevice() -> AudioObjectID? {
        var deviceID = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
        return status == noErr && deviceID != kAudioObjectUnknown ? deviceID : nil
    }

    private func adjustVolume(delta: Float) -> (Float, Bool) {
        guard let device = defaultOutputDevice() else { return (0, false) }
        var volume: Float32 = 0.5
        var size = UInt32(MemoryLayout<Float32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &volume)
        let next = max(0.0, min(1.0, volume + delta))
        var mutableNext = next
        _ = AudioObjectSetPropertyData(device, &address, 0, nil, size, &mutableNext)
        if next > 0 { setMuted(false, device: device) }
        return (next, next <= 0.001)
    }

    private func toggleMute() -> (Float, Bool) {
        guard let device = defaultOutputDevice() else { return (0, true) }
        let mutedNow = getMuted(device: device)
        let nextMuted = !mutedNow
        setMuted(nextMuted, device: device)
        var volume: Float32 = 0.5
        var size = UInt32(MemoryLayout<Float32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &volume)
        return (nextMuted ? 0 : volume, nextMuted)
    }

    private func getMuted(device: AudioObjectID) -> Bool {
        var muted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &muted)
        return muted != 0
    }

    private func setMuted(_ muted: Bool, device: AudioObjectID) {
        var value: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectSetPropertyData(device, &address, 0, nil, size, &value)
    }
}
