# Troubleshooting

Look first at the PC page, **Settings > Troubleshoot**. It checks the connection and says what to do.

## Setup on the PC

| What you see | What to do |
|---|---|
| "Extract the ZIP first" | Right-click the ZIP, choose **Extract all**, and open `Install.bat` in the new folder. |
| "Windows protected your PC" | [Check your download](INSTALL.md#check-your-downloads), then **More info** and **Run anyway**. |
| Blocked, without **Run anyway** | See [Set up the PC](INSTALL.md#1-set-up-the-pc) about Smart App Control. |
| "Windows stopped the setup before it began" | Security software or a company rule blocks scripts. On a work PC, ask who manages it. |
| "The sensor library could not be downloaded" | Check the internet connection and choose **Retry**. |
| "The helper did not start" | Restart the PC and run `Install.bat` again. |
| Setup finished, but no page opened | Double-click **PC Monitor settings** on the desktop, or open http://localhost:8086 on the PC. |
| No icon near the clock | Sign out of Windows and in again. |

The setup writes what it did to `C:\Program Files\PCMonitorHelper\install.log`.

## Installing the app

| What you see | What to do |
|---|---|
| "For your security, your phone can't install unknown apps" | Open the setting Android offers, allow it for that app, and go back. |
| The developer is not verified | See [Install the app](INSTALL.md#2-install-the-app). |
| "App not installed" or a conflict with an existing package | An app with the same name but another signature is installed, for example one you built yourself. Uninstall it first. You then pair again. |

## Pairing and connecting

| What the app says | What to do |
|---|---|
| **No PC found** | Is the PC awake, has `Install.bat` been run, and are both on the same home network (the PC may use a cable)? Leave guest networks. On the PC page, look for **This is my home network**. |
| **No answer on your PC** | Unlock the PC, try again and click **Yes** within 60 seconds. |
| **Your PC could not ask you** | Unlock the PC and sign in to Windows. |
| **Your PC said no** | Wait a minute and try again. |
| **Your PC is still busy** | Close any open box on the PC. If it repeats, press **Start pairing** on the PC page. |
| **Click No on your PC** (codes differ) | Check that you are on your own Wi-Fi before you try again. |
| **Check the time** | Turn on automatic time on both. |
| **The encrypted connection failed** | Run `Install.bat` again. If security software inspects HTTPS, exclude the PC Monitor port there (8088, 8098 or 8108). |
| **Can't reach your PC** | It may be asleep or off. The app reconnects by itself. Away from home, turn Tailscale on. More in [Tailscale](TAILSCALE.md#it-does-not-connect). |

## Readings

- **No processor temperature or fans:** install PawnIO from the PC page and restart the PC. Some PCs do not report them.
- **No graphics card readings:** update its driver.
- **Trends are empty:** they fill in while the PC is on. A comparison needs both periods.
- **No smart alerts:** learning takes 7 days on which the PC was on for an hour or more, and 14 for the drive forecast.
- **No notifications:** switch on **Notify me about alerts** in the app, allow notifications in Android, and take PC Monitor out of battery saving.

## Still stuck?

[Open an issue](https://github.com/subhrajitm19/pc-monitor/issues/new/choose) with your PC Monitor version (the number in the name of the file you downloaded), Windows version, phone and Android version, and what you see. Before you attach `install.log` or a picture, check it for names you do not want to share.
