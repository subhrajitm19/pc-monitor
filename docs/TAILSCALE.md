# Use PC Monitor away from home

PC Monitor works with [Tailscale](https://tailscale.com), so your phone or tablet can reach your PC from mobile data or another Wi-Fi. It is optional: at home you do not need it.

Tailscale is a separate app and service that joins your own devices into one private network. You do not open anything on your router, and your PC is not put on the public internet.

## What works

Everything that works at home: live readings, trends, alerts, programs, games and power controls. There is no separate mode to learn.

- **The app picks the route.** On **Auto** it uses home Wi-Fi when it can and Tailscale when it cannot. Tap the line under the title, for example **Home Wi-Fi · Live**, to choose **Auto**, **Tailscale** or **Home Wi-Fi** yourself.
- **You pair once.** The same pairing counts for both routes.
- **You see which route is used**, in the app and on the PC page.
- **Tailscale is off?** The app says so and offers **Open Tailscale**.
- **It is encrypted twice**: by Tailscale, and by PC Monitor's own connection, which accepts only your paired PC.

## Set it up

1. **PC:** install Tailscale from [tailscale.com/download](https://tailscale.com/download) and sign in.
2. **PC:** run PC Monitor's `Install.bat`. If PC Monitor was already installed, run it again. This lets Tailscale through the Windows firewall. Phones and settings are kept.
3. **Phone or tablet:** install Tailscale, sign in with the **same account** and switch it on.
4. **Connect the app:**
   - **New phone:** pair as usual, with both on your home Wi-Fi. The app learns the PC's Tailscale address by itself.
   - **Phone that was paired before you had Tailscale:** on the PC page, press **Start pairing**. In the app, open **Settings** and tap **Find my PC** within 10 minutes. The app recognises your PC, so there is no new code.
5. **Check it:** switch Wi-Fi off on the phone. The line under the title should change to **Tailscale · Live**.

You can also type the address yourself: in the app, **Settings > Connection > Tailscale**. It starts with `100.` and is on the PC page under Settings. Then press **Save phone settings** (on a tablet, **Save tablet settings**).

### Pair without being on the home Wi-Fi

Possible when Tailscale is on for both. Press **Start pairing** on the PC page, then **Find my PC** in the app within 10 minutes. Somebody has to be at the PC to compare the codes and click **Yes**.

## Good to know

- The PC must be on and awake. PC Monitor cannot wake or start a PC, so if you put it to sleep from far away, you cannot reach it until someone wakes it.
- By default Tailscale on Windows runs while you are signed in. To reach the PC after a restart, before anyone signs in, right-click the Tailscale icon near the clock and choose **Preferences > Run unattended**. [Tailscale's explanation](https://tailscale.com/docs/how-to/run-unattended).
- Android runs one VPN at a time. Another VPN app switches Tailscale off.
- Away from home, readings can come a little slower.
- Only a paired phone can read or control the PC. Other devices in your Tailscale network can reach the port, but get no readings.
- Tailscale has its own account, terms and privacy policy. PC Monitor is not connected with it.
- **Do not forward PC Monitor's ports on your router instead.**

## It does not connect

| What you see | What to do |
|---|---|
| **Tailscale · Off or not installed** | Open Tailscale on the phone and switch it on. |
| **Can't reach PC** on Tailscale | Is the PC awake, and does the Tailscale app on the phone show it as connected? Was `Install.bat` run after Tailscale was installed? |
| The PC page says Tailscale is **Not running on this PC** | Open Tailscale on the PC and sign in. |
| **No PC found** when pairing over Tailscale | Press **Start pairing** on the PC page and try again within 10 minutes. Use the same Tailscale account on both. |
| It works at home but never uses Tailscale | Follow step 4 for a phone that was paired earlier. |
