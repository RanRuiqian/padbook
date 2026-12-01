// padbook — app entry: menu bar item, first-run setup guide, upgrades, screenshot mode.
import SwiftUI
import AppKit

@main
struct PadbookApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    var body: some Scene {
        MenuBarExtra {
            ContentView().environmentObject(delegate.model)
        } label: {
            MenuLabel().environmentObject(delegate.model)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    static var shared: AppDelegate?
    let snapshotDir: String?
    let model: Model
    private var wizardWindow: NSWindow?
    private var keep: [NSWindow] = []

    override init() {
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--snapshot") { snapshotDir = i + 1 < a.count ? a[i + 1] : NSTemporaryDirectory() } else { snapshotDir = nil }
        model = Model(preview: snapshotDir != nil)
        super.init()
        AppDelegate.shared = self
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        if let dir = snapshotDir { runSnapshots(dir); return }
        // Only one copy at a time (the login item and a manual double-click must not both run).
        let me = NSRunningApplication.current
        if NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "com.padbook.app")
            .contains(where: { $0 != me }) { exit(0) }
        applySystemAppearance()
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main) { _ in applySystemAppearance() }
        if Installer.needsUpgrade {
            // New version opened: refresh the engine quietly. A new padkeys binary needs Input Monitoring again.
            DispatchQueue.global().async {
                _ = Installer.install()
                DispatchQueue.main.async { if Installer.hotkeysOn { self.showWizard(page: 3) } }
            }
        } else if !Installer.isInstalled {
            showWizard()
        }
    }

    func showWizard(page: Int = 0) {
        if let w = wizardWindow { w.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return }
        let host = NSHostingView(rootView: WizardView(page: page).environmentObject(model))
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 520), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        w.title = L("padbook 设置向导", "padbook setup")
        w.contentView = host
        w.isReleasedWhenClosed = false
        w.center()
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { [weak self] _ in self?.wizardWindow = nil }
        wizardWindow = w
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    func closeWizard() { wizardWindow?.close(); wizardWindow = nil }

    // MARK: Screenshot mode: `padbook --snapshot <dir>` renders every screen with demo data, then quits.
    private func runSnapshots(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        model.loadDemo()
        var jobs: [(String, String, AnyView, NSAppearance.Name)] = []
        for lang in ["en", "zh"] {
            for p in 0..<5 { jobs.append((lang, "wizard-\(p)", AnyView(WizardView(page: p).environmentObject(model)), .aqua)) }
            for t in 0..<5 { jobs.append((lang, "panel-\(t)", AnyView(ContentView(initialTab: t).environmentObject(model)), .aqua)) }
            jobs.append((lang, "panel-0-dark", AnyView(ContentView(initialTab: 0).environmentObject(model)), .darkAqua))
            jobs.append((lang, "how-to-open", AnyView(GatekeeperArt()), .aqua))
            jobs.append((lang, "menubar", AnyView(MenuLabel().environmentObject(model).padding(6).background(Color(nsColor: .windowBackgroundColor))), .aqua))
        }
        render(jobs, 0, dir)
    }
    private func render(_ jobs: [(String, String, AnyView, NSAppearance.Name)], _ i: Int, _ dir: String) {
        if i >= jobs.count { exit(0) }
        let j = jobs[i]
        forceLang = j.0
        let host = NSHostingView(rootView: j.2)
        let size = host.fittingSize
        host.frame = NSRect(x: 0, y: 0, width: max(size.width, 40), height: max(size.height, 20))
        let w = NSWindow(contentRect: NSRect(x: -10000, y: -10000, width: host.frame.width, height: host.frame.height), styleMask: [.borderless], backing: .buffered, defer: false)
        w.appearance = NSAppearance(named: j.3)
        w.contentView = host
        w.orderBack(nil)
        keep.append(w)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            host.layoutSubtreeIfNeeded()
            if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                host.cacheDisplay(in: host.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/\(j.1)-\(j.0).png"))
            }
            w.orderOut(nil)
            self.render(jobs, i + 1, dir)
        }
    }
}

extension Model {
    // Demo state for screenshots (no system calls).
    func loadDemo() {
        var n = Snapshot()
        n.installed = true; n.connected = true; n.name = "iPad Air 13-inch (M3)"; n.onUSB = true; n.mode = "wired"; n.armed = true
        n.listed = ["iPad Air 13-inch (M3)"]; n.keysGranted = true
        s = n
        let run = SvcInfo(loaded: true, state: "running", pid: "1", runs: 1, lastExit: nil)
        services = [SVC_WATCH: run, SVC_VD: run, SVC_KEYS: run, SVC_CONNECT: run]
        connectedSince = Date().addingTimeInterval(-42 * 60)
        lastCheck = Date()
        let G0 = L("组合键程序", "Shortcut helper"), G1 = L("三键休眠", "Sleep shortcut"), G2 = L("三键无线随航", "Wireless shortcut")
        checks = [
            CheckItem(group: G0, name: "padkeys", level: .ok, detail: L("运行中", "running")),
            CheckItem(group: G0, name: L("输入监控", "Input Monitoring"), level: .ok, detail: L("已授权，能读到键盘", "granted, keyboard readable")),
            CheckItem(group: G1, name: L("组合键", "Keys"), level: .ok, detail: L("删除 + \\ + ] · 0.1 s", "Delete + \\ + ] · 0.1 s")),
            CheckItem(group: G2, name: L("组合键", "Keys"), level: .ok, detail: L("删除 + = + - · 0.1 s", "Delete + = + - · 0.1 s")),
            CheckItem(group: G1, name: L("系统睡眠", "System sleep"), level: .ok, detail: L("允许", "allowed")),
            CheckItem(group: G2, name: L("iPad 可见", "iPad visible"), level: .ok, detail: "iPad Air 13-inch (M3)"),
        ]
        let t = Date()
        func ll(_ i: Int, _ ago: Double, _ src: String, _ text: String) -> LogLine {
            LogLine(id: i, date: t.addingTimeInterval(-ago), src: src, text: text, problem: isProblem(text))
        }
        checkLines = [ll(0, 3600, "check", "[startup] ✅ both shortcuts OK (15 checks)"), ll(1, 1800, "check", "[scheduled] ✅ both shortcuts OK (15 checks)"),
                      ll(2, 700, "check", "[stability] fluctuation detected (1 drop(s)/failure(s) in 30 min), re-checking every 30 s"),
                      ll(3, 670, "check", "[stability] 30 s re-check passed, stable again"), ll(4, 60, "check", "[scheduled] ✅ both shortcuts OK (15 checks)")]
        logLines = [ll(0, 2600, "engine", "watcher started"), ll(1, 2590, "display", "placeholder display created"),
                    ll(2, 2580, "engine", "request-connect rc=0 connected: iPad Air 13-inch (M3) (wired)"),
                    ll(3, 700, "engine", "wireless fallback failed rc=4 TimedOut"), ll(4, 660, "engine", "switched back to wired")]
    }
}
