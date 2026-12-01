# padbook

**把 iPad 自动变成老款 Intel MacBook 的屏幕。**
插上数据线就自动开启随航，拔线、休眠、唤醒都能自己处理。屏幕坏了的 MacBook 也能继续用。

[English](README.md)

<p align="center"><img src="docs/images/panel-0-zh.png" width="420" alt="padbook 菜单栏面板"></p>

## 能做什么

- **插线自动连接**：插上 iPad，Mac 就自动开随航；即使刚重启、完全没有屏幕也行（内置垫底虚拟屏，满足 macOS 的要求）。
- **拔线不慌**：有线连过之后拔线，35 秒后自动无线重连一次（留时间解锁 iPad）；插回线自动切回有线。
- **不会偷偷占用 iPad**：默认只走数据线。
- **菜单栏状态**：小圆点显示连接和稳定性（绿＝稳定，橙＝有波动，红＝不稳定；每 30 秒复查，稳定了自动变回绿色）。
- **两个键盘组合键**（可选）：`删除 + \ + ]` 让 Mac 休眠，`删除 + = + -` 发起无线随航。
- **自检**：每 30 分钟检查一次组合键是否还能用，有检测记录。
- **一个 App 搞定，不用终端**：设置是开关，卸载是一个按钮。
- 中英双语界面（跟随系统语言）。

## 安装（约 2 分钟）

1. 在 **[Releases](../../releases)** 下载 `padbook-x.y.z-intel.dmg`，打开后把 **padbook** 拖进 **应用程序**。
2. **只有第一次**：双击 padbook，macOS 会拦一次（没有付费的苹果签名）。点 **完成**，然后打开 **系统设置 › 隐私与安全性**，滚到最下面，点 **仍要打开**。
   <br><img src="docs/images/how-to-open-zh.png" width="460" alt="第一次打开 padbook">
3. 设置向导会自动出现：点 **安装**，插上 iPad；想用组合键的话给 `padkeys` 打开 **输入监控**。向导里画好了该点哪里。

| 1 欢迎 | 2 安装 | 3 连接 | 4 组合键 | 5 完成 |
|---|---|---|---|---|
| <img src="docs/images/wizard-0-zh.png" width="150"> | <img src="docs/images/wizard-1-zh.png" width="150"> | <img src="docs/images/wizard-2-zh.png" width="150"> | <img src="docs/images/wizard-3-zh.png" width="150"> | <img src="docs/images/wizard-4-zh.png" width="150"> |

装好以后每次开机都会自动运行。

**只能你自己点的几处**（macOS 不允许任何 App 代劳）：
- 第一次打开时的“仍要打开”（上面第 2 步）。
- 组合键需要的“输入监控”（可选）。
- 第一次插线时 iPad 上的“信任此电脑”。
- 屏幕坏了的 Mac：打开“自动登录”（系统设置 › 用户与群组）。这需要关闭“文件保险箱”，请自行权衡安全性。

## 日常使用

- **插上线** → iPad 就是 Mac 的屏幕。
- **菜单栏圆点 › 状态**：按钮有 *有线连接*、*无线连接*、*键鼠模式*（断开随航，iPad 回到自己的界面，用“通用控制”继续拿 Mac 的键盘触控板操作它）和 *休眠*。
- **检测 / 记录 / 日志**：出问题时看这里，“复制最近 80 行”方便反馈问题。
- **设置**：只用数据线、拔线备援和等待秒数、手动无线、组合键开关、重新运行向导、卸载。

## 系统要求与测试设备

- 支持随航的 **Intel** Mac（2016 年及以后），**macOS 13 Ventura 或更新**。
- 支持随航的 iPad，与 Mac 登录**同一个 Apple ID**，打开蓝牙和 Wi‑Fi。
- 测试设备：**MacBook Pro 13 英寸 2019 款，四个雷雳 3 端口（MacBookPro15,2），Intel Core i5，macOS Sequoia 15.7**；**iPad Air 13 英寸（M3）**。
- 暂不支持 Apple 芯片的 Mac。

## 已知限制

- padbook 通过苹果的**私有**框架控制随航，macOS 更新后可能失效，遇到请提 issue。
- 无线随航取决于网络环境，有些校园网/公司网下不稳定或不可用；数据线始终可用。
- 更新 padbook 后，macOS 可能要求你为新的 `padkeys` 重新打开“输入监控”。
- App 使用临时签名（未经苹果公证），所以第一次需要点“仍要打开”。

## 工作原理

| 组件 | 作用 |
|---|---|
| `padbook.app` | 菜单栏界面、设置向导、设置、安装程序。 |
| `sidecarctl` | 调用私有 SidecarCore 框架的小工具：列出 / 连接 / 断开。 |
| `vdisplay` | 维持一块小的虚拟显示器，避免随航成为唯一的显示器（否则 macOS 会把它断开）。 |
| `sidecar-watch.sh` | 后台循环：插线 → 连接；拔线 → 无线试一次；处理休眠和唤醒。 |
| `padkeys` | 在 HID 层读键盘，识别两个组合键（需要输入监控）。 |
| `padbookctl` | 命令行：`padbookctl connect | wireless | kvm | disconnect | status`。 |

全部按用户安装到 `~/.padbook`，后台服务在 `~/Library/LaunchAgents/com.padbook.*`，日志在 `~/Library/Logs/padbook/`。不需要管理员权限。

## 从源码编译

```bash
xcode-select --install     # 只需一次
./build.sh                 # 生成 build/padbook.app 和 build/padbook-<版本>-intel.dmg
```
每次打 `v*` 标签，GitHub Actions 会自动编译 DMG 并附到 Release。

## 许可证

MIT
