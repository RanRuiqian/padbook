// padbook — installs / upgrades / uninstalls the background engine. No Terminal needed.
import Foundation
import AppKit

struct StepResult: Identifiable { let id = UUID(); let ok: Bool; let text: String }

enum Installer {
    static let engineFiles = ["sidecarctl", "vdisplay", "padkeys", "lib.sh", "sidecar-watch.sh", "sidecar-run.sh", "do-sleep.sh", "padbookctl"]
    static var engineSource: String { (Bundle.main.resourcePath ?? "") + "/engine" }

    static var isInstalled: Bool { fileExists(D + "/VERSION") && fileExists(AGENTS + "/\(SVC_WATCH).plist") }
    static var installedVersion: String { readTrim(D + "/VERSION") }
    static var needsUpgrade: Bool { isInstalled && installedVersion != APP_VERSION }

    // Where the app runs from. A copy launched straight from the DMG or Downloads runs from a temporary
    // "translocated" path; the login item must point to the copy in Applications.
    static var appPath: String { Bundle.main.bundlePath }
    static var inApplications: Bool { appPath.hasPrefix("/Applications/") || appPath.hasPrefix(HOME + "/Applications/") }
    static var isAppleSilicon: Bool { sh("sysctl -n hw.optional.arm64 2>/dev/null").out == "1" }

    static let defaultConfig = """
    # padbook settings. The menu bar app (Settings tab) edits this file for you.
    DEVICE=""            # iPad name; empty = the first iPad found
    WIRED_ONLY=1         # 1 = connect only over the USB cable (never grab the iPad over Wi-Fi by surprise)
    WIRED_FALLBACK=1     # 1 = after a wired session, if the cable is pulled, try wireless once
    FALLBACK_DELAY=35    # seconds after unplugging before that one wireless try (time to unlock the iPad)
    WIRELESS_MANUAL=1    # 1 = the "wireless" button / shortcut may start a wireless session without the cable
    HOTKEYS=1            # 1 = keyboard shortcuts on
    INTERVAL=5           # background check interval (seconds)
    CAFFEINATE=1         # keep the Mac awake while Sidecar is connected
    MAX_FAILS=6          # stop retrying after this many failed wired attempts (until re-plug / wake)

    """
    static let defaultHotkeys = """
    # padbook keyboard shortcuts. Save the file and it reloads within 5 seconds.
    # Format: name|HID key codes (comma separated)|hold seconds|command run after all keys are released
    # Codes: 42=Delete 49=\\ 48=] 47=[ 46== 45=- 40=Return 44=Space
    sleep|42,49,48|0.1|bash "$HOME/.padbook/do-sleep.sh"
    wireless|42,46,45|0.1|bash "$HOME/.padbook/padbookctl" wireless

    """

