# Guide

How PC Monitor works once it is set up. To install it, see [Install](INSTALL.md). For a list of everything it does, see [All features](FEATURES.md).

## Pairing and installation details

To pair another phone later, or after removing phones, tap **Find my PC** in the app, compare the codes, tap **Codes match** and click **Yes** on the PC. The PC must be unlocked and signed in to show the box. If nobody answers, try again at once; after **No**, wait a minute. Updating the helper keeps your phone paired, and if the PC's address changes the app finds it again.
For use away from home, see [Tailscale](TAILSCALE.md). If the PC and phone both have Tailscale switched on, the phone can also find the PC from another network. Press **Start pairing** on the PC's settings page first: it lets phones find the PC over Tailscale for 10 minutes. A new install does this by itself. Pairing on home Wi-Fi does not need it.

The helper installs to `C:\Program Files\PCMonitorHelper`, runs at startup as a scheduled task under SYSTEM and listens on port 8088 for phones (8098 or 8108 if another program uses it). Its settings page is on port 8086, for this PC only.
Each version is in its own `app-...` folder there; settings, phones and history are beside it and are kept. `install.log` there tells what the setup did. If you install Tailscale later, run `Install.bat` again so that the firewall lets it in.
To remove everything, follow [Remove PC Monitor](INSTALL.md#remove-pc-monitor).

**Find my PC** checks the other addresses in the phone's local /24 network on ports 8088, 8098, 8108 and, for older helpers, 8086. It sends no key while searching. Over Tailscale, during those 10 minutes the helper connects to the Android devices on your tailnet on port 8087, where the app is listening.

## Home and games

**Edit** on Home changes the view you are looking at: move cards with the arrows, hide them with their switch, and add up to 8 pinned readings that stay at the top of Detail and Glance.

Noticing games is on unless you switched it off, and an update keeps your choice. Switch it off under **Settings > Games** in the app or **Notice games** on the PC page; while it is off the PC does not look for games. When it is on:

- The PC notices games from Steam, Xbox, Epic, GOG, EA, Riot and Ubisoft folders. For any other game, switch it on under **Programs > Games** in the app or **Games** on the PC page. A program that keeps the graphics card busy for a while is asked about once.
- The Gaming view shows six large readings and opens by itself when a game starts. A view you pick by hand stays. Turned sideways, the view fills the screen.
- Each game can have its own name and its own GPU and CPU alert levels, which count only while it runs.
- When a game ends you get its play time and highest temperatures.

It only watches. It does not measure frame rates, change anything about the game or the PC, or open the game's files.

## Trends and alerts

In the app both are under **Activity**. On the PC page they are two items in the menu.

- Everything is worked out on the PC itself, from readings it takes every 30 seconds. Nothing is sent to anyone else, unless you set up [Telegram](#telegram-messages).
- The PC keeps hourly numbers for 90 days and daily ones for about a year, in a folder only administrators can open. Hours that the PC was off are gaps, not zeros.
- A comparison starts when both periods have enough readings, and says when that will be. Learning takes 7 days on which the PC was on for an hour or more, and 14 for the drive forecast.
- A smart alert comes once, and usually once more when it is over. A drive forecast also comes again when the date is within two weeks. A fixed limit repeats every 30 minutes while it is exceeded, and does not say when it is over. **Fewer like this** makes that kind of alert rarer for that part or program; a second press stops it. Both can be undone under **Alert settings**.
- Alert settings: all smart alerts on or off, few, normal or more, a switch per kind, quiet hours (23:00 to 08:00) and a summary on Sunday at 19:00. In quiet hours, fixed limits and a stopped fan still come through; other alerts that are still going on are told in the morning. The switches are shared by the PC and all phones.
- **Few** sends no blue drive forecasts and waits longer before other alerts. The weekly summary and the message that an alert is over still come. A drive forecast is blue, and orange when the date is within two weeks. It is an estimate from the last 30 days. "Fan stopped" needs a PC that reports its fans.
- **Clear** in Activity on the PC page erases trends and alerts too, and learning starts again. Settings stay.

## Settings on the PC

After installing, open http://localhost:8086/ on the PC (or the **PC Monitor settings** shortcut, or the tray icon). It has live readings, graphs of up to 24 hours, every sensor with its lowest and highest value, drives, all programs with what they use, games, an activity list you can download, and connection checks. Every card, reading, program and event can be clicked for details. A program can be ended or paused there: Windows itself then asks, and only after **Yes** does it happen. Press Ctrl+K to search for a page or action. The page shows which phones are connected and whether each came over Home Wi-Fi or Tailscale, and lets you pair a phone, remove all phones, set alert levels, and block phones from ending programs or shutting the PC down. A notice appears when a phone connects, and not again when it only switches between Wi-Fi and Tailscale. The app can change the notice and the alert levels; only the PC can change what phones are allowed to do.

The page is served to the PC itself only, never to the network. Anyone signed in to that PC, or any program running on it, can open it and see the names of running programs and games. Because of that, ending or pausing a program there always needs a click in a Windows box, and parts of Windows are refused.

## Telegram messages

Optional, and off until you set it up. The helper then sends every event to your own Telegram bot: alerts, phones that connect, ended programs with their names, and, at 21:00 on days with events, the number of alerts. These messages pass through Telegram's servers.

1. In Telegram, make a bot with **@BotFather** and copy its token. Send your bot a message, and find your chat id.
2. On the PC, open Notepad as administrator and open `C:\Program Files\PCMonitorHelper\config.json`.
3. Fill in `telegramToken` and `telegramChatId`, between the quotes, and save.
4. Restart the PC now. Do not change PC settings on the page or in the app before that, or the token is overwritten.

Keep the token to yourself. Whoever has it can use your bot. The file can be read only by administrators.
