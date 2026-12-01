<p align="center">
  <img src="docs/images/icon.png" width="128" alt="padbook icon">
</p>

<h1 align="center">padbook</h1>

<p align="center">
  Use an iPad as the screen of an old Intel MacBook. Plug in the cable, and it just works.<br>
  Even if the MacBook's own screen is broken.
</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/badge/Download-DMG-66948A?style=for-the-badge" alt="Download"></a>
</p>
<p align="center">
  <a href="../../releases"><img src="https://img.shields.io/github/v/release/RanRuiqian/padbook?include_prereleases&label=version&color=66948A" alt="version"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-999C9E" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Mac-Intel-999C9E" alt="Intel">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-999C9E" alt="MIT"></a>
</p>

<p align="center"><a href="README.zh-CN.md">中文说明</a></p>

<p align="center"><img src="docs/images/panel-0-en.png" width="420" alt="padbook in the menu bar"></p>

---

## Why this exists

My MacBook Pro's screen died. A new screen costs about as much as the laptop is worth, but I already had an iPad, and macOS can use an iPad as a display (Apple calls this **Sidecar**).

The problem: Sidecar has to be started from the Mac's own screen. No screen, no Sidecar. padbook fixes that. It starts Sidecar by itself as soon as the iPad is plugged in, and keeps it running.

It works just as well if your screen is fine and you just want the iPad to pop up as a second display every time you plug it in.

## What it does

