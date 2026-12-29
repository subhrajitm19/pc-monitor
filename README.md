<p align="center"><img src="docs/images/logo.svg" width="112" alt="PC Monitor logo"></p>
<h1 align="center">PC Monitor</h1>

<p align="center">See how your Windows PC is doing, and control it, from your Android phone or tablet.<br>On your home Wi-Fi, or from anywhere with Tailscale. No PC Monitor account, no cloud, no ads.</p>

<p align="center">
  <a href="https://github.com/subhrajitm19/pc-monitor/actions/workflows/build.yml"><img src="https://github.com/subhrajitm19/pc-monitor/actions/workflows/build.yml/badge.svg" alt="Build status"></a>
  <img src="https://img.shields.io/badge/status-public_beta-5FC9BE" alt="Status: public beta">
  <img src="https://img.shields.io/badge/PC-Windows_11-0E1218" alt="PC: Windows 11">
  <img src="https://img.shields.io/badge/phone-Android_7.0+-0E1218" alt="Phone: Android 7.0 or newer">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-0E1218" alt="License: MIT"></a>
</p>

<p align="center">
  <b>Download 19.0 beta:</b>
  <a href="https://github.com/subhrajitm19/pc-monitor/releases/download/v19.0-beta.1/PC-Monitor-helper-19.0.zip"><b>1. For the PC (ZIP)</b></a> ·
  <a href="https://github.com/subhrajitm19/pc-monitor/releases/download/v19.0-beta.1/PC-Monitor-19.0.apk"><b>2. For the phone or tablet (APK)</b></a>
</p>

<p align="center">
  <a href="https://github.com/subhrajitm19/pc-monitor/releases">All releases</a> ·
  <a href="docs/INSTALL.md">Install</a> ·
  <a href="docs/FEATURES.md">All features</a> ·
  <a href="docs/TROUBLESHOOTING.md">Help</a> ·
  <a href="SECURITY.md">Security</a>
</p>

https://github.com/user-attachments/assets/1c0a139a-7101-4912-93f9-1abe8980239f

<p align="center">
  <img src="docs/screenshots/phone-home.png" width="240" alt="Phone, Home: processor, graphics card and memory">
  <img src="docs/screenshots/phone-alerts.png" width="240" alt="Phone, Alerts: GPU hotter than usual, a program using more memory, a drive filling up">
  <img src="docs/screenshots/phone-trends.png" width="240" alt="Phone, Trends: this week compared with the week before">
</p>

> [!WARNING]
> **This is a beta.** It has been tried on one person's Windows 11 PC, phone and tablet. Other hardware, and many of the failure cases, have been tested only in simulation. Read [what to know first](#know-this-before-you-install), and please [report what you find](https://github.com/subhrajitm19/pc-monitor/issues/new/choose).

## Contents

