// padkeys: 键盘组合键守护程序（取代 sleepkey）。
// 用 IOHIDManager 直接读键盘（HID 层），不走 CGEventTap——sleepkey 的事件监听在重启后收不到任何按键。
// 组合键和动作写在 ~/.padbook/hotkeys.conf，改键不用重新编译（重新编译会让“输入监控”授权失效）。
// 规则：组合键恰好同时按住 hold 秒（不能多按别的键）→ 全部松开 1 秒后执行命令。
// 调试：存在 ~/.padbook/hotkey-debug 时，记录组合键里那几个键的按下/松开；其他键只计数，不记是哪个键。
// 日志 ~/Library/Logs/padbook/hotkeys.log；由 LaunchAgent com.padbook.padkeys 常驻运行。
import Foundation
import AppKit
import IOKit
import IOKit.hid

let home = NSHomeDirectory()
let dir = home + "/.padbook"
let logPath = home + "/Library/Logs/padbook/hotkeys.log"
let confPath = dir + "/hotkeys.conf"
let debugPath = dir + "/hotkey-debug"
let RELEASE_DELAY = 1.0
let COOLDOWN = 5.0

func log(_ s: String) {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm:ss"
    let line = "\(f.string(from: Date())) \(s)\n"
    if let h = FileHandle(forWritingAtPath: logPath) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); h.closeFile() }
    else { try? line.write(toFile: logPath, atomically: true, encoding: .utf8) }
}

struct Combo { let name: String; let keys: Set<UInt32>; let hold: Double; let cmd: String }
var combos: [Combo] = []
var comboKeys = Set<UInt32>()
var confStamp = ""
func loadConf() {
    let m = (try? FileManager.default.attributesOfItem(atPath: confPath))?[.modificationDate] as? Date
    let stamp = m == nil ? "missing" : String(m!.timeIntervalSince1970)
    if stamp == confStamp { return }
    confStamp = stamp
    var out: [Combo] = []
    if let text = try? String(contentsOfFile: confPath, encoding: .utf8) {
        for raw in text.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let p = line.components(separatedBy: "|")
            if p.count < 4 { continue }
            var ks = Set<UInt32>()
            for k in p[1].components(separatedBy: ",") { if let v = UInt32(k.trimmingCharacters(in: .whitespaces)) { ks.insert(v) } }
            guard ks.count >= 2, let h = Double(p[2].trimmingCharacters(in: .whitespaces)) else { continue }
            out.append(Combo(name: p[0].trimmingCharacters(in: .whitespaces), keys: ks, hold: h, cmd: p[3...].joined(separator: "|").trimmingCharacters(in: .whitespaces)))
        }
    }
    combos = out
    comboKeys = Set(out.flatMap { Array($0.keys) })
    log("config: " + (out.isEmpty ? "(no combos, \(stamp))" : out.map { "\($0.name)=\($0.keys.sorted()) hold \($0.hold)s" }.joined(separator: "; ")))
}

var down = Set<UInt32>()
var armed: [String: Date] = [:]
var pending: String? = nil
var lastFire = Date.distantPast
var lastEvent = Date()
var otherCount = 0
var otherLogged = 0

func fire(_ name: String) {
    pending = nil; armed.removeAll(); down.removeAll()
    guard Date().timeIntervalSince(lastFire) > COOLDOWN else { log("combo \(name): ignored (cooldown)"); return }
    guard let c = combos.first(where: { $0.name == name }) else { return }
    lastFire = Date()
    log("combo \(name): released -> run: \(c.cmd)")
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/bash"); p.arguments = ["-c", c.cmd]
    let pipe = Pipe(); p.standardOutput = pipe; p.standardError = pipe
    p.terminationHandler = { pr in
        let d = pipe.fileHandleForReading.readDataToEndOfFile()
        let o = (String(data: d, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\n", with: " / ")
        log("combo \(name): exit \(pr.terminationStatus) \(o.prefix(300))")
    }
    do { try p.run() } catch { log("combo \(name): cannot run: \(error)") }
}

func evaluate() {
    if pending == nil {
        for c in combos {
            if down == c.keys {
                if armed[c.name] == nil {
                    let t = Date(); armed[c.name] = t
                    DispatchQueue.main.asyncAfter(deadline: .now() + c.hold) {
                        if armed[c.name] == t && down == c.keys && pending == nil { pending = c.name; log("combo \(c.name): held \(c.hold)s, waiting for release") }
                    }
                }
            } else { armed[c.name] = nil }
        }
    }
    if let p = pending, down.isEmpty {
        DispatchQueue.main.asyncAfter(deadline: .now() + RELEASE_DELAY) { if pending == p && down.isEmpty { fire(p) } }
    }
}

func onKey(_ u: UInt32, _ pressed: Bool) {
    lastEvent = Date()
    if pressed { down.insert(u) } else { down.remove(u) }
    if comboKeys.contains(u) {
        if FileManager.default.fileExists(atPath: debugPath) {
            log("key \(u) \(pressed ? "down" : "up") combo-keys-down=\(down.intersection(comboKeys).sorted()) others-down=\(down.subtracting(comboKeys).count)")
        }
    } else if pressed { otherCount += 1 }
    evaluate()
}

let cb: IOHIDValueCallback = { _, _, _, value in
    let el = IOHIDValueGetElement(value)
    guard IOHIDElementGetUsagePage(el) == 0x07 else { return }
    let u = IOHIDElementGetUsage(el)
    guard u >= 4 && u <= 231 else { return }
    onKey(u, IOHIDValueGetIntegerValue(value) != 0)
}

// 权限：没有“输入监控”就请求一次（系统会把 padkeys 加进列表），然后退出，由 launchd 20 秒后重试
let access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
if access != kIOHIDAccessTypeGranted {
    let ok = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
    log("no Input Monitoring permission (check=\(access.rawValue), request=\(ok)): System Settings > Privacy & Security > Input Monitoring > padkeys ON (will retry)")
    if !ok { exit(1) }
}

let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
let matching: [[String: Any]] = [[kIOHIDDeviceUsagePageKey as String: 1, kIOHIDDeviceUsageKey as String: 6]]
IOHIDManagerSetDeviceMatchingMultiple(mgr, matching as CFArray)
IOHIDManagerRegisterInputValueCallback(mgr, cb, nil)
IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
let openResult = IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
let devCount = (IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice>)?.count ?? 0
loadConf()
log("padkeys running v1 (HID): open=\(openResult) keyboards=\(devCount) debug=\(FileManager.default.fileExists(atPath: debugPath))")
if openResult != kIOReturnSuccess { log("IOHIDManagerOpen failed (\(openResult)) - will retry"); exit(1) }

Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
    loadConf()
    // 漏掉松键事件时防止卡住：5 秒没有任何按键事件就清空状态
    if !down.isEmpty && Date().timeIntervalSince(lastEvent) > 5 { down.removeAll(); armed.removeAll(); pending = nil }
    if FileManager.default.fileExists(atPath: debugPath) && otherCount - otherLogged >= 50 { otherLogged = otherCount; log("other keys seen so far: \(otherCount)") }
}
NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
    down.removeAll(); armed.removeAll(); pending = nil; log("woke up")
}
RunLoop.main.run()
