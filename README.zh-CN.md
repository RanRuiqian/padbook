<p align="center">
  <img src="docs/images/icon.png" width="128" alt="padbook 图标">
</p>

<h1 align="center">padbook</h1>

<p align="center">
  把 iPad 当成老款 Intel MacBook 的屏幕。插上数据线就能用。<br>
  MacBook 自己的屏幕坏了也没关系。
</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/badge/%E4%B8%8B%E8%BD%BD-DMG-66948A?style=for-the-badge" alt="下载"></a>
</p>
<p align="center">
  <a href="../../releases"><img src="https://img.shields.io/github/v/release/RanRuiqian/padbook?include_prereleases&label=version&color=66948A" alt="version"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-999C9E" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Mac-Intel-999C9E" alt="Intel">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-999C9E" alt="MIT"></a>
</p>

<p align="center"><a href="README.md">English</a></p>

<p align="center"><img src="docs/images/panel-0-zh.png" width="420" alt="菜单栏里的 padbook"></p>

---

## 为什么做这个

我的 MacBook Pro 屏幕坏了。换块屏幕的钱跟这台电脑本身差不多，但我手上正好有台 iPad，而 macOS 本来就能把 iPad 当显示器用（苹果叫它**随航 / Sidecar**）。

问题是：随航必须在 Mac 自己的屏幕上点开。屏幕坏了，就点不了。padbook 解决的就是这件事：iPad 一插上线，它自动打开随航，并一直帮你维持着。

屏幕没坏也能用：想让 iPad 每次一插线就自动变成副屏，也合适。

## 它能干什么

