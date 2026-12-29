> 19.0 is the first public version. Older versions were private and cannot be downloaded. Their notes are kept as history.

# PC Monitor 19.0 - tablets, an installer that needs nothing from you, and less work for the PC

Version code 40, version name 19.0. Package unchanged. Update both sides: run Install.bat on the PC, then update the app. Either order works. You do not pair again, and your history, settings and games are kept.

Installing
- Double-click Install.bat and choose Yes. There is no key to press and nothing to answer. The window closes by itself, and the PC page opens after every setup and update.
- An update is made ready beside the version that runs. Phones wait only while the new one starts. If it does not start, the earlier one runs again. The sensor library is downloaded only when it is missing or changed.
- If something fails, a Windows box says what happened, with Retry and Cancel. Starting it twice, or from inside the ZIP, says so.

Tablets
- The same APK now fits tablets, upright and sideways, and split screen. Phones look as in 18.
- Programs and Alerts show the list and what you chose beside each other. Without a choice, Programs shows what is used now and which programs use the most.
- Games, Trends, Settings and the pages for the processor, graphics and so on use two columns. Gaming shows six large readings without scrolling.
- Text and buttons are larger. Smaller tablets, narrow split screens and large Android text get one column.
- Turning the tablet keeps the program or alert you opened, your search and what you were typing. New readings never move a list.

PC page
- Finish setting up, on Overview: mark your home network as private, install PawnIO for processor temperature and fans, connect a phone. Each is your choice, Windows asks first, and Not now hides it. The buttons stay in Settings, Troubleshoot.
- What the helper uses, in Settings, Troubleshoot: its own processor time, memory and how long listing programs takes.

Speed
- First readings come about 10% sooner in our tests.
- Trends for a day redraws faster on phones.
- The PC does much less work to list programs. The time on your PC is shown in Settings, Troubleshoot. If Windows does not answer as expected, the way of 18 is used.
- The PC page is kept ready instead of being made again for each visit. The helper searches for phones over Tailscale only while pairing is open.
- Just after the PC or the helper started, the app and the page say Loading instead of showing an error.

Good to know
- The helper now lives in a folder per version inside C:\Program Files\PCMonitorHelper. uninstall.ps1 removes all of it.
- If phones could connect before and the new version cannot set up encryption, the installer brings the earlier version back.
- If the PC loses power during an update, run Install.bat again.
- Tests: `tests/installer/run.sh` and `tests/programs.test.ps1` are new. They use stand-ins for Windows, and PowerShell 7 on Linux. `tests/tablet.cjs` and `tests/phones-same.cjs` are new and use a browser. Version 19.0 is a public beta. It has been tried on one person's Windows 11 PC, phone and tablet. The page that opens after an update was checked only in simulation.

# PC Monitor 18.0 - trends, smart alerts and a connection that comes back by itself

Version code 38, version name 18.0. Package unchanged. Update both sides: run Install.bat on the PC, then update the app. Either order works. Trends and smart alerts need the new PC helper. You do not pair again, and your history, settings and games are kept. Hours already saved are taken into the trends.

Connection
- The app reconnects at once when you come back to it, and by itself when the network returns. You no longer need to open the page on the PC. Coming back always resumes, also after a pause by hand.
- While it reconnects, the last readings stay on the screen. Only after 10 seconds does it say that the PC cannot be reached, and it keeps trying. A PC with a new address is looked for at the same time.
- The PC helper no longer waits for Windows. Listing programs or reading sensors used to hold up every other request for a second or more.

Trends (app: Activity. PC page: Trends)
- Day, Week and Month against the period before: what changed, GPU and CPU temperature, loads, RAM and electricity, average and highest.
- Cooling check: the temperature at the same load, now and in the month before. When your PC is busy, by hour. When a drive could be full. Games and programs compared.
- Hours that the PC was off are shown as off, and the time before the first reading as not recorded yet. Too little data says so, and when it is ready. On the PC page a period can be saved as CSV.
- Your day, all events and the 1, 6 and 24 hour graphs are still there, under Trends, Day.

