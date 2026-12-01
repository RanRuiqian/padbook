# padbook

**Turn an iPad into the screen of an old Intel MacBook, automatically.**
Plug in the cable and Sidecar starts by itself. Unplugging, sleep and wake are handled for you. A MacBook with a broken display becomes useful again.

[中文说明](README.zh-CN.md)

<p align="center"><img src="docs/images/panel-0-en.png" width="420" alt="padbook menu bar panel"></p>

## What it does

- **Auto-connect over USB.** Plug in the iPad and the Mac starts Sidecar on it, even right after a restart with no screen at all (a placeholder virtual display keeps macOS happy).
- **Unplug-safe.** After a wired session, pulling the cable triggers one wireless try (after 35 s, so you have time to unlock the iPad). Plugging back in switches back to wired.
- **Never grabs your iPad by surprise.** By default it only connects over the cable.
- **Menu bar status.** A small dot shows the link and its stability (green = stable, orange = wobbling, red = unstable; it re-checks every 30 s and goes back to green on its own).
- **Two keyboard shortcuts** (optional): `Delete + \ + ]` sleeps the Mac, `Delete + = + -` starts wireless Sidecar.
- **Self-checks** every 30 minutes that the shortcuts still work, with a history log.
- **One app, no Terminal.** Settings are switches, and Uninstall is one button.
- English and Chinese interface (follows your system language).

## Install (about 2 minutes)

1. Download `padbook-x.y.z-intel.dmg` from **[Releases](../../releases)**, open it, and drag **padbook** into **Applications**.
2. **First open only:** double-click padbook. macOS will block it once because the app is not signed with a paid Apple certificate. Click **Done**, then go to **System Settings › Privacy & Security**, scroll down, and click **Open Anyway**.
   <br><img src="docs/images/how-to-open-en.png" width="460" alt="How to open padbook the first time">
3. The setup guide opens. Click **Install**, plug in your iPad, and (optionally) turn on **Input Monitoring** for `padkeys` so the keyboard shortcuts work. The guide shows exactly where to click.

| 1 Welcome | 2 Install | 3 Connect | 4 Shortcuts | 5 Done |
|---|---|---|---|---|
| <img src="docs/images/wizard-0-en.png" width="150"> | <img src="docs/images/wizard-1-en.png" width="150"> | <img src="docs/images/wizard-2-en.png" width="150"> | <img src="docs/images/wizard-3-en.png" width="150"> | <img src="docs/images/wizard-4-en.png" width="150"> |

That's it. padbook starts at every login.

**Things only you can click** (macOS does not let any app do these for you):
- *Open Anyway* the first time (step 2 above).
- *Input Monitoring* for the keyboard shortcuts (optional).
- *Trust This Computer* on the iPad the first time you plug it in.
- For a Mac with a broken screen: turn on *automatic login* (System Settings › Users & Groups). This requires FileVault to be off, so weigh the security trade-off.

## Using it

- **Plug in** → the iPad becomes the Mac's screen.
- **Menu bar dot → Status:** buttons for *Connect*, *Wireless*, *KVM mode* (disconnect Sidecar and use the iPad as an iPad, keeping the Mac's keyboard and trackpad via Universal Control) and *Sleep*.
- **Checks / History / Logs:** see what happened if something goes wrong. *Copy last 80 lines* is handy for bug reports.
- **Settings:** wired-only, unplug fallback and its delay, manual wireless, shortcuts on/off, run the guide again, uninstall.

## Requirements and tested setup

- An **Intel** Mac that supports Sidecar (2016 or later), **macOS 13 Ventura or later**.
- An iPad that supports Sidecar, signed in to the **same Apple ID**, with Bluetooth and Wi‑Fi on.
- Tested on: **MacBook Pro 13-inch 2019, four Thunderbolt 3 ports (MacBookPro15,2), Intel Core i5, macOS Sequoia 15.7** with an **iPad Air 13-inch (M3)**.
- Apple silicon Macs are not supported yet.

## Limitations

- padbook drives Sidecar through Apple's **private** frameworks. A macOS update could break it; please open an issue if that happens.
- Wireless Sidecar depends on your network. On some campus or office Wi‑Fi it is flaky or blocked; the cable always works.
- After updating padbook, macOS may ask you to turn **Input Monitoring** on again for the new `padkeys`.
- The app is ad-hoc signed (not notarized), hence the one-time *Open Anyway*.

## How it works

| Part | Job |
|---|---|
| `padbook.app` | Menu bar UI, setup guide, settings, installer. |
| `sidecarctl` | Tiny Swift CLI around the private SidecarCore framework: list / connect / disconnect. |
| `vdisplay` | Keeps a small virtual display alive so Sidecar is never the only display (macOS drops it otherwise). |
| `sidecar-watch.sh` | Background loop: cable in → connect; cable out → one wireless try; sleep/wake handling. |
| `padkeys` | Reads the keyboard at the HID level for the two shortcuts (needs Input Monitoring). |
| `padbookctl` | Command line: `padbookctl connect | wireless | kvm | disconnect | status`. |

Everything is installed per user into `~/.padbook` with LaunchAgents in `~/Library/LaunchAgents/com.padbook.*`. Logs: `~/Library/Logs/padbook/`. No admin rights needed.

## Build from source

```bash
xcode-select --install     # once
./build.sh                 # -> build/padbook.app and build/padbook-<version>-intel.dmg
```
GitHub Actions builds the DMG for every tag `v*` and attaches it to the release.

## License

MIT
