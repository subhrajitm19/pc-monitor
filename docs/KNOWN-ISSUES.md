# Known issues

For version 19.0, public beta.

## Security and privacy

- **Every Windows account on the PC can read two files** in `C:\Program Files\PCMonitorHelper`: `history.json` (readings and events of the last 24 hours) and `kill.log` (ended programs and power actions, with the name and address of the phone). Settings, phone keys, trends and games are protected. If you share the PC with people who should not see this, wait for a version that changes it.
- Anyone signed in to the PC can open the PC page, including its permission switches.
- With games on, every paired phone can see game names and play times.
- **Remove all phones** ends their access, but the PC keeps the same certificate.
- There has been no outside security audit. More in [SECURITY.md](../SECURITY.md).

## Not tried enough on real devices yet

- Tablets of other sizes. One real tablet was tried; the rest were checked in a browser.
- The PC page opening by itself after an update. This was changed last and checked only in simulation.
- Tailscale away from home. The automatic tests cannot cover it, and its use with this version has not been recorded yet.
- Windows 10, and more than one kind of PC.
- Alert levels were tuned on made-up data, so some alerts may come too often or too late. **Fewer like this** helps, and reports are welcome.

## Limits

- Quiet-hour times (23:00 to 08:00) cannot be changed on a screen.
- While the app is closed, it checks for alerts about every 15 minutes. Android may make that longer.
- Windows gives no temperature or network speed per program. Those pages list the busiest programs instead.
- Games in unusual folders are not noticed until you switch them on under Programs, Games.
- A program that is not a game can be listed as one. Switch it off there.
- Processor temperature and fans may need PawnIO, and some PCs do not report them at all.
- Electricity counts the processor and graphics card only.

## Bugs

- On a tablet or split screen about 540 high, the second row of the Gaming view is under the menu.
- If encryption was already broken before an update, the setup can refuse every update. This should be rare. [Remove](INSTALL.md#remove-pc-monitor) the helper and install again. You then pair again, and history is lost.
- After a power cut during an update, run `Install.bat` again.
- The list of programs can fail once shortly after the PC or helper starts. It comes back by itself.