- **Plug in → the iPad becomes the Mac's screen.** No clicking, even right after a restart.
- **Unplug → it doesn't panic.** It waits 35 seconds (time to unlock the iPad), tries wireless once, and switches back to the cable when you plug it in again.
- **Won't take over your iPad by surprise.** By default it only connects when the cable is in.
- **A dot in the menu bar** shows what's going on. Green: stable. Orange: the connection dropped and it's re-checking every 30 seconds. Red: it keeps dropping. Grey: not connected.
- **Buttons** for Connect, Wireless, Keyboard & mouse mode (hand the iPad back but keep using the Mac's keyboard and trackpad on it), and Sleep.
- **Two keyboard shortcuts** (optional): `Delete` + `\` + `]` puts the Mac to sleep, `Delete` + `=` + `-` starts wireless Sidecar.
- **Checks itself** every 30 minutes and keeps a log, so when something breaks you can see why.
- **iPad Shortcuts** (optional): connect or disconnect from the iPad's home screen.
- No Terminal. Settings are switches. Uninstall is one button. English and Chinese.

## Download

Get **padbook-x.y.z-intel.dmg** from the [Releases page](../../releases).

## Install, step by step

You need: an Intel Mac with macOS 13 or newer, an iPad signed in to the **same Apple ID** as the Mac, and a USB cable for the iPad. Bluetooth and Wi‑Fi should be on on both.

> **Broken screen?** You need to see the Mac's screen once to install. Connect a monitor or TV for a few minutes, or start Sidecar by hand one last time (Control Center › Screen Mirroring › your iPad). After installing, you never need a screen again.

**1. Copy the app.** Open the DMG and drag **padbook** onto the **Applications** folder next to it.

**2. Open it the first time (only once).** Double-click padbook in Applications. macOS says it can't check the app, because padbook is free and isn't signed with a paid Apple certificate. Click **Done**. Then:

- Open **System Settings › Privacy & Security**
- Scroll to the bottom. You'll see *"padbook" was blocked*.
- Click **Open Anyway**, type your Mac password, click **Open**.

<p align="center"><img src="docs/images/how-to-open-en.png" width="480" alt="How to open padbook the first time"></p>

**3. Follow the setup guide.** It opens by itself and has five short pages:

| Page | What you do |
|---|---|
| Welcome | Nothing. It checks that your Mac is supported. |
| Install | Click **Install**. Takes a second. No password needed. |
| Connect | Plug in the iPad and unlock it. The first time, tap **Trust** on the iPad. You'll see three green ticks. |
| Shortcuts | Optional. Click **Open Input Monitoring settings** and turn on the switch next to **padkeys**. The page shows a picture of what to look for. |
| Done | If your Mac's screen is broken, turn on automatic login here (see below). |

<p align="center">
  <img src="docs/images/wizard-1-en.png" width="280"> <img src="docs/images/wizard-2-en.png" width="280"> <img src="docs/images/wizard-3-en.png" width="280">
</p>

**4. That's it.** padbook starts every time you log in. Look for the dot in the menu bar, top right.

### For a Mac with a broken screen: automatic login

After a restart, macOS shows a login window. You can't see it, so Sidecar can't start. Turn on automatic login so the Mac goes straight to the desktop:

1. **System Settings › Users & Groups › Automatically log in as** → pick your account.
2. This option only appears if **FileVault** is off (System Settings › Privacy & Security › FileVault). Turning FileVault off means the disk isn't encrypted. Decide if that's OK for you.

## Everyday use

- **Plug in the iPad.** Wait a few seconds. That's all.
- **Click the menu bar dot** to see the status and use the buttons:
  - **Connect** – start Sidecar over the cable.
  - **Wireless** – start Sidecar without the cable (needs the Mac and iPad on a network that allows it).
  - **KVM mode** – disconnect Sidecar so the iPad is an iPad again. Push the Mac's pointer past the edge of the screen to control the iPad with the Mac's keyboard and trackpad. Press **Connect** to go back.
  - **Sleep** – puts the Mac to sleep after 5 seconds. Don't touch the keyboard or trackpad for 20 seconds afterwards, or it wakes up again.
- **Checks / History / Logs tabs** – if something's wrong, look here. **Copy last 80 lines** and paste them into an issue.
- **Settings tab** – cable-only mode, the unplug fallback and its delay, shortcuts on/off, run the guide again, uninstall.

## Control it from the iPad (Shortcuts, optional)

You can put buttons like "Connect Mac" or "Keyboard mode" on the iPad's home screen. The iPad talks to the Mac over SSH, which is built into macOS.

**On the Mac (once):**

1. **System Settings › General › Sharing** → turn on **Remote Login**.
2. Write down two things: your Mac **user name** (the name of your home folder, shown in the ⓘ next to Remote Login as `ssh yourname@…`), and the **address**: scroll to the bottom of the Sharing page, **Local hostname**, e.g. `Your-MacBook.local`.

**On the iPad:**

1. Open the **Shortcuts** app and tap **+** to make a new shortcut.
2. Tap **Add Action**, search for **Run Script over SSH**, and add it.
3. Fill it in:
   - **Host:** the address from above, e.g. `Your-MacBook.local`
   - **Port:** `22`
   - **User:** your Mac user name
   - **Authentication:** Password, then your Mac password
   - **Script:** `~/.padbook/padbookctl connect`
4. Add a second action, **Show Result**, so you can see what happened.
5. Rename the shortcut to **Connect Mac**, then tap the share button › **Add to Home Screen**.
6. Make more the same way. Just change the last word of the script:

| Shortcut | Script |
|---|---|
| Connect Mac | `~/.padbook/padbookctl connect` |
| Wireless Sidecar | `~/.padbook/padbookctl wireless` |
| Keyboard & mouse mode | `~/.padbook/padbookctl kvm` |
| Status | `~/.padbook/padbookctl status` |

The first run may ask whether to trust the Mac. Tap **Allow**.

**"Could not connect to the SSH server"?** Most likely the Mac and iPad are on a network that blocks devices from talking to each other (common on school and office Wi‑Fi). Plug in the cable and try again: the shortcut also works over the USB cable. At home on a normal router it works without the cable too.

## FAQ

**Does it work on Apple silicon (M1/M2/M3…) Macs?**
Not yet. This version is for Intel Macs.

**Why do I have to click "Open Anyway"?**
Apple charges $99 a year to sign apps. padbook is free, so it isn't signed. You only need to allow it once. If you prefer Terminal: `xattr -dr com.apple.quarantine /Applications/padbook.app`.

**Will it grab my iPad when I'm just using it nearby?**
No. By default it only connects over the cable. Wireless happens only once after you unplug (if the cable was connected before), or when you press Wireless.

**The keyboard shortcuts don't work.**
Open the Checks tab. If it says Input Monitoring is not granted, open System Settings › Privacy & Security › Input Monitoring and turn on **padkeys**. After updating padbook you may need to turn it off and on again.

**The iPad shows "connection lost" for a moment.**
macOS sometimes drops Sidecar for a second, more often over Wi‑Fi. padbook notices, marks the dot orange, and turns it green again after 30 quiet seconds.

**How do I uninstall?**
Settings tab › **Uninstall…**, then drag padbook from Applications to the Trash.

## Compatibility

| | Status |
|---|---|
| macOS 15 Sequoia | ✓ Tested (15.7) |
| macOS 13 Ventura, 14 Sonoma | Should work, not tested yet |
| Apple silicon Macs | Not supported yet |

Tested on a **MacBook Pro 13-inch 2019, four Thunderbolt 3 ports (MacBookPro15,2), Intel Core i5** with an **iPad Air 13-inch (M3)**. If it works (or doesn't) on your Mac, please open an issue and say which model. It helps a lot.

## Known limitations

- padbook starts Sidecar through parts of macOS that Apple doesn't document. A macOS update could break it. If that happens, please open an issue.
- Wireless Sidecar depends on your network. The cable always works.

<details>
<summary><b>How it works</b></summary>

| Part | Job |
|---|---|
| `padbook.app` | Menu bar app, setup guide, settings, installer. |
| `sidecarctl` | Small command-line tool that lists, connects and disconnects Sidecar through Apple's private SidecarCore framework. |
| `vdisplay` | Keeps a tiny virtual display alive. macOS drops Sidecar if it's the only display, which is exactly the broken-screen case. |
| `sidecar-watch.sh` | Runs in the background: cable in → connect; cable out → one wireless try; handles sleep and wake. |
| `padkeys` | Reads the keyboard for the two shortcuts. Needs Input Monitoring. |
| `padbookctl` | Command line used by the buttons, the shortcuts and iPad Shortcuts: `connect`, `wireless`, `kvm`, `disconnect`, `status`. |

Everything is installed for your user only: files in `~/.padbook`, background services in `~/Library/LaunchAgents/com.padbook.*`, logs in `~/Library/Logs/padbook/`.

</details>

<details>
<summary><b>Build from source</b></summary>

```bash
xcode-select --install        # once, installs Apple's command line tools
git clone https://github.com/RanRuiqian/padbook.git
cd padbook
./build.sh                    # makes build/padbook.app and build/padbook-<version>-intel.dmg
```

Every release on GitHub is built by GitHub Actions from this repository.

</details>

## Contributing

Bug reports and pull requests are welcome. For bigger changes, please open an issue first so we can talk about it.

## License

[MIT](LICENSE)
