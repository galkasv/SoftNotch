import AppKit
import CoreWLAN
import Foundation
import IOBluetooth
import SwiftUI
import SystemConfiguration

@MainActor
public final class PowerAndConnectivityService: NSObject, ConnectivityMonitoring, CWEventDelegate {
    public var onAlert: ((TemporaryAlertItem) -> Void)?

    private let wifiClient = CWWiFiClient.shared()
    private var lastSSID: String?
    private var lastWifiConnected: Bool?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var btNotification: IOBluetoothUserNotification?
    private var vpnTimer: Timer?
    private var lastVPNConnected: Bool?

    public override init() {
        super.init()
    }

    public func start() {
        // Wi-Fi monitoring
        lastSSID = wifiClient.interface()?.ssid()
        lastWifiConnected = lastSSID != nil
        wifiClient.delegate = self
        try? wifiClient.startMonitoringEvent(with: .ssidDidChange)
        try? wifiClient.startMonitoringEvent(with: .powerDidChange)

        // External drives mounted
        let nc = NSWorkspace.shared.notificationCenter
        let mountObs = nc.addObserver(forName: NSWorkspace.didMountNotification, object: nil, queue: .main) { [weak self] note in
            guard let url = note.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL else { return }
            let name = (try? url.resourceValues(forKeys: [.volumeLocalizedNameKey]))?.volumeLocalizedName ?? url.lastPathComponent
            Task { @MainActor in
                self?.onAlert?(
                    TemporaryAlertItem(
                        id: "drive-\(name)",
                        kind: .externalDrive(volumeName: name),
                        duration: 2.2,
                        glow: .connectivity(Color(red: 0.38, green: 0.78, blue: 1.0))
                    )
                )
            }
        }
        workspaceObservers.append(mountObs)

        // Bluetooth connect notifications
        btNotification = IOBluetoothDevice.register(forConnectNotifications: self, selector: #selector(bluetoothDeviceConnected(_:device:)))

        // Lightweight VPN polling
        vpnTimer = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkVPNChange()
            }
        }
        vpnTimer?.tolerance = 1.0
        if let vpnTimer {
            RunLoop.main.add(vpnTimer, forMode: .common)
        }
    }

    public func stop() {
        try? wifiClient.stopMonitoringAllEvents()
        wifiClient.delegate = nil
        let nc = NSWorkspace.shared.notificationCenter
        workspaceObservers.forEach { nc.removeObserver($0) }
        workspaceObservers.removeAll()
        btNotification?.unregister()
        btNotification = nil
        vpnTimer?.invalidate()
        vpnTimer = nil
    }

    // MARK: - CWEventDelegate

    nonisolated public func ssidDidChangeForWiFiInterface(withName interfaceName: String) {
        Task { @MainActor in
            let ssid = wifiClient.interface(withName: interfaceName)?.ssid()
            let connected = ssid != nil
            guard ssid != lastSSID || connected != lastWifiConnected else { return }
            lastSSID = ssid
            lastWifiConnected = connected
            onAlert?(
                TemporaryAlertItem(
                    id: "wifi-status",
                    kind: .wifi(connected: connected, networkName: ssid),
                    duration: 2.2,
                    glow: .connectivity(connected ? Color(red: 0.25, green: 0.78, blue: 1.0) : .orange)
                )
            )
        }
    }

    @objc private func bluetoothDeviceConnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        let name = device.name ?? "Bluetooth"
        Task { @MainActor in
            onAlert?(
                TemporaryAlertItem(
                    id: "bt-\(name)",
                    kind: .bluetooth(deviceName: name, batteryPercent: nil),
                    duration: 2.4,
                    glow: .connectivity(Color(red: 0.28, green: 0.60, blue: 1.0))
                )
            )
        }
    }

    private func checkVPNChange() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var connected = false
            var vpnName = "VPN"
            if let prefs = SCPreferencesCreate(nil, "SoftNotch" as CFString, nil),
               let services = SCNetworkServiceCopyAll(prefs) as? [SCNetworkService] {
                for service in services {
                    guard let sid = SCNetworkServiceGetServiceID(service),
                          let conn = SCNetworkConnectionCreateWithServiceID(nil, sid, nil, nil) else { continue }
                    if SCNetworkConnectionGetStatus(conn) == .connected {
                        connected = true
                        vpnName = (SCNetworkServiceGetName(service) as String?) ?? "VPN"
                        break
                    }
                }
            }
            DispatchQueue.main.async {
                guard let self else { return }
                if let prev = self.lastVPNConnected, prev != connected {
                    self.onAlert?(
                        TemporaryAlertItem(
                            id: "vpn-status",
                            kind: .vpn(connected: connected, name: vpnName),
                            duration: 2.2,
                            glow: .connectivity(connected ? .green : .gray)
                        )
                    )
                }
                self.lastVPNConnected = connected
            }
        }
    }
}
