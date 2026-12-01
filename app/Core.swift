// padbook — core helpers: paths, language, shell, files, logs, colors.
import SwiftUI
import AppKit
import UserNotifications

// MARK: - Paths
let HOME = NSHomeDirectory()
let D = HOME + "/.padbook"                       // engine + state files
let LOGDIR = HOME + "/Library/Logs/padbook"
let AGENTS = HOME + "/Library/LaunchAgents"
let TOOL_LOG = LOGDIR + "/padbook.log"
let KEY_LOG = LOGDIR + "/hotkeys.log"
let VD_LOG = LOGDIR + "/vdisplay.log"
let CHECK_LOG = LOGDIR + "/checks.log"
let UIDS = String(getuid())
let SVC_WATCH = "com.padbook.watch"
let SVC_VD = "com.padbook.vdisplay"
let SVC_KEYS = "com.padbook.padkeys"
let SVC_CONNECT = "com.padbook.connect"
let SVC_APP = "com.padbook.app"
let APP_VERSION = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "dev"
let REPO_URL = "https://github.com/RanRuiqian/padbook"

// MARK: - Language (Chinese if the system prefers Chinese, otherwise English)
var forceLang: String? = nil   // "zh" / "en" — only used when rendering screenshots
var isZh: Bool {
    if let f = forceLang { return f == "zh" }
    return (Locale.preferredLanguages.first ?? "en").hasPrefix("zh")
}
func L(_ zh: String, _ en: String) -> String { isZh ? zh : en }

// Words in the engine log that mean "the connection was unstable" (counted for the last 30 minutes)
let instabilityWords = ["无线备援会话已断开", "没连上", "失败", "-101", "手动无线会话已结束", "查不到状态", "错过了无线重连", "failed", "failure"]
// Words that make a log line show as a problem
let problemWords = ["❌", "⚠️", "失败", "没连上", "放弃", "超时", "不再重试", "错误", "error", "Error", "failed",
                    "cannot run", "no Input Monitoring", "-101", "TimedOut", "查不到", "Timed out"]

// MARK: - Shell
struct ShellResult { let rc: Int32; let out: String }
final class OutBox { var data = Data(); let lock = NSLock() }

