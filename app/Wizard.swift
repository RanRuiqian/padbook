// padbook — first-run setup guide with flat illustrations of what to click.
import SwiftUI
import AppKit

// MARK: - Flat illustrations
struct MacIPadArt: View {
    var connected: Bool
    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {   // laptop with a dark (broken) screen
                RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.10))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.35), lineWidth: 2))
                    .overlay(Image(systemName: "display.trianglebadge.exclamationmark").font(.system(size: 22)).foregroundColor(.secondary))
                    .frame(width: 120, height: 78)
                RoundedRectangle(cornerRadius: 3).fill(Color.primary.opacity(0.35)).frame(width: 150, height: 8)
            }
            ZStack {
                Rectangle().fill(connected ? Tone.good.color : Color.primary.opacity(0.25)).frame(width: 90, height: 3)
                Image(systemName: connected ? "checkmark" : "cable.connector")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(connected ? Tone.good.color : .secondary)
                    .padding(5).background(Circle().fill(Color(nsColor: .windowBackgroundColor)))
            }
            RoundedRectangle(cornerRadius: 10).fill(connected ? Tone.good.color.opacity(0.18) : Color.primary.opacity(0.06))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.35), lineWidth: 2))
                .overlay(Text("iPad").font(.system(size: 13, weight: .medium)).foregroundColor(.secondary))
                .frame(width: 118, height: 86)
        }
    }
}

struct FakeToggle: View {
    var on: Bool
    var body: some View {
        Capsule().fill(on ? Tone.good.color : Color.primary.opacity(0.2)).frame(width: 34, height: 20)
            .overlay(Circle().fill(Color.white).frame(width: 16, height: 16).offset(x: on ? 7 : -7))
    }
}

// Mock of System Settings › Privacy & Security › Input Monitoring
struct InputMonitoringArt: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").foregroundColor(.secondary)
                Text(L("输入监控", "Input Monitoring")).font(.system(size: 13, weight: .semibold))
            }.padding(10)
            Divider()
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.15)).frame(width: 20, height: 20)
                    .overlay(Image(systemName: "terminal").font(.system(size: 10)).foregroundColor(.secondary))
                Text("padkeys").font(.system(size: 12, weight: .medium))
                Spacer()
                FakeToggle(on: true)
                Image(systemName: "arrow.left").font(.system(size: 14, weight: .semibold)).foregroundColor(Tone.warn.color)
                Text(L("打开它", "turn on")).font(.system(size: 11, weight: .semibold)).foregroundColor(Tone.warn.color)
            }.padding(10).background(Tone.warn.color.opacity(0.10))
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.10)).frame(width: 20, height: 20)
                Text(L("其他 App", "Other app")).font(.system(size: 12)).foregroundColor(.secondary)
                Spacer()
                FakeToggle(on: false)
            }.padding(10)
        }
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.04)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.15)))
        .frame(width: 360)
    }
}

// Mock of System Settings › Privacy & Security after the first (blocked) open — used for the README / DMG picture.
struct GatekeeperArt: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("第一次打开 padbook", "Opening padbook for the first time")).font(.system(size: 18, weight: .bold))
            Text(L("padbook 是免费开源软件，没有付费的苹果签名，所以 macOS 第一次会拦一下。只需做一次：",
                   "padbook is free open-source software without a paid Apple signature, so macOS blocks it once. Do this one time:"))
                .font(.system(size: 12)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            step(1, L("把 padbook 拖进“应用程序”文件夹，双击打开。看到提示后点“完成”。", "Drag padbook into Applications and double-click it. When the warning appears, click Done."))
            step(2, L("打开 系统设置 › 隐私与安全性，滚到最下面。", "Open System Settings › Privacy & Security and scroll to the bottom."))
            VStack(alignment: .leading, spacing: 8) {
                Text(L("安全性", "Security")).font(.system(size: 12, weight: .semibold))
                HStack {
                    Text(L("已阻止“padbook”以保护 Mac。", "“padbook” was blocked to protect your Mac."))
                        .font(.system(size: 12)).foregroundColor(.secondary)
                    Spacer()
                    Text(L("仍要打开", "Open Anyway")).font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Tone.warn.color.opacity(0.25)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Tone.warn.color, lineWidth: 2))
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))
            step(3, L("点“仍要打开”，输入开机密码，再点“打开”。以后就不会再问了。", "Click Open Anyway, enter your login password, then click Open. It won't ask again."))
            Text(L("懂终端的话也可以一行搞定：xattr -dr com.apple.quarantine /Applications/padbook.app",
                   "Or, in Terminal: xattr -dr com.apple.quarantine /Applications/padbook.app"))
                .font(.system(size: 11, design: .monospaced)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(24).frame(width: 560)
        .background(Color(nsColor: .windowBackgroundColor))
    }
    func step(_ n: Int, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)").font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                .frame(width: 22, height: 22).background(Circle().fill(Tone.good.color))
            Text(t).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Setup guide
