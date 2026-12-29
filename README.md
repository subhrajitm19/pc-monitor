<h1 align="center">PC Monitor</h1>

<p align="center">See how your Windows PC is doing, and control it, from your Android phone or tablet.<br>Works on your home Wi-Fi. No account and no cloud.</p>

<p align="center">
  <img src="docs/screenshots/phone-home.png" width="230" alt="Phone: processor, graphics card and memory at a glance">
  <img src="docs/screenshots/phone-alerts.png" width="230" alt="Phone: smart alerts">
  <img src="docs/screenshots/phone-programs.png" width="230" alt="Phone: running programs">
</p>

> **Beta.** Most testing so far has been on simulated devices, plus use on one Windows 11 PC. Expect rough edges, and please [report what you find](../../issues).

## What it does

- **Live readings:** temperatures, load, memory, fans, power, drives and network, updated every second.
- **Tap for the reason:** tap a card to see which programs are behind it, with a graph and every reading.
- **Trends:** compare a day, week or month with the one before. See whether cooling got worse and when a drive could be full.
- **Smart alerts:** the PC learns for 7 days what is normal, then tells you when something is not, why, and what can help.
- **Gaming view:** notices when a game starts and shows six large readings. It only watches and changes nothing.
- **Control:** end or pause a program, or put the PC to sleep, restart it or shut it down.
- **On the PC too:** the same information on a page that opens only on that PC.

<p align="center"><img src="docs/screenshots/pc-trends.png" width="760" alt="PC page: Trends"></p>
<p align="center"><img src="docs/screenshots/tablet-home.png" width="760" alt="Tablet layout"></p>

<sub>The pictures show sample data.</sub>

## Set up

You need a Windows 11 PC and an Android 7.0 or newer phone or tablet on the same Wi-Fi.

1. **On the PC:** download the helper zip from [Releases](../../releases), extract it and double-click `Install.bat`. Choose **Yes** when Windows asks. It does the rest and closes.
2. **On the phone:** download the APK from [Releases](../../releases) and open it. Android asks you to allow installing from your browser or file app.
3. **Pair them:** open the app. It finds the PC and shows a 6-digit code, and the PC shows one too. If they match, tap **Codes match** on the phone and click **Yes** on the PC.

If something still needs you, such as marking your home network as private, the PC page lists it under **Finish setting up**.

Away from home, the app can reach the PC over [Tailscale](https://tailscale.com) if both have it. This is optional.

## Is it safe?

The helper runs with full rights on your PC, and **every phone you pair can end programs and shut the PC down**. Pair only phones you trust, and click **Yes** only when the codes match.

- The connection is encrypted, and the phone accepts only the PC it was paired with.
- Each phone has its own key, and you can remove a phone at any time on the PC page.
- Your readings stay on your PC and your paired phones. The helper sends them elsewhere only if you set up Telegram alerts yourself.
- Never forward its ports on your router.

Read [SECURITY.md](SECURITY.md) for the details and known limits.

## Remove it

Run `uninstall.ps1` from the helper zip in an administrator PowerShell, then uninstall the app. PawnIO, the optional sensor driver, is removed separately.

## More

- [Guide](docs/GUIDE.md): pairing, games, trends, alerts and the PC page
- [What changed](RELEASE-NOTES.md)
- [Build it yourself](docs/DEVELOPMENT.md)

## License

[MIT](LICENSE). It downloads or works with other software, listed in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
