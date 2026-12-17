// StorageWidget — a storage bar that sits in the menu bar, right next to the notch (camera).
// Build: ./build.sh
import SwiftUI
import AppKit
import ServiceManagement

// MARK: - Model

struct DiskInfo {
    var total: Int64 = 0
    var available: Int64 = 0
    var used: Int64 { max(total - available, 0) }
    var fraction: Double { total > 0 ? Double(used) / Double(total) : 0 }
}

@MainActor
final class StorageModel: ObservableObject {
    @Published var disk = DiskInfo()
    @Published var volumeName = "mac"
    private var timer: Timer?

    init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func refresh() {
        let url = URL(fileURLWithPath: "/")
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
        ]
        guard let v = try? url.resourceValues(forKeys: keys) else { return }
        let total = Int64(v.volumeTotalCapacity ?? 0)
        // "Important usage" matches what Finder / System Settings report (includes purgeable space).
        let avail = v.volumeAvailableCapacityForImportantUsage ?? Int64(v.volumeAvailableCapacity ?? 0)
        disk = DiskInfo(total: total, available: avail)
    }
}

func fmt(_ bytes: Int64) -> String {
    let f = ByteCountFormatter()
    f.countStyle = .decimal   // same units as Finder
    f.allowedUnits = [.useGB, .useTB]
    return f.string(fromByteCount: bytes)
}

// MARK: - View

/// Lets the SwiftUI view resize its window horizontally.
final class WindowRef { weak var window: NSWindow? }

let minWidth: CGFloat = 120
let defaultWidth: CGFloat = 220
let gapFromNotch: CGFloat = 8
let widthKey = "StorageWidgetWidth"

struct WidgetView: View {
    @ObservedObject var model: StorageModel
    let windowRef: WindowRef
    let maxWidth: CGFloat
    @State private var dragStart: (mouseX: CGFloat, width: CGFloat)?
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var barColor: Color {
        switch model.disk.fraction {
        case ..<0.75: return .green
        case ..<0.9:  return .orange
        default:      return .red
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(model.volumeName)
                .font(.system(size: 12, weight: .semibold))
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.18))
                    Capsule()
                        .fill(barColor.gradient)
                        .frame(width: max(geo.size.width * model.disk.fraction, 6))
                        .animation(.easeInOut(duration: 0.6), value: model.disk.fraction)
                }
                .frame(height: 8)
                .frame(maxHeight: .infinity)
            }
            Text("\(Int((model.disk.fraction * 100).rounded()))%")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .help("mac — \(fmt(model.disk.available)) free, \(fmt(model.disk.used)) of \(fmt(model.disk.total)) used")
        .overlay(alignment: .trailing) { resizeHandle }
        .contextMenu {
            Text("\(fmt(model.disk.available)) free of \(fmt(model.disk.total))")
            Divider()
            Button("Refresh") { model.refresh() }
            Button("Open Storage Settings") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.settings.Storage")!)
            }
            Toggle("Launch at Login", isOn: Binding(
                get: { launchAtLogin },
                set: { on in
                    do {
                        if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    } catch { NSLog("Launch at login failed: \(error)") }
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                }))
            Divider()
            Button("Quit Storage Widget") { NSApp.terminate(nil) }
        }
    }

    /// Invisible strip on the right edge: drag it to make the bar longer or shorter.
    var resizeHandle: some View {
        Color.clear
            .frame(width: 8)
            .contentShape(Rectangle())
            .onHover { inside in
                if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard let win = windowRef.window else { return }
                        let mouseX = NSEvent.mouseLocation.x
                        if dragStart == nil { dragStart = (mouseX, win.frame.width) }
                        guard let start = dragStart else { return }
                        var f = win.frame
                        f.size.width = min(max(start.width + mouseX - start.mouseX, minWidth), maxWidth)
                        win.setFrame(f, display: true)
                    }
                    .onEnded { _ in
                        dragStart = nil
                        if let w = windowRef.window?.frame.width {
                            UserDefaults.standard.set(Double(w), forKey: widthKey)
                        }
                    }
            )
    }
}

// MARK: - App / window

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    let model = MainActor.assumeIsolated { StorageModel() }
    let windowRef = WindowRef()

    /// The menu-bar area just right of the notch (or top-centre on screens without one).
    func slot(on screen: NSScreen) -> (x: CGFloat, y: CGFloat, height: CGFloat, maxWidth: CGFloat) {
        let menuBarH = max(screen.frame.maxY - screen.visibleFrame.maxY, 24)
        if let right = screen.auxiliaryTopRightArea {
            return (right.minX + gapFromNotch, right.minY, right.height, right.width / 2)
        }
        return (screen.frame.midX + 100, screen.frame.maxY - menuBarH, menuBarH, screen.frame.width / 4)
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        let screen = NSScreen.screens.first { $0.auxiliaryTopRightArea != nil } ?? NSScreen.main!
        let s = slot(on: screen)
        let saved = CGFloat(UserDefaults.standard.double(forKey: widthKey))
        let width = min(max(saved > 0 ? saved : defaultWidth, minWidth), s.maxWidth)

        let host = NSHostingView(rootView: WidgetView(model: model, windowRef: windowRef, maxWidth: s.maxWidth))
        host.sizingOptions = []   // let the window decide the size, not SwiftUI
        let frame = NSRect(x: s.x, y: s.y, width: width, height: s.height)

        window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        windowRef.window = window
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.isMovable = false
        // Draw on top of the menu bar, on every Space (and next to full-screen apps).
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        window.setFrame(frame, display: true)
        window.orderFrontRegardless()
    }
}

@main
struct Main {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)   // no Dock icon
        app.run()
    }
}
