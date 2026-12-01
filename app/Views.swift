// padbook — menu bar label and panel (Status / Checks / Check log / Logs / Settings).
import SwiftUI
import AppKit

struct MenuLabel: View {
    @EnvironmentObject var m: Model
    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: dotImage(m.headTone.ns))
            Text(m.menuTitle)
        }
    }
}

struct Row: View {
    let label: String
    let value: String
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(label).foregroundColor(.secondary).frame(width: 72, alignment: .leading)
            Text(value).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            Spacer(minLength: 0)
        }.font(.system(size: 12))
    }
}
struct ToneRow: View {
    let label: String
    let items: [(Tone, String)]
    var icons = false
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(label).foregroundColor(.secondary).frame(width: 72, alignment: .leading)
            HStack(spacing: 10) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, it in
                    HStack(spacing: 4) {
                        if icons && it.0 != .idle {
                            Image(systemName: it.0.symbol).font(.system(size: 11, weight: .semibold)).foregroundColor(it.0.color)
                        } else { Dot(tone: it.0, size: 8) }
                        Text(it.1).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Spacer(minLength: 0)
        }.font(.system(size: 12))
    }
}

struct ContentView: View {
    @EnvironmentObject var m: Model
    @State private var tab: Int
    init(initialTab: Int = 0) { _tab = State(initialValue: initialTab) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Dot(tone: m.headTone, size: 12)
                Text(m.linkText).font(.title3).bold()
                Spacer()
                if m.busy != nil || m.checking { ProgressView().controlSize(.small) }
            }
            if m.s.connected && !m.s.name.isEmpty { Text(m.s.name).font(.caption).foregroundColor(.secondary) }
            Picker("", selection: $tab) {
                Text(L("状态", "Status")).tag(0)
                Text(L("检测", "Checks")).tag(1)
                Text(L("记录", "History")).tag(2)
                Text(L("日志", "Logs")).tag(3)
                Text(L("设置", "Settings")).tag(4)
            }.pickerStyle(.segmented).labelsHidden()
            switch tab {
            case 0: StatusTab()
            case 1: CheckTab()
            case 2: LogTab(kind: 1)
            case 3: LogTab(kind: 0)
            default: SettingsTab()
            }
            Divider()
            HStack {
                Button(L("日志文件夹", "Log folder")) { NSWorkspace.shared.open(URL(fileURLWithPath: LOGDIR)) }
                Spacer()
                Text("padbook \(APP_VERSION)").foregroundColor(.secondary)
                Button(L("退出", "Quit")) { NSApp.terminate(nil) }
            }.font(.caption)
        }
        .padding(12)
        .frame(width: 420)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear { m.refresh(force: true) }
    }
}

struct StatusTab: View {
    @EnvironmentObject var m: Model
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !m.s.installed {
                Text(L("padbook 还没安装完成。", "padbook is not set up yet.")).font(.system(size: 12))
                Button(L("打开设置向导", "Open setup guide")) { AppDelegate.shared?.showWizard() }
            } else {
                Row(label: L("连接", "Link"), value: m.linkText)
                Row(label: L("模式", "Mode"), value: m.modeText)
                if m.s.connected { ToneRow(label: L("稳定性", "Stability"), items: [m.stability]) } else { Row(label: L("稳定性", "Stability"), value: "—") }
                Row(label: L("已连接", "Connected"), value: m.connectedForText)
                Row(label: L("数据线", "Cable"), value: m.s.onUSB ? L("已插上", "plugged in") : L("未插", "not plugged in"))
                ToneRow(label: L("后台服务", "Services"), items: m.serviceItems, icons: true)
                ToneRow(label: L("组合键检测", "Shortcuts"), items: [m.checkSummary], icons: true)
                Divider().padding(.vertical, 2)
                HStack {
                    Button(L("有线连接", "Connect")) { m.act("connect", L("正在连接", "Connecting")) }
                    Button(L("无线连接", "Wireless")) { m.act("wireless", L("正在无线连接", "Connecting wirelessly")) }
                    Button(L("键鼠模式", "KVM mode")) { m.act("kvm", L("正在切到键鼠模式", "Switching to keyboard & mouse mode")) }
                    Button(L("休眠", "Sleep")) { m.sleepNow() }
                }.disabled(m.busy != nil)
                if let b = m.busy { Text(b + "…").font(.caption).foregroundColor(.secondary) }
                if !m.actionResult.isEmpty {
                    Text(m.actionResult).font(.system(size: 11)).foregroundColor(.secondary).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct CheckTab: View {
    @EnvironmentObject var m: Model
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text(L("每", "Every")).font(.caption)
                Picker("", selection: $m.intervalMin) {
                    Text("15").tag(15); Text("30").tag(30); Text("60").tag(60); Text("120").tag(120)
                }.labelsHidden().frame(width: 70)
                Text(L("分钟自动检测", "min, automatically")).font(.caption)
                Spacer()
                Button(m.checking ? L("检测中…", "Checking…") : L("立即检测", "Check now")) { m.runChecks(reason: L("手动", "manual")) }.disabled(m.checking)
            }
            HStack(spacing: 6) {
                Image(systemName: m.checkSummary.0.symbol).foregroundColor(m.checkSummary.0.color).font(.system(size: 12, weight: .semibold))
                Text(m.checkSummary.1).font(.system(size: 12, weight: .semibold))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(m.checks) { c in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: c.level.tone.symbol).foregroundColor(c.level.tone.color).font(.system(size: 12, weight: .semibold)).frame(width: 16)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(c.group) · \(c.name)").font(.system(size: 11, weight: .medium))
                                Text(c.detail).font(.system(size: 11)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.frame(height: 300)
            Text(L("只做无害检查：不会真的让 Mac 休眠，也不会去连 iPad。", "Harmless checks only: never sleeps the Mac or connects the iPad."))
                .font(.caption2).foregroundColor(.secondary)
        }
    }
}

struct LogTab: View {
    @EnvironmentObject var m: Model
    let kind: Int   // 0 = engine logs, 1 = check history
    @State private var onlyProblems = false
    private let ticker = Timer.publish(every: 10, on: .main, in: .common).autoconnect()
    var lines: [LogLine] {
        let a = kind == 0 ? m.logLines : m.checkLines
        return onlyProblems ? a.filter { $0.problem } : a
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Toggle(L("只看问题", "Problems only"), isOn: $onlyProblems).toggleStyle(.checkbox).font(.caption)
                Spacer()
                Button(L("刷新", "Refresh")) { reload() }
                Button(L("复制最近 80 行", "Copy last 80 lines")) { copy() }
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(lines) { l in
                            Text(l.display).font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(l.tone?.color ?? .primary)
                                .frame(maxWidth: .infinity, alignment: .leading).id(l.id)
                        }
                    }.textSelection(.enabled)
                }
                .frame(height: 320)
                .onAppear { reload(); scrollEnd(proxy) }
                .onChange(of: lines.count) { _ in scrollEnd(proxy) }
            }
            if lines.isEmpty { Text(L("暂无记录", "Nothing yet")).font(.caption).foregroundColor(.secondary) }
        }
        .onReceive(ticker) { _ in reload() }
    }
    func reload() { if kind == 0 { m.loadLogs() } else { m.loadCheckLog() } }
    func scrollEnd(_ p: ScrollViewProxy) { if let last = lines.last { DispatchQueue.main.async { p.scrollTo(last.id, anchor: .bottom) } } }
    func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.suffix(80).map { $0.display }.joined(separator: "\n"), forType: .string)
    }
}

