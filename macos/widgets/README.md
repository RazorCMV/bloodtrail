# Blood Trail Widgets

![Six desktop widgets with sample readings](../../docs/mac-widgets.png)

From the repository root on macOS 15 or later, with Xcode Command Line Tools installed:

```sh
bash macos/widgets/build.sh test
bash macos/widgets/build.sh install
```

`bash macos/widgets/build.sh release` makes one app for Apple silicon and Intel and packs it as `out/widgets/BloodTrail-widgets-mac.zip`.

The companion builds for the current Mac using SwiftUI and the same `mac.m` collectors as Blood Trail. No Blood compiler is required. The installer opens `~/Applications/Blood Trail Widgets.app` and leaves Blood Trail itself untouched. Quit Widgets before reinstalling.

## Live desktop

Click the **drop** in the menu bar to show or hide tiles. Drag a tile to position it. Double-click to open the installed Blood Trail app. **Arrange on Desktop** brings tiles back to the main display. The companion remembers your choices and positions. It does not start automatically at login.

Readings update about every five seconds:

- **Overview** shows RAM in use plus memory, CPU and disk percentages.
- **Memory** counts app, wired and compressed memory. **CPU** measures busy time across cores between samples. **Disk** shows free space on the system volume; the ring shows how much is used. GB uses powers of 1024.
- **Top processes** ranks four readable processes owned by you by physical footprint. Each bar is relative to the largest. Helpers appear separately.
- **TCP trail** counts distinct visible remote IPs for your established TCP sockets, excluding loopback. It groups the top three by short process name. Several processes may share a server. UDP and inaccessible sockets are absent. Only this tile requests socket information.

## WidgetKit

Right-click the desktop, choose **Edit Widgets**, and search for **Blood Trail Widgets**. Overview is medium; Memory, CPU and Disk are small. These timestamped snapshots request updates every 15 minutes. macOS schedules them and may delay updates. CPU samples a short interval at refresh time. The sandboxed extension reads only system totals and works independently of the live panels.

The build defaults to ad-hoc signing for local use. Gallery availability depends on macOS accepting the extension. Set `SIGN_ID` to a signing identity to sign both bundles. Check registration with `pluginkit -mAvv -i io.github.bloodtrail.widgets.gauges`.

The test command checks CPU deltas, invalid input, live collectors and rendering. It writes a preview with fictional values to `out/widgets/preview.png`. To check placement, drag a tile, quit and reopen the companion, then compare its position. Test the gallery separately by placing each size and checking its timestamp after a refresh.

To remove the companion, remove gallery widgets, choose **Quit Widgets**, and move `~/Applications/Blood Trail Widgets.app` to the Trash.