[What it does](#what-it-does) · [Install](#install) · [Know this before you install](#know-this-before-you-install) · [Away from home](#away-from-home-with-tailscale) · [How it works](#how-it-works) · [Known issues](#known-issues) · [Update or remove](#update-or-remove) · [Help and contributing](#help-and-contributing)

## What it does

| | |
|---|---|
| **Live readings** | Temperatures, load, memory, fans, power, drives and network, every second |
| **The reason behind it** | Tap a card to see which programs are responsible, with a graph and every reading |
| **Trends** | A day, week or month against the one before, a cooling check, and when a drive could be full |
| **Smart alerts** | Learns for 7 days what is normal for your PC (14 for drives filling up), then says what is not, why, and what can help |
| **Games** | Notices when a game starts and shows six large readings. It only watches |
| **At home and away** | Home Wi-Fi, and [Tailscale](docs/TAILSCALE.md) when you are out. The app switches by itself |
| **Control** | End, pause or slow down a program. Sleep, restart or shut down the PC |
| **Phone, tablet and PC** | One app for phones and tablets, a home screen widget, and a full page on the PC itself |

The complete list is in [All features](docs/FEATURES.md).

<p align="center"><img src="docs/screenshots/pc-overview.png" width="780" alt="The page on the PC: Overview, with the details of a drive open"></p>
<p align="center"><img src="docs/screenshots/tablet-home.png" width="780" alt="Tablet layout"></p>
<p align="center"><sub>All pictures show sample data.</sub></p>

## Install

You need a **Windows 11** PC with administrator rights, and a phone or tablet with **Android 7.0 or newer**, on the same home network. The PC may use a cable.

1. **PC.** Download [`PC-Monitor-helper-19.0.zip`](https://github.com/subhrajitm19/pc-monitor/releases/download/v19.0-beta.1/PC-Monitor-helper-19.0.zip), choose **Extract all**, and double-click `Install.bat` in the extracted folder. Choose **Yes** when Windows asks. The window does the rest and closes by itself.
2. **Phone.** Download [`PC-Monitor-19.0.apk`](https://github.com/subhrajitm19/pc-monitor/releases/download/v19.0-beta.1/PC-Monitor-19.0.apk) and open it. Android asks you to allow installing from that app.
3. **Pair.** On the PC page that opened, choose **This is my home network** if it is listed, but only at home. Then open PC Monitor and tap **Find my PC**. The phone and the PC show a 6-digit code. If they are the same, tap **Codes match** on the phone, then click **Yes** on the PC.

Pictures, download checks and what to do when something is blocked: [step by step](docs/INSTALL.md).

## Know this before you install

- **A paired phone can control your PC.** It can end programs and shut the PC down. Pair only phones you trust. You can switch these rights off, or remove a phone, on the PC page.
- **The helper runs with full rights on your PC** (as SYSTEM), because Windows gives sensor readings and control only that way. It is all readable PowerShell and C# in [`pc-helper/`](pc-helper).
- **Windows or Android may warn you.** The app is not from the Play Store, and the helper is not signed with a paid certificate. Download only from this repository's Releases page and [check the file](docs/INSTALL.md#check-your-downloads).
- **Never forward its ports on your router.** To use it away from home, use [Tailscale](#away-from-home-with-tailscale).
- **Processor temperature and fan speeds may need a driver.** [PawnIO](https://pawnio.eu) is separate and optional, and the PC page offers it.
- **Anyone who can sign in to your PC**, also without administrator rights, can open the PC page, read recent history, pair a phone and change what phones may do. See [Known issues](#known-issues).

## Away from home, with Tailscale

Reach your PC from mobile data or any other Wi-Fi, without opening anything on your router. [Tailscale](https://tailscale.com) is a separate app that joins your own devices into one private network. It is optional.

1. Install Tailscale on the PC and on the phone or tablet, and sign in to both with the **same account**.
2. Run `Install.bat` on the PC, again if PC Monitor was already installed, so that the firewall lets Tailscale in.
3. Pair at home as usual. The app learns both routes. On **Auto** it uses home Wi-Fi when it can and Tailscale when it cannot.

Everything works as at home, and only paired phones get in. Already paired, or something does not connect? See [Use PC Monitor away from home](docs/TAILSCALE.md).

## How it works

```mermaid
flowchart LR
  A["Phone or tablet<br>PC Monitor app"] -- "Encrypted, on your Wi-Fi<br>or over Tailscale" --> B["PC Monitor helper<br>on your PC"]
  B --> C["Windows and<br>LibreHardwareMonitor"]
  D["Browser on the PC"] -- "This PC only" --> B
```

The helper reads the sensors and gives readings only to paired phones. Your readings stay on your PC and your phones. There is no server of ours in between. The helper goes online only to download the sensor library during setup, to install PawnIO if you choose that, and to send Telegram messages if you set them up.

## Known issues

- **Every Windows account on the PC can read** recent readings and the log of ended programs and power actions. Phone keys, trends and games are protected.
- Quiet hours (23:00 to 08:00) can be switched on and off, but their times cannot be changed on a screen yet.
- While the app is closed, it checks for alerts about every 15 minutes. Android may make that longer.
- Windows 10 has not been tried.

The full list is in [Known issues](docs/KNOWN-ISSUES.md).

## Update or remove

**Update:** PC Monitor does not check for new versions, so look at [Releases](https://github.com/subhrajitm19/pc-monitor/releases) now and then. Run the new `Install.bat`, then open the new APK and choose **Update**. Phones stay paired, and history and settings are kept.
**Remove:** see [Remove PC Monitor](docs/INSTALL.md#remove-pc-monitor).

## Help and contributing

- Something does not work: [Troubleshooting](docs/TROUBLESHOOTING.md), then [open an issue](https://github.com/subhrajitm19/pc-monitor/issues/new/choose).
- A security problem: do not open an issue. See [SECURITY.md](SECURITY.md).
- Reports from other PCs, phones and tablets help most right now. To change code, start with [CONTRIBUTING.md](CONTRIBUTING.md).
- [Guide](docs/GUIDE.md) · [What changed](RELEASE-NOTES.md) · [Build it yourself](docs/DEVELOPMENT.md)

## Thanks and license

Sensor readings come from [LibreHardwareMonitor](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor). The typeface is [Inter](https://rsms.me/inter/). PC Monitor is not connected with either project, nor with Microsoft, Google or Tailscale.

[MIT license](LICENSE). Other software it uses is listed in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