Smart alerts (app: Activity. PC page: Alerts)
- Hotter than usual, drive filling up, a program using more and more memory or busy for hours, a fan stopped while hot, drive health falling. The PC learns what is normal for 7 days first.
- One alert per problem and one when it is over, each with why, what was running and what can help. The same words on the phone, in the Windows notice and in Telegram. Tapping one opens it.
- Home shows only what needs you (orange). A drive forecast is blue until the date is within two weeks. Few means orange only.
- "Fewer like this" with Undo, Few / Normal / More, a switch for each kind, quiet hours and a weekly summary on Sunday. Fixed limits work as before.

PC page
- The menu has two new items. The number keys follow the menu: 3 is Trends, 4 is Alerts, 5 Activity, 6 Sensors, 7 Settings.
- "Clear" in Activity now also erases trends and alerts, and says so first.

Good to know
- New permission: the app sees whether there is a network, to reconnect at the right moment. It is not asked for.
- To go back to 17.5: run 17.5's Install.bat, uninstall the app, install 17.5 and pair once. 17.5 ignores the saved trends.
- Tests: `tests/trends.test.ps1`, `tests/trends-screens.cjs` and `tests/reconnect.cjs` are new, and the pairing suite has tests for speed and trends. They use simulated readings, games and Windows boxes, and PowerShell 7 on Linux. Version 18.0 has not been tried on a real PC and phone.

# PC Monitor 17.5 - tap anything, games made simple, a new PC page

Version code 37, version name 17.5. Package unchanged. Update both sides: run Install.bat on the PC, then update the app. Either order works, but the new graphs, the games list and the question about a busy program need the new PC helper. You do not pair again.

Phone
- Every card on Home opens a page: the programs using that part right now, a graph (1 hour or 24 hours) with the alert level and marks for warnings and games, and all readings. Drives share one card. Back returns to where you were.
- Programs has two tabs. **Games** lists running, installed and other programs with one switch each, and every change can be undone. A program's own sheet has the same switch, next to Low priority and Tell me when done.
- Noticing games is on by default, once, with this version, also where it was off in 17. It is one setting for the PC and all phones. Off on the PC page stays off.
- A program that keeps the graphics card busy is asked about once: "Is Blender a game?"
- After a game: play time, highest temperatures and a graph. Activity starts with Your day: load per hour and what you played. New events are marked.

PC page
- New: Overview, Programs, Games, Sensors, Activity and Settings. Cards, readings, programs, drives and events open a panel with details and graphs. No Glance view.
- End or pause a program from the page. Windows asks in its own box first, because any program on the PC could otherwise use the page. Parts of Windows are refused.
- Fixed: the RAM number mixed in virtual memory, the graphics card could be named after a virtual display, and the page lost its place when it reloaded.

PC helper
- Also records the GPU hot spot, CPU and GPU power, VRAM, network and drive speeds, every 30 seconds for 24 hours. The new graphs fill from the moment of the update.
- To go back to 17: run 17's Install.bat, uninstall the app, install 17 and pair once.
- Tests: `tests/pc-page.cjs` is new, `tests/home-gaming.cjs` and the pairing suite cover the changes. They use simulated readings, games and Windows boxes. Version 17.5 has not been tried on a real PC and phone.

# PC Monitor 17 - your own Home and an optional Gaming view

Version code 36, version name 17.0. Package unchanged. Update both sides: run Install.bat on the PC, then update the app. Either order works. Without the new PC helper everything works except noticing games.