- **插线 → iPad 就成了 Mac 的屏幕**，什么都不用点，刚开机也一样。
- **拔线不慌**：等 35 秒（留时间解锁 iPad），自动无线连一次；再插上线，自动切回有线。
- **不会偷偷占用你的 iPad**：默认只有插着线才连。
- **菜单栏有个小圆点**，一眼看状态：绿＝稳定；橙＝刚掉过线，每 30 秒复查一次；红＝一直在掉；灰＝没连接。
- **几个按钮**：有线连接、无线连接、键鼠模式（iPad 回到自己的界面，但还能用 Mac 的键盘触控板操作它）、休眠。
- **两个键盘组合键**（可选）：`删除` + `\` + `]` 让 Mac 休眠，`删除` + `=` + `-` 发起无线随航。
- **自己会体检**：每 30 分钟检查一次，有记录可查，坏了能知道是哪坏了。
- **iPad 快捷指令**（可选）：在 iPad 主屏幕上点一下就能连接或断开。
- 不用终端。设置全是开关，卸载一个按钮。中英双语。

## 下载

到 [Releases 页面](../../releases) 下载 **padbook-x.y.z-intel.dmg**。

## 手把手安装

需要：一台 Intel 芯片、macOS 13 或更新的 Mac；一台和 Mac 登录**同一个 Apple ID** 的 iPad；一根能连 iPad 的数据线。两边都打开蓝牙和 Wi‑Fi。

> **屏幕坏了？** 安装时需要看到一次 Mac 的画面。临时接一台显示器或电视几分钟，或者最后手动开一次随航（控制中心 › 屏幕镜像 › 选你的 iPad）。装好以后就再也不需要屏幕了。

**第 1 步：复制 App。** 打开 DMG，把 **padbook** 拖到旁边的 **应用程序** 文件夹上。

**第 2 步：第一次打开（只需要一次）。** 在“应用程序”里双击 padbook。macOS 会提示无法验证这个 App，因为 padbook 是免费软件，没有付费的苹果签名。点 **完成**，然后：

- 打开 **系统设置 › 隐私与安全性**
- 滚到最下面，会看到“已阻止 padbook”
- 点 **仍要打开**，输入开机密码，再点 **打开**

<p align="center"><img src="docs/images/how-to-open-zh.png" width="480" alt="第一次打开 padbook"></p>

**第 3 步：跟着设置向导走。** 它会自己弹出来，一共 5 页：

| 页面 | 你要做什么 |
|---|---|
| 欢迎 | 什么都不用做，它会检查你的 Mac 支不支持。 |
| 安装 | 点 **安装**，一秒钟，不用输密码。 |
| 连接 iPad | 插上 iPad 并解锁。第一次会在 iPad 上问要不要信任这台电脑，点 **信任**。看到三个绿色的勾就好了。 |
| 组合键 | 可选。点 **打开“输入监控”设置**，把 **padkeys** 旁边的开关打开。页面上画了要找的地方。 |
| 完成 | 屏幕坏了的话，按下面的说明打开自动登录。 |

<p align="center">
  <img src="docs/images/wizard-1-zh.png" width="280"> <img src="docs/images/wizard-2-zh.png" width="280"> <img src="docs/images/wizard-3-zh.png" width="280">
</p>

**第 4 步：完成。** 以后每次开机 padbook 都会自动运行。屏幕右上角菜单栏里那个小圆点就是它。

### 屏幕坏了的 Mac：打开自动登录

Mac 重启后会停在登录界面，你看不见它，随航也就开不了。打开自动登录，让 Mac 开机直接进桌面：

1. **系统设置 › 用户与群组 › 自动以此身份登录** → 选你的账户。
2. 这个选项只有在关掉 **文件保险箱（FileVault）** 后才会出现（系统设置 › 隐私与安全性 › 文件保险箱）。关掉后硬盘不加密，请自己权衡。

## 日常怎么用

- **插上 iPad**，等几秒，完事。
- **点菜单栏的小圆点**，看状态、用按钮：
  - **有线连接**：通过数据线开随航。
  - **无线连接**：不插线开随航（Mac 和 iPad 所在的网络要允许设备互相连接）。
  - **键鼠模式**：断开随航，iPad 回到自己的界面。把 Mac 的鼠标指针一直往屏幕边缘推，就能用 Mac 的键盘触控板操作 iPad。想回来点 **有线连接**。
  - **休眠**：5 秒后 Mac 休眠。之后 20 秒内别碰键盘和触控板，不然会被唤醒。
- **检测 / 记录 / 日志**：出问题时看这里。点 **复制最近 80 行**，贴到 issue 里。
- **设置**：只用数据线、拔线后无线重连和等待时间、组合键开关、重新运行向导、卸载。

## 在 iPad 上用快捷指令控制（可选）

可以在 iPad 主屏幕上放几个按钮，比如“连接 Mac”“键鼠模式”。iPad 通过 SSH 给 Mac 发命令，SSH 是 macOS 自带的。

**Mac 上（只做一次）：**

1. **系统设置 › 通用 › 共享** → 打开 **远程登录**。
2. 记下两样东西：Mac 的**用户名**（点“远程登录”旁边的 ⓘ，`ssh yourname@…` 里的 `yourname`），和**地址**：滚到“共享”页面最下面的 **本地主机名**，例如 `Your-MacBook.local`。

**iPad 上：**

1. 打开 **快捷指令** App，点 **+** 新建一个快捷指令。
2. 点 **添加操作**，搜索 **通过 SSH 运行脚本**，加进去。
3. 按下面填：
   - **主机**：上面记下的地址，例如 `Your-MacBook.local`
   - **端口**：`22`
   - **用户**：你的 Mac 用户名
   - **认证**：密码，然后填 Mac 的开机密码
   - **脚本**：`~/.padbook/padbookctl connect`
4. 再加一个操作 **显示结果**，这样能看到执行结果。
5. 把快捷指令改名为 **连接 Mac**，点分享按钮 › **添加到主屏幕**。
6. 照同样的方法再做几个，只要改脚本最后一个词：

| 快捷指令 | 脚本 |
|---|---|
| 连接 Mac | `~/.padbook/padbookctl connect` |
| 无线随航 | `~/.padbook/padbookctl wireless` |
| 键鼠模式 | `~/.padbook/padbookctl kvm` |
| 查看状态 | `~/.padbook/padbookctl status` |

第一次运行时可能会问要不要信任这台 Mac，点 **允许**。

**提示“无法与 SSH 服务器连接”？** 多半是 Mac 和 iPad 所在的网络不允许设备互相连接（学校、公司的 Wi‑Fi 很常见）。插上数据线再试，快捷指令通过数据线也能用。在家用普通路由器，不插线也行。

## 常见问题

**Apple 芯片（M1/M2/M3…）的 Mac 能用吗？**
暂时不能，这一版只支持 Intel Mac。

**为什么要点“仍要打开”？**
苹果给 App 签名每年收 99 美元。padbook 免费，所以没签名，允许一次就行。会用终端的话也可以执行：`xattr -dr com.apple.quarantine /Applications/padbook.app`。

**我在旁边用 iPad，它会突然把 iPad 抢过去当屏幕吗？**
不会。默认只在插着线时连接。无线只会在两种情况下发生：之前插着线、拔掉后自动试一次；或者你自己点了“无线连接”。

**组合键没反应。**
打开“检测”页。如果显示没有输入监控权限，就到 系统设置 › 隐私与安全性 › 输入监控，打开 **padkeys**。更新 padbook 后可能要把它关掉再打开一次。

**iPad 偶尔闪一下“连接中断”。**
macOS 偶尔会断一下随航，无线时更常见。padbook 会发现，把圆点变成橙色，安稳 30 秒后自动变回绿色。

**怎么卸载？**
设置 › **卸载…**，然后把“应用程序”里的 padbook 拖进废纸篓。

## 兼容性

| | 情况 |
|---|---|
| macOS 15 Sequoia | ✓ 测试通过（15.7） |
| macOS 13 Ventura、14 Sonoma | 应该可以，还没测 |
| Apple 芯片的 Mac | 暂不支持 |

测试设备：**MacBook Pro 13 英寸 2019 款，四个雷雳 3 端口（MacBookPro15,2），Intel Core i5**，搭配 **iPad Air 13 英寸（M3）**。在你的 Mac 上能用或不能用，都欢迎提 issue 说一下型号，很有帮助。

## 已知限制

- padbook 用的是苹果没有公开的系统接口来开随航，macOS 更新后可能失效。遇到请提 issue。
- 无线随航好不好用取决于网络，数据线始终可靠。

<details>
<summary><b>工作原理</b></summary>

| 组件 | 作用 |
|---|---|
| `padbook.app` | 菜单栏程序、设置向导、设置、安装程序。 |
| `sidecarctl` | 小命令行工具，通过苹果的私有框架 SidecarCore 列出、连接、断开随航。 |
| `vdisplay` | 维持一块很小的虚拟显示器。随航如果是唯一的显示器，macOS 会把它断开，屏幕坏了正好就是这种情况。 |
| `sidecar-watch.sh` | 后台运行：插线 → 连接；拔线 → 无线试一次；处理休眠和唤醒。 |
| `padkeys` | 读键盘，识别两个组合键，需要输入监控权限。 |
| `padbookctl` | 命令行，菜单按钮、组合键、iPad 快捷指令都用它：`connect`、`wireless`、`kvm`、`disconnect`、`status`。 |

全部只装在当前用户下：文件在 `~/.padbook`，后台服务在 `~/Library/LaunchAgents/com.padbook.*`，日志在 `~/Library/Logs/padbook/`。

</details>

<details>
<summary><b>从源码编译</b></summary>

```bash
xcode-select --install        # 只需一次，安装苹果的命令行工具
git clone https://github.com/RanRuiqian/padbook.git
cd padbook
./build.sh                    # 生成 build/padbook.app 和 build/padbook-<版本>-intel.dmg
```

GitHub 上的每个版本都是 GitHub Actions 从这个仓库自动编译的。

</details>

## 参与贡献

欢迎提 bug 和 pull request。大改动请先开个 issue 聊一下。

## 许可证

[MIT](LICENSE)
