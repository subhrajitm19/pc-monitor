# Third-party software

The monitoring software below is downloaded separately, not included. The Inter font is bundled locally as described below.

| Software | Used for | Licence |
|---|---|---|
| [LibreHardwareMonitor](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor) 0.9.6 | Reading sensors. `install.ps1` downloads it from the official release and checks its SHA-256. | [MPL 2.0](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor/blob/master/LICENSE). Some parts have other licences, listed in that repository. |
| [PawnIO](https://pawnio.eu) | Kernel driver for CPU and motherboard sensors. Installed only if you agree. | GPL-2.0, see [its own project](https://github.com/namazso/PawnIO). Not included in PC Monitor. |
| [Tailscale](https://tailscale.com) | Optional. The helper runs its `status` command if it is installed. | See Tailscale's terms. |

LibreHardwareMonitor's files are not part of our downloads.


## Bundled font

Inter Variable by the Inter Project Authors (copyright 2016), distributed under the SIL Open Font License 1.1. The unmodified WOFF2 file was retrieved from https://rsms.me/inter/font-files/InterVariable.woff2 and the license from https://github.com/rsms/inter/blob/master/LICENSE.txt. The canonical font and license are in app/fonts/. Android includes both as local assets; the Windows web dashboard embeds the same WOFF2 as data, with a license copy in the helper package and installed folder. No remote font requests are made.
