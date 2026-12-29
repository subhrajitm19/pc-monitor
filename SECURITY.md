# Security

## Report a problem

Please do not open a public issue for a security problem. Use [Report a vulnerability](https://github.com/subhrajitm19/pc-monitor/security/advisories/new), also found under the Security tab of this repository. You need a GitHub account.

This is a one-person project. Reports are read and answered as time allows, and fixes go into the newest version only.

## What to know before installing

- The helper runs with SYSTEM rights and **can end programs and shut the PC down**. Every paired phone can do the same, unless you switch that off on the PC page, so know which phones you pair. The app warns before it ends a part of Windows, but does not refuse.
- Every pairing needs **Yes** on the PC. Click it only when both codes match. After three unanswered or refused requests from one phone (six in total) the PC stops asking for up to 10 minutes. **Start pairing** on the PC page resets this. Programs on the PC itself cannot pair.
- Anyone signed in to the PC can open its settings page, change the permission switches and approve a new phone.
- The page cannot install anything or change a network by itself. Marking a network as private needs **Yes** in a Windows box that names it. PawnIO is installed by the tray program with one fixed `winget` command, as the signed-in person, and Windows asks for permission. The sensor library is checked against its known fingerprint, file by file, before it is used.
- Traffic is encrypted with HTTPS, by Windows itself, with a certificate made on your PC. The phone remembers that certificate when it pairs and refuses any other. The 6-digit code depends on it, so someone in between causes different codes.
- Every phone makes its own key and sends it once, encrypted, after both sides have confirmed. Android's key storage keeps it. If that storage does not work, the app's private storage is used and Settings says so. Every request is also signed with it, and old or repeated requests are refused.
- **Remove** on the PC page ends one phone's access at its next request. **Remove all phones** ends it for all. The certificate stays the same.
- Up to 10 phones can be paired.
- While games are noticed (the standard), every paired phone can see which game is running, its play time and the last session, and can change the list of games, their names and their alert levels. The PC keeps the games and the last 20 sessions in a folder only administrators can open, and shows them on its settings page. **Clear** in Activity erases the sessions. Switching Games off on the PC turns it off for every phone. A phone can also switch it on or off for all, unless it was switched off on the PC.
- Only for private versions from before this beta: for 30 days after an update from a version older than 16.5, apps that are not updated can still connect the old way: signed, but **not encrypted**, with one key they all share. That ends early when you press **Finish now** or remove any phone. A new install never allows it.
- Not protected against: someone with administrator rights on the PC, anyone signed in to the PC opening the settings page, someone using your unlocked phone, and confirming without comparing the codes.
- The installer opens the encrypted port only to the local subnet on Private networks and to the Tailscale adapter. **Never forward these ports on your router.** Security software that inspects HTTPS replaces the certificate, and then the phone refuses to connect: exclude the PC Monitor port there.

## Known limits

- **Every Windows account on the PC can read these files** in `C:\Program Files\PCMonitorHelper`: `history.json` (readings of the last 24 hours and the last 100 events), `kill.log` and `kill.log.old` (ended, paused and changed programs and power actions, with the name and address of the phone), `paired.txt` (address of the phone paired last) and `install.log`. Settings, phone keys, trends and games can be opened only by administrators.
- The helper accepts connections from private home addresses and the Tailscale range. The firewall rules the installer makes are what limit this to your own network, so keep the Windows firewall on.
- The Android app still allows unencrypted HTTP, because it looks for helpers older than 16.5 on port 8086. A new install of the helper accepts phones only over HTTPS.
- PC Monitor has not had an outside security audit.
