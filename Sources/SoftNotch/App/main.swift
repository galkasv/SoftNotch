import AppKit
import SoftNotchCore

let args = CommandLine.arguments
if args.contains("--version") {
    print("SoftNotch 1.0.0")
    exit(0)
}

if args.contains("--check-smc") {
    let smc = SMCReader()
    if let temp = smc.readPrimaryTemperature() {
        print(String(format: "SMC temperature: %.1f°C", temp))
    } else {
        print("SMC temperature unavailable")
    }
    exit(0)
}

if let idx = args.firstIndex(of: "--render-previews") {
    let outDir = args.count > idx + 1 ? args[idx + 1] : "docs/screenshots"
    _ = NSApplication.shared
    MainActor.assumeIsolated {
        PreviewRenderer.renderAll(to: outDir)
    }
    exit(0)
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.run()