@discardableResult
func sh(_ cmd: String, timeout: Double = 20) -> ShellResult {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/bash")
    p.arguments = ["-c", cmd]
    var env = ProcessInfo.processInfo.environment
    env["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin:/opt/homebrew/bin"
    env["HOME"] = HOME
    p.environment = env
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    p.standardInput = FileHandle.nullDevice
    let box = OutBox()
    pipe.fileHandleForReading.readabilityHandler = { h in
        let d = h.availableData
        if d.isEmpty { h.readabilityHandler = nil; return }
        box.lock.lock(); box.data.append(d); box.lock.unlock()
    }
    do { try p.run() } catch {
        pipe.fileHandleForReading.readabilityHandler = nil
        return ShellResult(rc: -1, out: "cannot run: \(error.localizedDescription)")
    }
    let killer = DispatchWorkItem { if p.isRunning { p.terminate() } }
    DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
    p.waitUntilExit()
    killer.cancel()
    Thread.sleep(forTimeInterval: 0.05)
    pipe.fileHandleForReading.readabilityHandler = nil
    box.lock.lock(); let d = box.data; box.lock.unlock()
    return ShellResult(rc: p.terminationStatus, out: String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
}
func q(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }   // shell quote

// MARK: - Files
func fileExists(_ p: String) -> Bool { FileManager.default.fileExists(atPath: p) }
func readText(_ p: String) -> String? { try? String(contentsOfFile: p, encoding: .utf8) }
func readTrim(_ p: String) -> String { (readText(p) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
func mtime(_ p: String) -> Date? { (try? FileManager.default.attributesOfItem(atPath: p))?[.modificationDate] as? Date }

func tailLines(_ p: String, maxBytes: Int = 120_000) -> [String] {
    guard let h = FileHandle(forReadingAtPath: p) else { return [] }
    defer { try? h.close() }
    let size: UInt64 = (try? h.seekToEnd()) ?? 0
    let start: UInt64 = size > UInt64(maxBytes) ? size - UInt64(maxBytes) : 0
    try? h.seek(toOffset: start)
    let d: Data = (try? h.readToEnd()) ?? Data()
    var lines = String(decoding: d, as: UTF8.self).components(separatedBy: "\n")
    if start > 0 && !lines.isEmpty { lines.removeFirst() }
    return lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
}

func makeFormatter(_ f: String) -> DateFormatter {
    let d = DateFormatter(); d.locale = Locale(identifier: "en_US_POSIX"); d.dateFormat = f; return d
}
let tsFormatter = makeFormatter("yyyy-MM-dd HH:mm:ss")
let shortFormatter = makeFormatter("MM-dd HH:mm")
let secFormatter = makeFormatter("MM-dd HH:mm:ss")
let hmFormatter = makeFormatter("HH:mm")
func lineDate(_ s: String) -> Date? { s.count >= 19 ? tsFormatter.date(from: String(s.prefix(19))) : nil }
func tsShort(_ d: Date) -> String { shortFormatter.string(from: d) }

func firstMatch(_ s: String, _ pattern: String) -> String? {
    guard let re = try? NSRegularExpression(pattern: pattern),
          let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), m.numberOfRanges > 1,
          let r = Range(m.range(at: 1), in: s) else { return nil }
    return String(s[r])
}
func isProblem(_ s: String) -> Bool {
    if problemWords.contains(where: { s.contains($0) }) { return true }
    return s.range(of: "(rc=|exit )[1-9]", options: .regularExpression) != nil
}

func appendLog(_ path: String, _ lines: [String]) {
    try? FileManager.default.createDirectory(atPath: LOGDIR, withIntermediateDirectories: true)
    let t = tsFormatter.string(from: Date())
    let text = lines.map { "\(t) \($0)" }.joined(separator: "\n") + "\n"
    if let h = FileHandle(forWritingAtPath: path) { h.seekToEndOfFile(); h.write(text.data(using: .utf8)!); h.closeFile() }
    else { try? text.write(toFile: path, atomically: true, encoding: .utf8) }
    if let sz = (try? FileManager.default.attributesOfItem(atPath: path))?[.size] as? Int, sz > 512_000 {
        try? FileManager.default.removeItem(atPath: path + ".1")
        try? FileManager.default.moveItem(atPath: path, toPath: path + ".1")
    }
}
func appendCheckLog(_ lines: [String]) { appendLog(CHECK_LOG, lines) }

func notify(_ title: String, _ body: String) {
    let c = UNMutableNotificationContent(); c.title = title; c.body = body
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
}
func openURL(_ s: String) { if let u = URL(string: s) { NSWorkspace.shared.open(u) } }

// MARK: - launchd
struct SvcInfo { let loaded: Bool; let state: String; let pid: String?; let runs: Int?; let lastExit: String? }
func lcField(_ out: String, _ key: String) -> String? {
    for l in out.components(separatedBy: "\n") {
        let t = l.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix(key + " = ") { return String(t.dropFirst(key.count + 3)) }
    }
    return nil
}
func svc(_ label: String) -> SvcInfo {
    let r = sh("launchctl print gui/\(UIDS)/\(label)", timeout: 8)
    if r.rc != 0 { return SvcInfo(loaded: false, state: "not loaded", pid: nil, runs: nil, lastExit: nil) }
    return SvcInfo(loaded: true, state: lcField(r.out, "state") ?? "?", pid: lcField(r.out, "pid"),
                   runs: Int(lcField(r.out, "runs") ?? ""), lastExit: lcField(r.out, "last exit code"))
}

// MARK: - Colors (muted, flat): quiet night-sky green / sunset orange / dusty rose / grey
enum Tone {
    case good, warn, bad, idle
    var ns: NSColor {
        switch self {
        case .good: return NSColor(srgbRed: 0.40, green: 0.58, blue: 0.53, alpha: 1)   // #66948A
        case .warn: return NSColor(srgbRed: 0.85, green: 0.62, blue: 0.47, alpha: 1)   // #D99E78
        case .bad:  return NSColor(srgbRed: 0.75, green: 0.43, blue: 0.43, alpha: 1)   // #BF6E6E
        case .idle: return NSColor(srgbRed: 0.60, green: 0.61, blue: 0.62, alpha: 1)   // #999C9E
        }
    }
    var color: Color { Color(nsColor: ns) }
    var symbol: String {
        switch self {
        case .good: return "checkmark"
        case .warn: return "exclamationmark.triangle"
        case .bad:  return "xmark"
        case .idle: return "circle"
        }
    }
}
func dotImage(_ c: NSColor, size: CGFloat = 9) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { r in
        c.setFill(); NSBezierPath(ovalIn: r.insetBy(dx: 0.5, dy: 0.5)).fill(); return true
    }
    img.isTemplate = false
    return img
}
struct Dot: View {
    let tone: Tone
    var size: CGFloat = 9
    var body: some View { Circle().fill(tone.color).frame(width: size, height: size) }
}

// Follow the system light/dark appearance (read fresh every time)
func systemIsDark() -> Bool {
    (CFPreferencesCopyAppValue("AppleInterfaceStyle" as CFString, kCFPreferencesAnyApplication) as? String) == "Dark"
}
func applySystemAppearance() { NSApp.appearance = NSAppearance(named: systemIsDark() ? .darkAqua : .aqua) }

// MARK: - Log lines for the UI
struct LogLine: Identifiable {
    let id: Int; let date: Date?; let src: String; let text: String; let problem: Bool
    var shown: String {
        text.replacingOccurrences(of: "✅", with: "✓").replacingOccurrences(of: "❌", with: "✗").replacingOccurrences(of: "⚠️", with: "!")
    }
    var display: String { "\(date.map { secFormatter.string(from: $0) } ?? "              ") [\(src)] \(shown)" }
    var tone: Tone? {
        if (text.contains("⚠️") || text.contains("fluctuation") || text.contains("波动，")) && !text.contains("❌") { return .warn }
        if problem { return .bad }
        if text.contains("✅") || text.contains("stable again") || text.contains("恢复稳定") { return .good }
        return nil
    }
}
struct RawLine { let date: Date?; let src: String; let text: String; let order: Int }

func readLogFiles(_ files: [(String, String)], maxBytes: Int, keep: Int, problemTest: (String) -> Bool) -> [LogLine] {
    var all: [RawLine] = []
    var order = 0
    for f in files {
        var last: Date? = nil
        for l in tailLines(f.0, maxBytes: maxBytes) {
            if let d = lineDate(l) { last = d; all.append(RawLine(date: d, src: f.1, text: String(l.dropFirst(20)), order: order)) }
            else { all.append(RawLine(date: last, src: f.1, text: l, order: order)) }
            order += 1
        }
    }
    all.sort { (a: RawLine, b: RawLine) -> Bool in
        let da = a.date ?? Date.distantPast, db = b.date ?? Date.distantPast
        return da == db ? a.order < b.order : da < db
    }
    var out: [LogLine] = []
    for (i, r) in all.suffix(keep).enumerated() {
        out.append(LogLine(id: i, date: r.date, src: r.src, text: r.text, problem: problemTest(r.text)))
    }
    return out
}
