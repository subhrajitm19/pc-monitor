# Install PC Monitor

Two parts work together: a **helper** on the PC and an **app** on the phone or tablet. Install the helper first.

## What you need

| | |
|---|---|
| PC | Windows 11, a Windows account with administrator rights, and an internet connection during setup |
| Phone or tablet | Android 7.0 or newer |
| Network | Both on the same Wi-Fi or home network. A guest network often keeps devices apart |

Windows 10 has not been tried.

## 1. Set up the PC

1. Open [Releases](https://github.com/subhrajitm19/pc-monitor/releases) and download `PC-Monitor-helper-….zip`. It is under **Assets**. Do not take **Source code**.
2. Right-click the ZIP and choose **Extract all**. Do not run it from inside the ZIP.
3. Open the extracted folder and double-click **Install.bat**.
4. Windows asks whether Windows PowerShell may make changes. Choose **Yes**.
5. Wait. There is nothing to press. The window closes by itself, and the PC Monitor page opens in your browser.

If Windows shows a blue **Windows protected your PC** box first, that is because the file is new and not signed with a paid certificate. [Check your download](#check-your-downloads), then choose **More info** and **Run anyway**.

If there is no **Run anyway**, Windows **Smart App Control** may be blocking the file. PC Monitor is not signed, so it cannot be installed while that is on. Turning it off lowers protection for the whole PC, and some Windows versions cannot turn it on again without a reinstall. If you are unsure, leave it on and do not install PC Monitor.

**What the setup does:**

- Copies the helper to `C:\Program Files\PCMonitorHelper` and starts it with Windows.
- Downloads the sensor library, LibreHardwareMonitor 0.9.6, from its official release and checks it.
- Makes a certificate on your PC, so that the connection is encrypted.
- Opens one port in the Windows firewall, for your own network and, if you have it, Tailscale.
- Adds a **PC Monitor settings** shortcut to the desktop and an icon near the clock.

## 2. Install the app

1. On the phone or tablet, open [Releases](https://github.com/subhrajitm19/pc-monitor/releases) and download `PC-Monitor-….apk`.
2. Open the file. If Android says that your browser or file app may not install apps, open the setting it offers, allow it, and go back.
3. Choose **Install**. Play Protect may say that it does not know the app.

**If Android refuses because the developer is not verified:** Google has begun to check who makes an app, first in Brazil, Indonesia, Singapore and Thailand, and plans to do so everywhere from 2027. PC Monitor is not registered yet. Android then offers an "advanced flow" for apps from unverified developers, which includes a one-day wait. [Google's explanation](https://developer.android.com/developer-verification/guides/faq).

## 3. Pair them

<img src="screenshots/phone-pairing.png" width="260" align="right" alt="The app shows a 6-digit code and asks whether the PC shows the same">

1. On the PC page (http://localhost:8086), choose **This is my home network** if it is listed, and **Yes** when Windows asks. Do this only at home. Without it, the phone cannot find the PC.
2. Keep the PC unlocked and signed in.
3. Open PC Monitor on the phone and tap **Find my PC**.
4. The phone and the PC each show a 6-digit code. **Compare them.**
5. If they are the same, tap **Codes match** on the phone.
6. Click **Yes** on the PC.

If the codes differ, tap **They are different** and click **No**. Another device may be in between.

You do this once for each phone or tablet, up to 10.

<br clear="right">

## 4. Finish setting up

The PC page lists anything left to do under **Finish setting up**.

- **Install PawnIO** is your choice. It is a separate open source driver that some PCs need for processor temperature and fan speeds. You may have to restart.

You may also want to:

- Add the **widget**: hold an empty spot on the home screen, then Widgets, then PC Monitor.
- Switch on **Notify me about alerts** in the app's Settings.
- Switch off **Manage programs** or **Power controls** on the PC page, if phones should only look.

## Away from home (optional)

With Tailscale on the PC and the phone, the app also works from mobile data or another Wi-Fi. Install Tailscale on the PC first, or run `Install.bat` again afterwards. All steps: [Use PC Monitor away from home](TAILSCALE.md).

## Check your downloads

Each release has a `SHA256SUMS.txt`. In PowerShell, in the folder with your download:

```powershell
Get-FileHash .\PC-Monitor-* -Algorithm SHA256
```

The values must be the same as in `SHA256SUMS.txt`. Capital or small letters make no difference. The app is always signed with the same key. Its certificate has this SHA-256:

```
05abb74521588a1cc8dd38b0903a03be9dadc3508bc3e08eafca2bbac57dac7d
```

With the Android SDK you can see it with `apksigner verify --print-certs PC-Monitor-….apk`.

## Update

PC Monitor does not tell you about new versions. To hear about them, sign in to GitHub, open the [repository](https://github.com/subhrajitm19/pc-monitor) and choose **Watch > Custom > Releases**. Or look at [Releases](https://github.com/subhrajitm19/pc-monitor/releases) now and then.

1. Download the new helper ZIP, extract it and run `Install.bat`.
2. Open the new APK and choose **Update**. Do not uninstall first.

Phones stay paired, and history, games and settings are kept. If the new helper does not start, the setup brings the earlier one back. If the PC loses power during an update, run `Install.bat` again.

## Remove PC Monitor

1. On the PC, open the extracted helper folder. If you no longer have it, download and extract the helper ZIP again. Right-click `uninstall.ps1` and choose **Copy as path**. In the Start menu, type `PowerShell`, right-click **Windows PowerShell** and choose **Run as administrator**.
2. Type the first part of this line, then paste the path, and press Enter:

   ```powershell
   powershell -ExecutionPolicy Bypass -File "C:\path\to\the\folder\uninstall.ps1"
   ```

   This removes the helper, its settings, phones, history, certificate, firewall rules and shortcut.
3. If you installed PawnIO and nothing else uses it, remove it in Windows **Settings > Apps**.
4. Uninstall the app on the phone.

Something went wrong? See [Troubleshooting](TROUBLESHOOTING.md).
