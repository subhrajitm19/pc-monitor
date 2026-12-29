# Development

`app/` is the Android app: Java and one web page, no Gradle. `build_ui.py` puts the page together. `pc-helper/` is the Windows side, in PowerShell 5.1 with a little C#. `tests/` has the checks. The ideas behind the screens are in [DESIGN.md](DESIGN.md).

## Build from source

On Ubuntu or Debian:

```bash
sudo apt-get install aapt dalvik-exchange zipalign apksigner android-sdk-platform-23 default-jdk-headless zip python3
bash app/build.sh
```

The APK and helper zip are written to `app/out/`. The first build creates a signing key, `app/key.jks`, which is ignored by git. Back it up if you plan to install updates over your own build.
For modern Android SDK build-tools (D8), set `ANDROID_BUILD_TOOLS` to the installed build-tools directory and `ANDROID_JAR` to an installed platform's `android.jar`. Example release build using your own **existing** signing key (run on your private build machine):

```bash
read -rsp 'Keystore password: ' KEYSTORE_PASS; echo
export KEYSTORE_PASS
KEYSTORE=/absolute/path/to/your-existing-key.jks \
  EXPLICIT_KEYSTORE_ONLY=1 \
  ANDROID_BUILD_TOOLS="$ANDROID_HOME/build-tools/36.0.0" \
  ANDROID_JAR="$ANDROID_HOME/platforms/android-23/android.jar" \
  bash app/build.sh
unset KEYSTORE_PASS
```

Never share or commit the key/password. Android requires the original signing certificate for an in-place update. A separately test-signed APK may require uninstalling a previously installed package (which removes its local app data), or rebuilding with the original key.

## Tests

Browser previews use the exact production HTML with a synthetic native bridge or mock local helper API; they do not contact a real PC. Run `(cd app && python3 build_ui.py)` then run tests from the project root with Chromium available. Once, in the project root, get Playwright: `npm install --no-save --ignore-scripts playwright@1.56.1`. The `.ps1` tests need PowerShell 7 (`pwsh`).

```bash
CHROMIUM_PATH=/path/to/chromium node tests/ui-smoke.cjs
CHROMIUM_PATH=/path/to/chromium node tests/independent-review.cjs
CHROMIUM_PATH=/path/to/chromium node tests/home-gaming.cjs
CHROMIUM_PATH=/path/to/chromium node tests/pc-page.cjs
CHROMIUM_PATH=/path/to/chromium node tests/encryption-screens.cjs
CHROMIUM_PATH=/path/to/chromium node tests/hostile-replies.cjs
CHROMIUM_PATH=/path/to/chromium node tests/reconnect.cjs
CHROMIUM_PATH=/path/to/chromium node tests/trends-screens.cjs
CHROMIUM_PATH=/path/to/chromium node tests/tablet.cjs
```

No installer or remote power actions are performed by the preview tests.

`app/tablet.js` and `app/tablet.css` hold the tablet layout. It is the same APK: `layout()` picks one of three by the size of the window, the size of the text and the height of the keyboard, which Android reports. Phones, also sideways, get none of it. `tests/tablet.cjs` checks every screen at every tablet size, turning, split screen, the keyboard, large text and choices that stay. `SHOTS=folder` saves its pictures. To prove that phones look as in an earlier version, build that version and compare every screen pixel by pixel:

```bash
CHROMIUM_PATH=/path/to/chromium node tests/phones-same.cjs /path/to/earlier/app/assets/index.html
```

`app/trends.js` and `app/trends.css` hold what the app and the PC page share for trends and alerts. `build_ui.py` writes them into `pc-helper/web.html` between two marks, so change them in `app/` and run it again.

The rules for trends and alerts (what is normal, when to tell, quiet hours, a damaged file, speed) have their own tests, with a clock that can be moved:

```bash
pwsh -NoProfile -File tests/trends.test.ps1
```

The fast list of programs (`native.cs`), what the tray program may start, and marking a network have a test of their own. The installer tests run the real `install.ps1` and the real helper, with stand-ins for scheduled tasks, certificates, the firewall and the boxes. They cover updating from 18, failures with Retry and Cancel, stopping it dead at every step, and starting it twice. `LHM_ZIP` names an official LibreHardwareMonitor 0.9.6 zip to also check the list of its files:

```bash
pwsh -NoProfile -File tests/programs.test.ps1
LHM_ZIP=/path/to/LibreHardwareMonitor.zip bash tests/installer/run.sh
```

The pairing tests run the real helper script (`agent.ps1`) and the app's own `Link.java`, `Pair.java` and `Scan.java` on a private simulated network. Windows' encryption does not exist on Linux, so a stand-in decrypts in front of the helper and three lines of its copy are changed to match. The Windows Yes/No box is simulated too, and so are the graphics readings and the games. They need Linux with PowerShell 7, a JDK, gcc, Node 18 or later, curl, openssl and iproute2, and take about 11 minutes:

```bash
bash tests/pairing/run.sh
```

If your system blocks private networks for normal users, run it with `sudo`, and set `PWSH` to the path of `pwsh` if it is not found. These tests do not cover Windows PowerShell 5.1, the real calls of Windows behind the fast list, the administrator question, winget, scheduled tasks, Android's key storage, the real Yes/No box, the firewall, Tailscale or a real phone.
