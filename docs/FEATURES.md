# All features

Everything in PC Monitor 19. What you see depends on what your PC reports. A reading that Windows or the hardware does not give is shown as missing, not as zero.

## Live readings

- Processor: load, each core, temperature, clock and power
- Graphics card: load, temperature, hot spot, clock, power, fan and graphics memory
- Memory: used, available, and the page file kept apart
- Drives: space, temperature, remaining life, read and write speed
- Network: download, upload and totals
- Fans and other temperatures on the motherboard
- Every sensor in one searchable list, with its lowest and highest value
- New readings every second, or every 2 or 5 seconds if you prefer

## Home, your way

- Three views: **Detail** with everything, **Glance** for a quick look, **Gaming** with six large readings
- Tap a card to see the programs behind it, a graph and its readings. Processor, graphics card, memory and network have graphs of 1 and 24 hours
- A status line names what needs attention, and a **Since** row says what happened while you were away
- **Edit** moves and hides cards for each view, and pins up to 8 readings on top of Detail and Glance
- Five accent colours and a pure black background
- Home screen **widget** with a refresh button
- Pause and resume the readings, keep the screen on, and choose a live graph of 2, 5 or 15 minutes

## Programs

- Which programs use the most processor, graphics card, memory or disk, with search and sorting
- End, pause or resume a program, or give it low priority so that others go first
- Choose several programs at once
- **Tell me when done**: a notice when a program closes
- The PC page refuses to end or pause important parts of Windows. The app warns first, but a phone can still end them
- One process at a time, if you want: its number, parent, Python script, graphics memory and connections, with its child processes

## Power

- Sleep, restart or shut down the PC, with 30 seconds to cancel
- Restart and shut down close programs without saving, and the app says so first

## Games

- Notices games from Steam, Xbox, Epic, GOG, EA, Riot and Ubisoft. Add any other with one switch
- Asks once about a program that keeps the graphics card busy: is it a game? Every change can be undone
- Opens the Gaming view by itself when a game starts, if you want that
- A name and alert levels for each game
- After a game: play time, highest temperatures and a graph
- It only watches. It measures no frame rates, changes nothing and opens no game files. It can be switched off

## Trends

- Day, week or month, compared with the one before
- What changed, in plain words
- **Cooling check**: the temperature at the same load, now and a month ago
- **Storage forecast**: when a drive could be full
- **Your day**: load per hour, what you played, and a list of events, with graphs of 1, 6 and 24 hours
- When your PC is busy, hour by hour, and its busiest time in words
- Electricity used by the processor and graphics card, not the whole PC
- Games and programs compared
- Hourly numbers for 90 days and daily ones for about a year
- Says when there is not enough data yet, and when it will be ready
- Save as CSV on the PC page

## Alerts

- **Smart alerts** learn for 7 days what is normal for your PC (14 for drives): hotter than usual, a drive filling up, a program using more and more, a fan that stopped, drive health falling
- Each says why, what was running and what can help
- Smart alerts: one per problem, and usually one when it is over. Fixed limits repeat every 30 minutes
- **Fewer like this**, few, normal or more, a switch for each kind, quiet hours at night, and a weekly summary. Fixed limits and a stopped fan still come through in quiet hours
- **Fixed limits** for processor and graphics temperature, memory and drives
- On the phone, and over [Telegram](GUIDE.md#telegram-messages) if you set it up. Smart alerts also appear as a Windows notice
- Tap a notification to open its alert. New ones are marked and counted
- Temperature levels of its own for each phone, with vibration

## Connection

- Finds the PC by itself. There is nothing to type, but you can type an address or PC name if you prefer
- Pairing with a 6-digit code on both sides, and **Yes** on the PC
- Encrypted. The phone accepts only the PC it was paired with
- Each phone has its own key. Rename or remove phones on the PC, up to 10
- Reconnects by itself after a pause, a network change or sleep
- Last readings stay on screen while the PC is away

## Away from home, with Tailscale

- Reach the PC from mobile data or another Wi-Fi through [Tailscale](TAILSCALE.md), without opening ports on the router
- **Auto** uses home Wi-Fi when it can and Tailscale when it cannot, or choose a route yourself
- One pairing counts for both routes, and pairing over Tailscale is possible too
- The app and the PC page show which route is used
- Says when Tailscale is off, with a button to open it
- The firewall opens to Tailscale only on its own adapter

## Tablets

- The same app, upright, sideways and in split screen
- Lists and details side by side where there is room

## The page on the PC

- Opens only on that PC, at http://localhost:8086, from the desktop shortcut or the icon near the clock
- Overview, Programs, Trends, Alerts, Activity, Sensors and Settings
- Every card, reading, program and event opens its details
- Search with Ctrl+K, and number keys for the pages
- Decide what phones may do: manage programs, and use power controls
- A notice when a phone connects
- The last 24 hours as CSV, and a button that clears the history
- Facts about the PC, and what is higher or lower than usual
- Ending or pausing a program there needs **Yes** in a Windows box
- Troubleshoot: connection checks, and what the helper itself uses

## Setup

- One double-click and **Yes**. No questions and no keys to press
- An update keeps phones, settings and history, and goes back by itself if the new version does not start

## Privacy

- No account, no cloud, no ads, no tracking
- Readings stay on your PC and your phones, unless you set up Telegram messages