- **Edit** on Home: move and hide cards, separately for each view, and reset them. Your pins and your choice of Glance are kept.
- Pinned readings are tiles at the top of every view (up to 8). A pin whose sensor number changed is found again by its name, if only one sensor has that name.
- **Gaming** is optional and off by default. Switched on, the PC notices a running game, the app opens six large readings, and each game can have its own name and alert levels. Sideways it fills the screen. It only watches: no frame rates and no tuning.
- Temperature tiles show the alert level and turn amber within 5 degrees of it.
- A short summary after a game: play time and highest temperatures.
- Teal is the standard colour for new installs and for the PC page. Phones that already have the app are asked once and keep their colour unless they say yes.
- The PC page has a Games list under Settings. Switched off there, it is off for every phone.
- The installer opens the PC settings page by itself when it finishes. Nothing to type.
- Fixed: after an update the tray icon could stay away until the next sign-in, because the new one started while the old one was still closing.
- To go back to 16.5: run 16.5's Install.bat, uninstall the app, install 16.5 and pair once.
- Tests: `tests/home-gaming.cjs` is new and the pairing suite has 7 games tests. The helper's tests run on Linux with simulated games and graphics readings. Version 17 has not been tried on a real PC and phone.

# PC Monitor 16.5 - encrypted connection and a key for each phone

Version code 35. Package unchanged. Update both sides: run Install.bat on the PC, then update the app. A paired phone switches to the encrypted connection by itself. Either order works.

- All traffic between phone and PC is encrypted (HTTPS through Windows, port 8088, 8098 or 8108). The phone accepts only the certificate of the PC it paired with, and never goes back to an unencrypted connection.
- Every phone has its own key, kept by Android. The PC page lists your phones, and you can rename or remove each one.
- Pairing has one more tap: compare the 6 digits, tap **Codes match** on the phone, click **Yes** on the PC. A fake PC on the network can no longer pass as yours.
- Apps older than 16.5 keep working for 30 days after the PC is updated, without encryption. **Finish now** on the PC page ends that early, and so does removing any phone. A new install never allows it.
- If the encrypted connection or Android's key storage fails, the app says so on screen with the reason, and the PC page shows it under Troubleshoot. New phones cannot pair without encryption.
- Up to 10 phones. **Forget this PC** in the app's settings erases the phone's key on both sides.
- To go back to 16.1: run 16.1's Install.bat, uninstall the app, install 16.1 and pair once.
- Fixed: the PC saved its history file only once, so graphs and activity recorded later were lost at each restart.
- Tests: 31 pairing, key and update tests and `tests/encryption-screens.cjs` are new or rewritten. The helper's tests run on Linux with a stand-in for Windows' encryption. Version 16.5 has not been tried on a real PC and phone.

# PC Monitor 16.1 - security fixes

Version code 34. Package unchanged. Update both the app and the PC helper: each holds part of the fix.

- The app page now has a strict content policy. Only the app's own script can run, and the page itself cannot load anything from outside the app or send anything.
- Every value in a reply from the PC is turned into a plain number, yes/no or text before it is used. In 16.0 someone on the same network could change a reply so that their code ran in the app and read the pairing key.
- The PC accepts at most six pairing starts in 10 minutes, from all devices together. "Start pairing" on the PC page resets this. A device on your network could use up the six and block pairing until then.
- The phone gives up on a pairing after 90 seconds in total, however slowly the PC answers.
- The installer now names the right button, "Start pairing".
- Still open: traffic is not encrypted and replies are not signed, so someone on the same network can still read them or show false readings. Use Tailscale on networks you do not trust.
- New tests: `tests/hostile-replies.cjs` and `tests/pairing/`. Not verified on real Windows or Android hardware.

# PC Monitor 16.0 - security and connection reliability

Version code 33. Package unchanged.

- Every pairing, including the first, needs Yes on the PC with a matching code.
- The helper refuses pairing from the PC's own addresses, so a local program cannot obtain the key this way.
- At most three pairing boxes per phone (six in total) in 10 minutes; a box that could not be shown does not count. "Start pairing" on the PC page resets the limit.
- If the final pairing reply is lost on Wi-Fi, the phone can ask for it again for 30 seconds.
- PC page and app wording about the pairing window corrected.
- A failing background task no longer drops the request the helper was waiting for, and is logged.
- Not verified on real Windows or Android hardware.