struct SwitchRow: View {
    let text: String
    @Binding var on: Bool
    var body: some View {
        HStack {
            Text(text).fixedSize(horizontal: false, vertical: true)
            Spacer()
            Toggle("", isOn: $on).labelsHidden().toggleStyle(.switch).tint(Tone.good.color).controlSize(.small)
        }
    }
}

struct SettingsTab: View {
    @EnvironmentObject var m: Model
    @State private var wiredOnly = Installer.configValue("WIRED_ONLY") != "0"
    @State private var fallback = Installer.configValue("WIRED_FALLBACK") != "0"
    @State private var manual = Installer.configValue("WIRELESS_MANUAL") != "0"
    @State private var hotkeys = Installer.hotkeysOn
    @State private var delay = Int(Installer.configValue("FALLBACK_DELAY") ?? "35") ?? 35
    @State private var confirmUninstall = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SwitchRow(text: L("只用数据线连接（不会在 Wi‑Fi 下悄悄占用 iPad）", "Connect over the cable only (never grab the iPad over Wi‑Fi by surprise)"), on: $wiredOnly)
                .onChange(of: wiredOnly) { v in Installer.setConfig("WIRED_ONLY", v ? "1" : "0") }
            SwitchRow(text: L("拔线后自动无线重连一次", "After unplugging, try wireless once"), on: $fallback)
                .onChange(of: fallback) { v in Installer.setConfig("WIRED_FALLBACK", v ? "1" : "0") }
            HStack {
                Text(L("拔线后等待 \(delay) 秒再无线重连", "Wait \(delay) s after unplugging")).foregroundColor(fallback ? .primary : .secondary)
                Spacer()
                Stepper("", value: $delay, in: 10...120, step: 5).labelsHidden()
            }.onChange(of: delay) { v in Installer.setConfig("FALLBACK_DELAY", String(v)) }.disabled(!fallback)
            SwitchRow(text: L("允许手动发起无线连接", "Allow starting wireless manually"), on: $manual)
                .onChange(of: manual) { v in Installer.setConfig("WIRELESS_MANUAL", v ? "1" : "0") }
            SwitchRow(text: L("键盘组合键（删除+\\+] 休眠；删除+=+- 无线）", "Keyboard shortcuts (Delete+\\+] sleep; Delete+=+- wireless)"), on: $hotkeys)
                .onChange(of: hotkeys) { v in DispatchQueue.global().async { Installer.setHotkeys(v) } }
            Text(L("改动 5 秒内生效。", "Changes apply within 5 seconds.")).font(.caption2).foregroundColor(.secondary)
            Divider()
            HStack {
                Button(L("重新运行设置向导", "Run setup guide again")) { AppDelegate.shared?.showWizard() }
                Button(L("项目主页", "Project page")) { openURL(REPO_URL) }
                Spacer()
                Button(L("卸载…", "Uninstall…")) { confirmUninstall = true }
            }
        }
        .font(.system(size: 12))
        .alert(L("卸载 padbook？", "Uninstall padbook?"), isPresented: $confirmUninstall) {
            Button(L("卸载", "Uninstall"), role: .destructive) {
                Installer.uninstall()
                let a = NSAlert()
                a.messageText = L("已卸载", "Uninstalled")
                a.informativeText = L("后台服务已移除。把 padbook.app 拖进废纸篓即可删除程序（日志在 ~/Library/Logs/padbook）。", "The background services are removed. Drag padbook.app to the Trash to delete the app (logs stay in ~/Library/Logs/padbook).")
                a.runModal()
                NSApp.terminate(nil)
            }
            Button(L("取消", "Cancel"), role: .cancel) {}
        } message: { Text(L("会停止并删除后台服务和设置，日志会保留。", "Stops and removes the background services and settings. Logs are kept.")) }
    }
}
