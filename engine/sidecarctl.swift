// sidecarctl - 通过私有框架 SidecarCore 控制随航（Sidecar）
// 调用方式与 SidecarLauncher (MIT, github.com/Ocasio-J/SidecarLauncher) 保持一致，
// 该项目已在 macOS 14.2.1 和 macOS 26.5.1 上确认可用。
// 用法: sidecarctl devices | connected | screens | connect [名称] [--wired] | disconnect [名称]
// 退出码: 0 成功 1 参数错误 2 无设备/未连接 3 找不到设备 4 SidecarCore 错误或超时 5 框架不可用
import Foundation
import AppKit

func fail(_ m: String, _ c: Int32) -> Never { FileHandle.standardError.write((m + "\n").data(using: .utf8)!); exit(c) }
let args = Array(CommandLine.arguments.dropFirst())
guard let cmd = args.first?.lowercased() else { fail("用法: sidecarctl devices|connected|screens|connect [名称] [--wired]|disconnect [名称]", 1) }
let wired = args.contains("--wired")
let nameArg = args.dropFirst().first(where: { !$0.hasPrefix("--") })?.lowercased()

guard dlopen("/System/Library/PrivateFrameworks/SidecarCore.framework/SidecarCore", RTLD_LAZY) != nil else { fail("无法加载 SidecarCore", 5) }
guard let cls = NSClassFromString("SidecarDisplayManager") as? NSObject.Type,
      let mgr = cls.perform(Selector(("sharedManager")))?.takeUnretainedValue() as? NSObject else { fail("SidecarDisplayManager 不可用", 5) }

func name(_ d: NSObject) -> String { (d.perform(Selector(("name")))?.takeUnretainedValue() as? String) ?? "?" }
func list(_ sel: String) -> [NSObject] {
    guard mgr.responds(to: Selector((sel))) else { return [] }
    return (mgr.perform(Selector((sel)))?.takeUnretainedValue() as? [NSObject]) ?? []
}
// 刚登录或刚插线时设备列表可能还是空的：最多等 3 秒
func devicesWithRetry() -> [NSObject] {
    var d = list("devices"); var n = 0
    while d.isEmpty && n < 6 { RunLoop.current.run(until: Date().addingTimeInterval(0.5)); d = list("devices"); n += 1 }
    return d
}
// 随航屏幕名称（英文系统为 "Sidecar Display"）；connectedDevices 不可用时靠它判断是否已连接
func sidecarScreens() -> [String] {
    NSScreen.screens.map { $0.localizedName }.filter {
        $0.localizedCaseInsensitiveContains("ipad") || $0.localizedCaseInsensitiveContains("sidecar") || $0.contains("随航")
    }
}

switch cmd {
case "devices":
    let d = devicesWithRetry(); if d.isEmpty { fail("未发现可用的随航设备", 2) }
    d.forEach { print(name($0)) }
case "connected":
    let d = list("connectedDevices")
    if !d.isEmpty { d.forEach { print(name($0)) }; exit(0) }
    let scr = sidecarScreens()
    if scr.isEmpty { exit(2) }
    scr.forEach { print($0) }
case "screens":
    for s in NSScreen.screens {
        let id = (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        print("\(id)\t\(s.localizedName)\t\(Int(s.frame.width))x\(Int(s.frame.height))\t@\(s.backingScaleFactor)x\t\(CGDisplayIsMain(id) != 0 ? "主屏" : "")")
    }
case "connect", "disconnect":
    let pool = devicesWithRetry()
    if pool.isEmpty { fail("未发现可用的随航设备", 2) }
    let target: NSObject
    if let n = nameArg {
        guard let t = pool.first(where: { name($0).lowercased() == n }) else { fail("找不到设备: \(n)", 3) }
        target = t
    } else if cmd == "disconnect" {
        // 没指定名称时，优先断开当前已连接的那台
        let on = Set(list("connectedDevices").map { name($0) })
        target = pool.first(where: { on.contains(name($0)) }) ?? pool[0]
    } else { target = pool[0] }

    let sem = DispatchSemaphore(value: 0)
    var code: Int32 = 0
    let done: @convention(block) (_ e: NSError?) -> Void = { e in
        if let e = e { FileHandle.standardError.write("错误: \(e)\n".data(using: .utf8)!); code = 4 }
        else { print(cmd == "connect" ? "connected: \(name(target))" : "disconnected: \(name(target))") }
        sem.signal()
    }
    if cmd == "connect" && wired, let cfgCls = NSClassFromString("SidecarDisplayConfig") as? NSObject.Type {
        // 强制有线：transport = 2（上游项目标注为实验功能；没插线时会直接报错，不会退回无线）
        let cfg = cfgCls.init()
        let ts = Selector(("setTransport:"))
        let setT = unsafeBitCast(cfg.method(for: ts), to: (@convention(c) (Any?, Selector, Int64) -> Void).self)
        setT(cfg, ts, 2)
        let cs = Selector(("connectToDevice:withConfig:completion:"))
        let conn = unsafeBitCast(mgr.method(for: cs), to: (@convention(c) (Any?, Selector, Any?, Any?, Any?) -> Void).self)
        conn(mgr, cs, target, cfg, done)
    } else {
        let sel = cmd == "connect" ? "connectToDevice:completion:" : "disconnectFromDevice:completion:"
        _ = mgr.perform(Selector((sel)), with: target, with: done)
    }
    if sem.wait(timeout: .now() + 30) == .timedOut { fail("超时", 4) }
    exit(code)
default: fail("未知命令: \(cmd)", 1)
}