    // MARK: LaunchAgent plists
    static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }
    static func plist(_ label: String, _ args: [String], runAtLoad: Bool, keepAlive: String?, extra: String = "",
                      out: String? = nil, err: String) -> String {
        var s = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict>
          <key>Label</key><string>\(label)</string>
          <key>ProgramArguments</key><array>\(args.map { "<string>\(esc($0))</string>" }.joined())</array>
          <key>RunAtLoad</key><\(runAtLoad ? "true" : "false")/>
          <key>LimitLoadToSessionType</key><string>Aqua</string>

        """
        if let k = keepAlive { s += "  <key>KeepAlive</key>\(k)\n" }
        if let o = out { s += "  <key>StandardOutPath</key><string>\(esc(o))</string>\n" }
        s += "  <key>StandardErrorPath</key><string>\(esc(err))</string>\n" + extra + "</dict></plist>\n"
        return s
    }
    static func agents() -> [(String, String)] {
        let appExe = appPath + "/Contents/MacOS/padbook"
        return [
            (SVC_VD, plist(SVC_VD, [D + "/vdisplay"], runAtLoad: true, keepAlive: "<true/>", out: VD_LOG, err: VD_LOG)),
            (SVC_WATCH, plist(SVC_WATCH, ["/bin/bash", D + "/sidecar-watch.sh"], runAtLoad: true, keepAlive: "<true/>", err: LOGDIR + "/watch.err.log")),
            (SVC_CONNECT, plist(SVC_CONNECT, ["/bin/bash", D + "/sidecar-run.sh"], runAtLoad: false, keepAlive: nil,
                                extra: "  <key>WatchPaths</key><array><string>\(esc(D + "/action"))</string></array>\n  <key>ThrottleInterval</key><integer>1</integer>\n  <key>AbandonProcessGroup</key><true/>\n",
                                err: LOGDIR + "/connect.err.log")),
            (SVC_KEYS, plist(SVC_KEYS, [D + "/padkeys"], runAtLoad: true, keepAlive: "<true/>",
                             extra: "  <key>ThrottleInterval</key><integer>20</integer>\n  <key>ProcessType</key><string>Interactive</string>\n",
                             err: LOGDIR + "/hotkeys.err.log")),
            (SVC_APP, plist(SVC_APP, [appExe], runAtLoad: true, keepAlive: "<dict><key>SuccessfulExit</key><false/></dict>",
                            extra: "  <key>ThrottleInterval</key><integer>30</integer>\n  <key>ProcessType</key><string>Interactive</string>\n",
                            err: LOGDIR + "/app.err.log")),
        ]
    }

    static func bootout(_ label: String) { sh("launchctl bootout gui/\(UIDS)/\(label) 2>/dev/null; true") }
    static func bootstrap(_ label: String) -> ShellResult {
        sh("launchctl bootstrap gui/\(UIDS) \(q(AGENTS + "/\(label).plist")) 2>&1")
    }

    // MARK: Config file
    static func configValue(_ key: String) -> String? {
        for l in (readText(D + "/config") ?? "").components(separatedBy: "\n") {
            let t = l.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix(key + "=") {
                let v = t.dropFirst(key.count + 1).components(separatedBy: "#")[0].trimmingCharacters(in: .whitespaces)
                return v.replacingOccurrences(of: "\"", with: "")
            }
        }
        return nil
    }
    static func setConfig(_ key: String, _ value: String) {
        var lines = (readText(D + "/config") ?? defaultConfig).components(separatedBy: "\n")
        if let i = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix(key + "=") }) {
            let comment = lines[i].range(of: "#").map { "   " + String(lines[i][$0.lowerBound...]) } ?? ""
            lines[i] = "\(key)=\(value)\(comment)"
        } else {
            lines.insert("\(key)=\(value)", at: max(lines.count - 1, 0))
        }
        try? lines.joined(separator: "\n").write(toFile: D + "/config", atomically: true, encoding: .utf8)
    }
    static var hotkeysOn: Bool { (configValue("HOTKEYS") ?? "1") == "1" }

    // MARK: Install / upgrade
    static func install() -> [StepResult] {
        var r: [StepResult] = []
        let fm = FileManager.default
        for dir in [D, LOGDIR, AGENTS] { try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true) }
        // stop the old engine first (not the app itself)
        for l in [SVC_WATCH, SVC_VD, SVC_CONNECT, SVC_KEYS] { bootout(l) }
        var copied = 0
        for f in engineFiles {
            let src = engineSource + "/" + f, dst = D + "/" + f
            guard fileExists(src) else { r.append(StepResult(ok: false, text: L("缺少文件：", "Missing file: ") + f)); continue }
            try? fm.removeItem(atPath: dst)
            do { try fm.copyItem(atPath: src, toPath: dst); copied += 1 } catch {
                r.append(StepResult(ok: false, text: L("复制失败：", "Copy failed: ") + f + " (\(error.localizedDescription))"))
            }
            sh("chmod 755 \(q(dst)); xattr -d com.apple.quarantine \(q(dst)) 2>/dev/null; true")
        }
        r.append(StepResult(ok: copied == engineFiles.count, text: L("安装后台程序（\(copied)/\(engineFiles.count) 个文件）", "Installed the background engine (\(copied)/\(engineFiles.count) files)")))
        if !fileExists(D + "/config") { try? defaultConfig.write(toFile: D + "/config", atomically: true, encoding: .utf8) }
        if !fileExists(D + "/hotkeys.conf") { try? defaultHotkeys.write(toFile: D + "/hotkeys.conf", atomically: true, encoding: .utf8) }
        r.append(StepResult(ok: fileExists(D + "/config"), text: L("写入默认设置", "Wrote the default settings")))
        var agentsOK = true
        for (label, xml) in agents() {
            do { try xml.write(toFile: AGENTS + "/\(label).plist", atomically: true, encoding: .utf8) } catch { agentsOK = false }
        }
        for l in [SVC_VD, SVC_WATCH, SVC_CONNECT] + (hotkeysOn ? [SVC_KEYS] : []) {
            let b = bootstrap(l)
            if b.rc != 0 && !b.out.contains("already") { agentsOK = false; r.append(StepResult(ok: false, text: "\(l): \(b.out)")) }
        }
        // The app's own login item is written but not started now (this copy is already running).
        r.append(StepResult(ok: agentsOK, text: L("启动后台服务（开机自动运行）", "Started the background services (they run at every login)")))
        try? APP_VERSION.write(toFile: D + "/VERSION", atomically: true, encoding: .utf8)
        appendLog(TOOL_LOG, ["padbook \(APP_VERSION) installed from \(appPath)"])
        return r
    }

    static func setHotkeys(_ on: Bool) {
        setConfig("HOTKEYS", on ? "1" : "0")
        bootout(SVC_KEYS)
        if on { _ = bootstrap(SVC_KEYS) }
    }

    // MARK: Uninstall (keeps the logs)
    static func uninstall() {
        for l in [SVC_WATCH, SVC_VD, SVC_CONNECT, SVC_KEYS] { bootout(l) }
        sh("\(q(D + "/sidecarctl")) disconnect >/dev/null 2>&1; true")
        if let pid = Int(readTrim(D + "/caffeinate.pid")) { kill(pid_t(pid), SIGTERM) }
        for l in [SVC_WATCH, SVC_VD, SVC_CONNECT, SVC_KEYS, SVC_APP] { try? FileManager.default.removeItem(atPath: AGENTS + "/\(l).plist") }
        try? FileManager.default.removeItem(atPath: D)
        appendLog(TOOL_LOG, ["padbook uninstalled"])
        // The app's own login item plist is gone, so it will not start at the next login.
    }
}