struct WizardView: View {
    @EnvironmentObject var m: Model
    @State var page: Int
    @State private var installing = false
    @State private var results: [StepResult] = []
    @State private var testing = false
    @State private var testResult = ""
    init(page: Int = 0) { _page = State(initialValue: page) }
    let pages = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {   // progress dots
                ForEach(0..<pages, id: \.self) { i in
                    Capsule().fill(i <= page ? Tone.good.color : Color.primary.opacity(0.15)).frame(width: i == page ? 22 : 8, height: 8)
                }
                Spacer()
                Text(L("第 \(page + 1) / \(pages) 步", "Step \(page + 1) of \(pages)")).font(.caption).foregroundColor(.secondary)
            }.padding(.bottom, 18)
            Group {
                switch page {
                case 0: welcome
                case 1: install
                case 2: connect
                case 3: shortcuts
                default: finish
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            HStack {
                if page > 0 { Button(L("上一步", "Back")) { page -= 1 } }
                Spacer()
                if page < pages - 1 {
                    Button(page == 3 ? L("跳过 / 下一步", "Skip / Next") : L("下一步", "Next")) { page += 1 }
                        .keyboardShortcut(.defaultAction).disabled(page == 1 && !Installer.isInstalled)
                } else {
                    Button(L("完成", "Done")) { AppDelegate.shared?.closeWizard() }.keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(28)
        .frame(width: 600, height: 520)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    func title(_ t: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(t).font(.system(size: 22, weight: .bold))
            Text(sub).font(.system(size: 13)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
        }.padding(.bottom, 14)
    }
    func check(_ ok: Bool?, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            let tone: Tone = ok == nil ? .idle : (ok! ? .good : .warn)
            Image(systemName: ok == nil ? "circle" : (ok! ? "checkmark" : "exclamationmark.triangle"))
                .font(.system(size: 12, weight: .semibold)).foregroundColor(tone.color).frame(width: 16)
            Text(t).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
        }
    }

    var welcome: some View {
        VStack(alignment: .leading, spacing: 10) {
            title(L("欢迎使用 padbook", "Welcome to padbook"),
                  L("把 iPad 变成 Intel Mac 的屏幕：插上数据线就自动开启随航，拔线、休眠、唤醒都能自己处理。屏幕坏了的旧 MacBook 也能继续用。",
                    "Turn an iPad into your Intel Mac's screen: plug in the cable and Sidecar starts by itself, and unplugging, sleep and wake are handled for you. Even a MacBook with a broken display stays useful."))
            MacIPadArt(connected: true).frame(maxWidth: .infinity).padding(.vertical, 8)
            check(!Installer.isAppleSilicon, Installer.isAppleSilicon ? L("这一版只支持 Intel Mac，这台是 Apple 芯片，可能无法正常工作。", "This version is for Intel Macs; this Mac has Apple silicon and may not work.") : L("Intel Mac", "Intel Mac"))
            check(true, L("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)", "macOS \(ProcessInfo.processInfo.operatingSystemVersionString)"))
            check(Installer.inApplications, Installer.inApplications ? L("padbook 在“应用程序”文件夹里", "padbook is in Applications") : L("请先把 padbook 拖进“应用程序”文件夹，再从那里打开（否则开机自启会失效）", "Please drag padbook into Applications first and open it from there (otherwise it can't start at login)"))
            check(nil, L("iPad 要和 Mac 登录同一个 Apple ID，并打开蓝牙和 Wi‑Fi", "The iPad must use the same Apple ID as the Mac, with Bluetooth and Wi‑Fi on"))
        }
    }

    var install: some View {
        VStack(alignment: .leading, spacing: 10) {
            title(L("安装后台服务", "Install the background service"),
                  L("点一下按钮，padbook 会装好自动连接、垫底虚拟屏和键盘组合键，并设成开机自动运行。不需要终端，不需要管理员密码。",
                    "One click installs auto-connect, the placeholder display and the keyboard shortcuts, and sets them to run at every login. No Terminal, no admin password."))
            HStack {
                Button(Installer.isInstalled ? L("重新安装", "Reinstall") : L("安装", "Install")) {
                    installing = true; results = []
                    DispatchQueue.global().async {
                        let r = Installer.install()
                        DispatchQueue.main.async { results = r; installing = false; m.refresh(force: true) }
                    }
                }.controlSize(.large).disabled(installing)
                if installing { ProgressView().controlSize(.small) }
            }
            ForEach(results) { r in check(r.ok, r.text) }
            if Installer.isInstalled && results.isEmpty { check(true, L("已安装（版本 \(Installer.installedVersion)）", "Installed (version \(Installer.installedVersion))")) }
            if !Installer.inApplications {
                check(false, L("提示：padbook 不在“应用程序”里，开机自启可能找不到它。", "Note: padbook is not in Applications, so it may not start at login."))
            }
        }
    }

    var connect: some View {
        VStack(alignment: .leading, spacing: 10) {
            title(L("连接 iPad", "Connect your iPad"),
                  L("用数据线把 iPad 接到 Mac，解锁 iPad。第一次连接时 iPad 上会问“要信任这台电脑吗”，点“信任”。之后每次插线都会自动连上。",
                    "Connect the iPad to the Mac with a USB cable and unlock it. The first time, the iPad asks “Trust This Computer?” — tap Trust. After that it connects by itself every time you plug in."))
            MacIPadArt(connected: m.s.connected).frame(maxWidth: .infinity).padding(.vertical, 6)
            check(m.s.onUSB, m.s.onUSB ? L("数据线上检测到 iPad", "iPad detected on the cable") : L("还没检测到插着线的 iPad", "No iPad on the cable yet"))
            check(m.s.listed.isEmpty ? nil : true, m.s.listed.isEmpty ? L("随航设备列表里还没有 iPad（解锁 iPad 试试）", "No iPad in the Sidecar list yet (try unlocking it)") : L("随航可用：", "Sidecar available: ") + m.s.listed[0])
            check(m.s.connected, m.s.connected ? L("已连接：iPad 现在就是 Mac 的屏幕", "Connected: the iPad is now the Mac's screen") : L("还没连接", "Not connected yet"))
            HStack {
                Button(L("现在连接", "Connect now")) {
                    testing = true; testResult = ""
                    DispatchQueue.global().async {
                        let r = sh("bash \(q(D + "/padbookctl")) connect", timeout: 90)
                        DispatchQueue.main.async { testing = false; testResult = r.out; m.refresh(force: true) }
                    }
                }.disabled(testing || !Installer.isInstalled)
                if testing { ProgressView().controlSize(.small) }
            }
            if !testResult.isEmpty { Text(testResult).font(.system(size: 11)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
    }

    var shortcuts: some View {
        VStack(alignment: .leading, spacing: 10) {
            title(L("键盘组合键（可选）", "Keyboard shortcuts (optional)"),
                  L("同时按住三个键再松开：删除 + \\ + ] 让 Mac 休眠；删除 + = + - 发起无线随航（不插线时用）。需要你在系统设置里给 padkeys 打开“输入监控”。",
                    "Hold three keys together, then release: Delete + \\ + ] puts the Mac to sleep; Delete + = + - starts wireless Sidecar (when no cable is plugged in). This needs Input Monitoring turned on for padkeys in System Settings."))
            InputMonitoringArt().frame(maxWidth: .infinity)
            check(m.s.keysGranted, m.s.keysGranted == true ? L("已授权，组合键可以用了", "Granted — the shortcuts work now") : (m.s.keysGranted == false ? L("还没授权：点下面的按钮，打开 padkeys 旁边的开关", "Not granted yet: click the button below and turn on the switch next to padkeys") : L("等待 padkeys 启动…", "Waiting for padkeys to start…")))
            HStack {
                Button(L("打开“输入监控”设置", "Open Input Monitoring settings")) { openURL("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") }
                Button(L("列表里没有 padkeys？", "padkeys not in the list?")) { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: D + "/padkeys")]) }
            }
            Text(L("列表里没有时：点设置页面下方的“+”，把访达里选中的 padkeys 加进去。打开开关后约 20 秒生效。",
                   "If it's missing: click “+” at the bottom of that settings page and add the padkeys file shown in Finder. It starts working about 20 s after you switch it on."))
                .font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    var finish: some View {
        VStack(alignment: .leading, spacing: 10) {
            title(L("全部完成", "All set"),
                  L("padbook 在屏幕右上角的菜单栏里：圆点颜色表示连接状态，点开能看状态、检测结果和日志，也能手动连接、切换键鼠模式或休眠。",
                    "padbook lives in the menu bar at the top right: the dot shows the connection, and clicking it shows status, checks and logs, and lets you connect, switch to keyboard & mouse mode, or sleep."))
            HStack(spacing: 14) {
                legend(.good, L("稳定", "Stable")); legend(.warn, L("有波动", "Unstable")); legend(.bad, L("不稳定", "Very unstable")); legend(.idle, L("未连接", "Off"))
            }
            Divider().padding(.vertical, 4)
            Text(L("Mac 屏幕坏了？再做两件事，让它开机后不用看屏幕也能自动连上：", "Broken Mac screen? Two more things so it connects after a restart without you seeing the screen:"))
                .font(.system(size: 13, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
            check(nil, L("系统设置 › 用户与群组 › 自动以此身份登录：选你的账户", "System Settings › Users & Groups › Automatically log in as: pick your account"))
            check(nil, L("自动登录需要关闭“文件保险箱”（FileVault）。请自行权衡安全性。", "Automatic login requires FileVault to be off. Weigh the security trade-off yourself."))
            HStack {
                Button(L("打开“用户与群组”", "Open Users & Groups")) { openURL("x-apple.systempreferences:com.apple.Users-Groups-Settings.extension") }
                Button(L("打开“文件保险箱”", "Open FileVault")) { openURL("x-apple.systempreferences:com.apple.preference.security?FileVault") }
            }
        }
    }
    func legend(_ t: Tone, _ s: String) -> some View { HStack(spacing: 5) { Dot(tone: t, size: 9); Text(s).font(.system(size: 12)) } }
}
