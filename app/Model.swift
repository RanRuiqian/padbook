// padbook — app state: Sidecar status, stability re-check, periodic shortcut checks, actions.
import SwiftUI
import AppKit
import UserNotifications

enum Level: Int {
    case ok = 0, warn = 1, fail = 2
    var tone: Tone { self == .ok ? .good : (self == .warn ? .warn : .bad) }
}
struct CheckItem: Identifiable { let id = UUID(); let group: String; let name: String; let level: Level; let detail: String }

struct Snapshot {
    var installed = false
    var connected = false
    var name = ""
    var onUSB = false
    var mode = ""
    var armed = false
    var manual = ""
    var hold = false
    var sleeping = false
    var services: [String: SvcInfo]? = nil
    var logProblemTimes: [Date] = []
    var lastConnectAt: Date? = nil
    var listed: [String] = []
    var keysGranted: Bool? = nil
}

let keyNames: [Int: String] = [42: "Delete", 49: "\\", 48: "]", 47: "[", 46: "=", 45: "-", 40: "Return", 44: "Space"]
struct Hotkey {
    let keys: [Int]; let hold: String
    var keysText: String { keys.map { k in k == 42 ? L("删除", "Delete") : (keyNames[k] ?? "#\(k)") }.joined(separator: " + ") }
}
func parseHotkeys() -> [String: Hotkey] {
    var m: [String: Hotkey] = [:]
    for raw in (readText(D + "/hotkeys.conf") ?? "").components(separatedBy: "\n") {
        let line = raw.trimmingCharacters(in: .whitespaces)
        if line.isEmpty || line.hasPrefix("#") { continue }
        let p = line.components(separatedBy: "|")
        if p.count < 4 { continue }
        let ks = p[1].components(separatedBy: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        let hold = p[2].trimmingCharacters(in: .whitespaces)
        guard ks.count >= 2, Double(hold) != nil else { continue }
        m[p[0].trimmingCharacters(in: .whitespaces)] = Hotkey(keys: ks, hold: hold)
    }
    return m
}
func scriptCheck(_ p: String) -> (Level, String) {
    if !fileExists(p) { return (.fail, L("找不到 ", "Missing ") + p) }
    let r = sh("bash -n \(q(p))", timeout: 8)
    return r.rc == 0 ? (.ok, L("存在，语法正确", "present, syntax OK")) : (.fail, L("语法错误：", "syntax error: ") + String(r.out.prefix(160)))
}
// Has padkeys got Input Monitoring? nil = unknown (no log yet)
func keysPermission(_ lines: [String]) -> Bool? {
    let iRun = lines.lastIndex { $0.contains("padkeys running") }
    let iDeny = lines.lastIndex { $0.contains("no Input Monitoring") }
    if let d = iDeny, d > (iRun ?? -1) { return false }
    if let i = iRun { return firstMatch(lines[i], "open=(-?[0-9]+)") == "0" }
    return nil
}

final class Model: ObservableObject {
    @Published var s = Snapshot()
    @Published var services: [String: SvcInfo] = [:]
    @Published var drops: [Date] = []
    @Published var connectedSince: Date? = nil
    @Published var checks: [CheckItem] = []
    @Published var lastCheck: Date? = nil
    @Published var checking = false
    @Published var busy: String? = nil
    @Published var actionResult = ""
    @Published var logLines: [LogLine] = []
    @Published var checkLines: [LogLine] = []
    @Published var fluctuating = false
    @Published var recoveredAt: Date? = nil
    @Published var intervalMin: Int = 30 { didSet { UserDefaults.standard.set(intervalMin, forKey: "intervalMin") } }

    let preview: Bool
    private let work = DispatchQueue(label: "padbook.status")
    private let checkQ = DispatchQueue(label: "padbook.check")
    private let logQ = DispatchQueue(label: "padbook.logs")
    private var refreshing = false
    private var tick = 0
    private var prevConnected: Bool? = nil
    private var prevUSB = false
    private var prevMode = ""
    private var suppressUntil = Date().addingTimeInterval(20)
    private var prevRuns: Int? = nil
    private var lastHadFail = false
    private var wakeCheckAt: Date? = nil
    private let launchedAt = Date()
    private var timers: [Timer] = []
    private var clearedUpTo = Date.distantPast
    private var probeTimer: Timer? = nil
    private var probeDue = false

    init(preview: Bool = false) {
        self.preview = preview
        let v = UserDefaults.standard.integer(forKey: "intervalMin")
        intervalMin = [15, 30, 60, 120].contains(v) ? v : 30
        if preview { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        let t1 = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.refresh() }
        let t2 = Timer(timeInterval: 30, repeats: true) { [weak self] _ in self?.checkTick() }
        RunLoop.main.add(t1, forMode: .common); RunLoop.main.add(t2, forMode: .common)
        timers = [t1, t2]
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in self?.suppressUntil = .distantFuture }
        nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.suppressUntil = Date().addingTimeInterval(60); self?.wakeCheckAt = Date().addingTimeInterval(90)
            self?.prevConnected = nil; self?.connectedSince = nil
        }
        refresh(force: true)
        loadCheckLog()
    }

    // MARK: Status (every 5 s)
    func refresh(force: Bool = false) {
        if refreshing || preview { return }
        refreshing = true
        tick += 1
        let wantSvc = force || tick % 6 == 1 || services.isEmpty
        work.async {
            var n = Snapshot()
            n.installed = Installer.isInstalled
            if n.installed {
                let c = sh("\(q(D + "/sidecarctl")) connected", timeout: 8)
                n.connected = c.rc == 0
                n.name = n.connected ? (c.out.components(separatedBy: "\n").first ?? "") : ""
            }
            n.onUSB = sh("ioreg -p IOUSB -l -w0 | grep -q iPad", timeout: 8).rc == 0
            n.mode = readTrim(D + "/mode")
            n.armed = fileExists(D + "/armed")
            n.manual = readTrim(D + "/manual")
            n.hold = fileExists(D + "/hold")
            if let m = mtime(D + "/sleeping") { n.sleeping = Date().timeIntervalSince(m) < 45 }
            let cutoff = Date().addingTimeInterval(-1800)
            let toolLines = tailLines(TOOL_LOG, maxBytes: 60_000)
            n.lastConnectAt = toolLines.last(where: { (l: String) -> Bool in
                if l.contains("already connected") { return false }
                return l.contains("rc=0 connected") || l.contains("有线会话建立") || l.contains("已切回有线") || l.contains("无线备援已连上") || l.contains("检测到唤醒")
            }).flatMap { lineDate($0) }
            n.logProblemTimes = toolLines.compactMap { (l: String) -> Date? in
                guard let d = lineDate(l), d > cutoff else { return nil }
                return instabilityWords.contains(where: { l.contains($0) }) ? d : nil
            }
            n.keysGranted = keysPermission(tailLines(KEY_LOG, maxBytes: 100_000))
            if wantSvc {
                var m: [String: SvcInfo] = [:]
                for l in [SVC_WATCH, SVC_VD, SVC_KEYS, SVC_CONNECT] { m[l] = svc(l) }
                n.services = m
                if n.installed { n.listed = sh("\(q(D + "/sidecarctl")) devices", timeout: 10).out.components(separatedBy: "\n").filter { !$0.isEmpty } }
            }
            DispatchQueue.main.async { self.apply(n, wantSvc) }
        }
    }

    private func apply(_ n0: Snapshot, _ hadSvc: Bool) {
        refreshing = false
        var n = n0
        if !hadSvc { n.listed = s.listed }
        if fileExists(D + "/fake-drop") { try? FileManager.default.removeItem(atPath: D + "/fake-drop"); drops.append(Date()) }   // test hook
        let now = Date()
        if let p = prevConnected {
            if p && !n.connected {
                let unplugged = prevUSB && !n.onUSB
                let switching = prevMode == "wireless" && n.onUSB
                if now > suppressUntil && !n.hold && !n.sleeping && !unplugged && !switching { drops.append(now) }
                connectedSince = nil
            }
            if !p && n.connected { connectedSince = now }
        } else if n.connected {
            connectedSince = n.lastConnectAt ?? now
        }
        if n.connected, let t = n.lastConnectAt, let cs = connectedSince, t > cs { connectedSince = t }
        prevConnected = n.connected; prevUSB = n.onUSB; prevMode = n.mode
        drops.removeAll { now.timeIntervalSince($0) > 1800 }
        if let sv = n.services { services = sv }
        s = n
        updateFluctuation()
    }

    // MARK: Stability: after a drop/failure, re-check every 30 s; back to green after one quiet 30 s.
    var issueTimes: [Date] { drops + s.logProblemTimes }
    private func updateFluctuation() {
        let now = Date()
        if let li = issueTimes.max(), li > clearedUpTo, !fluctuating {
            fluctuating = true
            appendCheckLog([L("[稳定性] 检测到波动，30 分钟内 \(issueTimes.count) 次掉线或连接失败，开始每 30 秒复查",
                              "[stability] fluctuation detected (\(issueTimes.count) drop(s)/failure(s) in 30 min), re-checking every 30 s")])
            probeTimer?.invalidate()
            let t = Timer(timeInterval: 30, repeats: true) { [weak self] _ in self?.probeDue = true; self?.refresh() }
            RunLoop.main.add(t, forMode: .common); probeTimer = t
        }
        if probeDue {
            probeDue = false
            let quiet = (issueTimes.max() ?? .distantPast) <= now.addingTimeInterval(-29)
            if fluctuating && s.connected && !s.sleeping && quiet {
                fluctuating = false; recoveredAt = now; clearedUpTo = issueTimes.max() ?? now
                probeTimer?.invalidate(); probeTimer = nil
                appendCheckLog([L("[稳定性] 30 秒复查通过，恢复稳定", "[stability] 30 s re-check passed, stable again")])
            }
        }
    }

    // MARK: Display helpers
    var isWireless: Bool { s.connected && (s.mode == "wireless" || !s.onUSB) }
    var stability: (Tone, String) {
        if !s.connected { return (.idle, "—") }
        let k = issueTimes.count
        if fluctuating {
            return (k >= 3 ? .bad : .warn, L("有波动，每 30 秒复查中（30 分钟内 \(k) 次）", "Unstable — re-checking every 30 s (\(k) in 30 min)"))
        }
        if k == 0 { return (.good, L("稳定（30 分钟内没有掉线）", "Stable (no drops in 30 min)")) }
        let when = recoveredAt.map { hmFormatter.string(from: $0) } ?? ""
        return (.good, L("稳定（30 分钟内曾有 \(k) 次波动，\(when) 复查恢复）", "Stable (\(k) wobble(s) in 30 min, recovered \(when))"))
    }
    var headTone: Tone { (s.sleeping || !s.connected) ? .idle : stability.0 }
    var hasFail: Bool { checks.contains { $0.level == .fail } }
    var shortLink: String {
        if !s.installed { return L("未安装", "Setup") }
        if s.sleeping { return L("休眠", "Sleep") }
        if !s.connected { return s.hold ? L("键鼠", "KVM") : L("未连", "Off") }
        return isWireless ? L("无线", "Wi-Fi") : L("有线", "USB")
    }
    var menuTitle: String { shortLink + (hasFail ? " !" : "") }
    var linkText: String {
        if !s.installed { return L("还没安装", "Not set up yet") }
        if s.sleeping { return L("休眠中", "Sleeping") }
        if !s.connected { return s.hold ? L("已断开（键鼠模式）", "Disconnected (keyboard & mouse mode)") : L("未连接", "Not connected") }
        return isWireless ? L("无线随航", "Sidecar over Wi-Fi") : L("有线随航", "Sidecar over USB")
    }
    var modeText: String {
        if !s.installed { return L("打开设置向导完成安装", "Open the setup guide to finish installing") }
        if s.sleeping { return L("刚执行休眠，45 秒内不自动重连", "Going to sleep; no reconnect for 45 s") }
        if s.hold { return L("键鼠模式：插着线也不会自动连回（点「有线连接」恢复）", "Keyboard & mouse mode: stays disconnected even with the cable in (press Connect to undo)") }
        if s.manual == "pending" { return L("手动无线：正在连接", "Manual wireless: connecting") }
        if s.manual == "active" { return L("手动无线：插上数据线会自动切回有线", "Manual wireless: plugging in the cable switches back to wired") }
        if s.connected {
            if isWireless { return s.armed ? L("无线备援：插回数据线会自动切回有线", "Wireless fallback: plug the cable back in to return to wired") : L("无线", "Wireless") }
            let d = Installer.configValue("FALLBACK_DELAY") ?? "35"
            return s.armed ? L("有线 · 备援就绪（拔线后第 \(d) 秒无线重连一次）", "Wired · fallback ready (one wireless try \(d) s after unplugging)") : L("有线", "Wired")
        }
        if s.onUSB { return L("线已插上，等待自动连接", "Cable plugged in, connecting…") }
        if s.armed { return L("线已拔出，备援待命", "Cable unplugged, fallback waiting") }
        return L("插上数据线就会自动连接", "Plug the iPad in with a cable and it connects by itself")
    }
    var connectedForText: String {
        guard s.connected, let t = connectedSince else { return "—" }
        let mins = Int(Date().timeIntervalSince(t) / 60)
        let txt = mins < 60 ? L("\(mins) 分钟", "\(mins) min") : L("\(mins / 60) 小时 \(mins % 60) 分钟", "\(mins / 60) h \(mins % 60) min")
        return txt + L("（\(hmFormatter.string(from: t)) 起）", " (since \(hmFormatter.string(from: t)))")
    }
    var serviceItems: [(Tone, String)] {
        if services.isEmpty { return [(.idle, "…")] }
        var names: [(String, String)] = [(SVC_WATCH, L("监测", "Watcher")), (SVC_VD, L("垫底屏", "Placeholder"))]
        if Installer.hotkeysOn { names.append((SVC_KEYS, L("组合键", "Shortcuts"))) }
        return names.map { pair -> (Tone, String) in (services[pair.0]?.state == "running" ? Tone.good : Tone.bad, pair.1) }
    }
    var checkSummary: (Tone, String) {
        guard let t = lastCheck else { return (.idle, checking ? L("检测中…", "Checking…") : L("还没检测（启动 1.5 分钟后自动检测）", "Not checked yet (runs 1.5 min after start)")) }
        let f = checks.filter { $0.level == .fail }.count, w = checks.filter { $0.level == .warn }.count
        let when = L(" · \(hmFormatter.string(from: t)) 检测", " · checked \(hmFormatter.string(from: t))")
        if f > 0 { return (.bad, L("\(f) 个问题", "\(f) problem(s)") + when) }
        if w > 0 { return (.warn, L("\(w) 个提醒", "\(w) warning(s)") + when) }
        return (.good, L("两个组合键都正常", "Both shortcuts OK") + when)
    }

    // MARK: Periodic checks
    private func checkTick() {
        guard Installer.isInstalled else { return }
        let now = Date()
        if let w = wakeCheckAt, now >= w { wakeCheckAt = nil; runChecks(reason: L("唤醒后", "after wake")); return }
        if let last = lastCheck {
            if now.timeIntervalSince(last) >= Double(intervalMin * 60) { runChecks(reason: L("定时", "scheduled")) }
        } else if now.timeIntervalSince(launchedAt) >= 90 { runChecks(reason: L("启动后", "startup")) }
    }
    func runChecks(reason: String) {
        if checking || preview { return }
        checking = true
        checkQ.async {
            let items = self.collectChecks()
            DispatchQueue.main.async { self.finishChecks(items, reason: reason) }
        }
    }
    // Harmless checks only: never presses keys, never sleeps the Mac, never connects the iPad.
    private func collectChecks() -> [CheckItem] {
        var r: [CheckItem] = []
        func add(_ g: String, _ n: String, _ l: Level, _ d: String) { r.append(CheckItem(group: g, name: n, level: l, detail: d)) }
        let G0 = L("组合键程序", "Shortcut helper"), G1 = L("三键休眠", "Sleep shortcut"), G2 = L("三键无线随航", "Wireless shortcut")
        let dayAgo = Date().addingTimeInterval(-86400)
        if !Installer.hotkeysOn { add(G0, L("组合键", "Shortcuts"), .warn, L("已在设置里关闭", "Turned off in Settings")); return r }
        let pk = svc(SVC_KEYS)
        if !pk.loaded { add(G0, "padkeys", .fail, L("没有加载：组合键不会响应", "not loaded: shortcuts will not respond")) }
        else if pk.state == "running" { add(G0, "padkeys", .ok, L("运行中", "running") + " (pid \(pk.pid ?? "?"))") }
        else { add(G0, "padkeys", .fail, L("没在运行", "not running") + " (\(pk.state), exit \(pk.lastExit ?? "?"))") }
        if let runs = pk.runs { if let p = prevRuns, runs > p { add(G0, L("重启", "Restarts"), .warn, L("上次检测后重启了 \(runs - p) 次", "restarted \(runs - p) time(s) since the last check")) }; prevRuns = runs }
        let kl = tailLines(KEY_LOG, maxBytes: 300_000)
        switch keysPermission(kl) {
        case .some(true): add(G0, L("输入监控", "Input Monitoring"), .ok, L("已授权，能读到键盘", "granted, keyboard readable"))
        case .some(false): add(G0, L("输入监控", "Input Monitoring"), .fail, L("没有授权：系统设置 › 隐私与安全性 › 输入监控 › 打开 padkeys", "not granted: System Settings › Privacy & Security › Input Monitoring › turn on padkeys"))
        case .none: add(G0, L("输入监控", "Input Monitoring"), .warn, L("还没有记录（刚安装？）", "no record yet (just installed?)"))
        }
        let conf = parseHotkeys()
        let loaded = kl.last(where: { $0.contains("config: ") }) ?? ""
        for cb in [("sleep", G1), ("wireless", G2)] {
            if let c = conf[cb.0] {
                add(cb.1, L("组合键", "Keys"), loaded.contains(cb.0 + "=") ? .ok : .fail,
                    loaded.contains(cb.0 + "=") ? "\(c.keysText) · \(c.hold) s" : L("配置里有，但 padkeys 没载入", "in the file, but padkeys has not loaded it"))
            } else { add(cb.1, L("组合键", "Keys"), .fail, L("hotkeys.conf 里没有这一行", "missing from hotkeys.conf")) }
        }
        let ss = scriptCheck(D + "/do-sleep.sh"); add(G1, "do-sleep.sh", ss.0, ss.1)
        if sh("pmset -g", timeout: 8).out.range(of: "SleepDisabled[ \t]+1", options: .regularExpression) != nil {
            add(G1, L("系统睡眠", "System sleep"), .fail, L("系统禁止了睡眠（SleepDisabled=1）", "sleep is disabled (SleepDisabled=1)"))
        } else { add(G1, L("系统睡眠", "System sleep"), .ok, L("允许", "allowed")) }
        if let i = kl.lastIndex(where: { $0.contains("距离按键") }), let t = lineDate(kl[i]), t > dayAgo, let el = Int(firstMatch(kl[i], "距离按键 ([0-9]+)s") ?? "") {
            add(G1, L("上次休眠", "Last sleep"), el <= 45 ? .warn : .ok, el <= 45 ? L("\(tsShort(t))：没真睡着（按完 20 秒内碰了键盘或触控板？）", "\(tsShort(t)): did not really sleep (touched the keyboard/trackpad within 20 s?)") : L("\(tsShort(t))：真睡着了", "\(tsShort(t)): slept"))
        }
        var bad = false
        for f in ["padbookctl", "sidecar-run.sh", "lib.sh", "sidecar-watch.sh"] { let c = scriptCheck(D + "/" + f); if c.0 != .ok { add(G2, f, c.0, c.1); bad = true } }
        if !bad { add(G2, L("连接脚本", "Scripts"), .ok, L("完整，语法正确", "complete, syntax OK")) }
        for (l, nm) in [(SVC_CONNECT, L("按需连接服务", "Request service")), (SVC_WATCH, L("后台监测", "Watcher")), (SVC_VD, L("垫底虚拟屏", "Placeholder display"))] {
            let i = svc(l)
            let ok = l == SVC_CONNECT ? i.loaded : i.state == "running"
            add(G2, nm, ok ? .ok : .fail, ok ? L("正常", "OK") : L("没在运行", "not running") + " (\(i.state))")
        }
        let dv = sh("\(q(D + "/sidecarctl")) devices", timeout: 10).out.components(separatedBy: "\n").filter { !$0.isEmpty }
        add(G2, L("iPad 可见", "iPad visible"), dv.isEmpty ? .warn : .ok, dv.isEmpty ? L("现在看不到 iPad（锁屏或不在身边时正常）", "no iPad visible right now (normal when it is locked or away)") : dv[0])
        if let i = kl.lastIndex(where: { $0.contains("combo wireless: exit") }), let t = lineDate(kl[i]), t > dayAgo {
            let code = firstMatch(kl[i], "exit (-?[0-9]+)") ?? "?"
            add(G2, L("上次使用", "Last use"), code == "0" ? .ok : .warn, "\(tsShort(t)) exit \(code)")
        }
        return r
    }
    private func finishChecks(_ items: [CheckItem], reason: String) {
        checks = items; lastCheck = Date(); checking = false
        let bad = items.filter { $0.level != .ok }
        let f = items.filter { $0.level == .fail }.count
        var lines: [String] = []
        if bad.isEmpty { lines.append("[\(reason)] ✅ " + L("两个组合键都正常（\(items.count) 项）", "both shortcuts OK (\(items.count) checks)")) }
        else {
            lines.append("[\(reason)] \(f > 0 ? "❌" : "⚠️") " + L("发现 \(bad.count) 个问题", "\(bad.count) issue(s)"))
            for b in bad { lines.append("    \(b.level == .fail ? "❌" : "⚠️") \(b.group) · \(b.name): \(b.detail)") }
        }
        appendCheckLog(lines)
        if f > 0 && !lastHadFail, let first = items.first(where: { $0.level == .fail }) {
            notify(L("padbook：组合键检测发现问题", "padbook: shortcut check found a problem"), "\(first.group) · \(first.name): \(first.detail)")
        }
        lastHadFail = f > 0
        loadCheckLog()
    }

    // MARK: Logs
    func loadLogs() {
        logQ.async {
            let out = readLogFiles([(TOOL_LOG, L("工具", "engine")), (KEY_LOG, L("组合键", "keys")), (VD_LOG, L("垫底屏", "display"))], maxBytes: 60_000, keep: 400, problemTest: isProblem)
            DispatchQueue.main.async { self.logLines = out }
        }
    }
    func loadCheckLog() {
        logQ.async {
            let out = readLogFiles([(CHECK_LOG, L("检测", "check"))], maxBytes: 80_000, keep: 400) { $0.contains("❌") || $0.contains("⚠️") || $0.contains("fluctuation") || $0.contains("波动，") }
            DispatchQueue.main.async { self.checkLines = out }
        }
    }

    // MARK: Actions
    func act(_ action: String, _ label: String) {
        if busy != nil { return }
        busy = label; actionResult = ""; suppressUntil = Date().addingTimeInterval(100)
        DispatchQueue.global().async {
            let r = sh("bash \(q(D + "/padbookctl")) \(action)", timeout: 95)
            DispatchQueue.main.async {
                self.busy = nil
                self.actionResult = r.out.isEmpty ? "rc=\(r.rc)" : r.out
                self.suppressUntil = Date().addingTimeInterval(10)
                self.refresh(force: true); self.loadLogs()
            }
        }
    }
    func sleepNow() {
        if busy != nil { return }
        busy = L("5 秒后休眠", "Sleeping in 5 s")
        actionResult = L("现在放开触控板；之后 20 秒别碰键盘和触控板，否则会被唤醒。", "Let go of the trackpad now, then don't touch the keyboard or trackpad for 20 s, or the Mac wakes up again.")
        suppressUntil = Date().addingTimeInterval(120)
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            DispatchQueue.global().async { sh("bash \(q(D + "/do-sleep.sh"))", timeout: 20); DispatchQueue.main.async { self.busy = nil } }
        }
    }
}
