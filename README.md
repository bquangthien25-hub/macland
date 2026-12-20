<p align="center">
  <img src="docs/logo.png" width="120" alt="MacLand logo">
</p>

<h1 align="center">MacLand</h1>

<p align="center">
  <b>A Mac-like desktop for Fedora, built on Hyprland.</b><br>
  It looks like macOS, and it works like macOS too.
</p>

<p align="center">
  🇬🇧 English · 🇻🇳 <a href="README.vi.md">Tiếng Việt</a> ·
  <a href="https://github.com/bquangthien25-hub/macland/releases">Releases</a>
</p>

<p align="center">
  <img src="docs/demo.gif" width="800" alt="MacLand demo: desktop, widgets, Launchpad, Spotlight, Control Center, Settings">
</p>

## Install

On Fedora 44 or 45, as your normal user (not `sudo`):

```bash
curl -fsSL https://raw.githubusercontent.com/bquangthien25-hub/macland/master/get.sh | bash
```

Then **log out** and pick the **Hyprland** session on the login screen. That's it.

The installer asks whether to use the **MacLand login screen** (replaces GDM/SDDM). Installed without
it? Run `~/macland/hyprland/scripts/greeter.sh install`; to go back: `greeter.sh uninstall`.

<details>
<summary>Prefer to click, or to read the script first?</summary>

- **No terminal:** on GitHub click **Code → Download ZIP**, extract it to your home folder (e.g.
  `~/macland`), then right-click `setup.sh` → **Run as a Program** and click **Install**.
- **Manual:** `git clone https://github.com/bquangthien25-hub/macland.git ~/macland && cd ~/macland && ./install.sh --all`

Keep the folder after installing: the desktop runs from it. Every file the installer replaces is
backed up to `~/.config_backup_<time>/`, and your GNOME/KDE session stays on the login screen.
</details>

**Updating:** open the **MacLand** app from Launchpad and click **Update Now**. The same app
reinstalls or removes MacLand.

## What you get

| | |
|---|---|
| ![Desktop](docs/screenshots/desktop.jpg) | ![Edit widgets](docs/screenshots/widgets.jpg) |
| **Desktop widgets** — clock, calendar, weather, notes, reminders, stocks, alarms, batteries | **Edit Widgets** — drag, resize, add from the gallery |
| ![Launchpad](docs/screenshots/launchpad.jpg) | ![Spotlight](docs/screenshots/spotlight.jpg) |
| **Launchpad** — every app, swipe between pages, type to search | **Spotlight** — apps, files, maths, unit and currency conversion |
| ![Control Center](docs/screenshots/control-center.jpg) | ![Mission Control](docs/screenshots/mission-control.jpg) |
| **Control Center** — Wi-Fi, Bluetooth, brightness, sound, power mode | **Mission Control** — every window and Space at a glance |
| ![System Settings](docs/screenshots/settings.jpg) | ![MacLand app](docs/screenshots/macland-app.jpg) |
| **System Settings** — its own app, in the macOS style | **MacLand app** — one-click updates |
| ![Clock app](docs/screenshots/clock.jpg) | ![About This Computer](docs/screenshots/about.jpg) |
| **Clock** — world clock, alarms, stopwatch, timers | **About This Computer** |

**Also inside:** a magnifying Dock with genie minimise · traffic-light buttons that work in every app ·
touchpad gestures that follow your fingers · Liquid Glass or Frosted look · Light/Dark · a login
screen of its own · clipboard history (`Super V`) · emoji picker (`Super .`) · screenshots and screen
recording · Quick Look (Space) · live wallpapers · Night Shift · Vietnamese typing (Unikey) ·
English and Vietnamese interface.

## Good to know

- **Fedora 44/45** with `dnf`. Other distros can use the config but must install the packages
  themselves ([hyprland/packages.txt](hyprland/packages.txt)).
- **Shortcuts:** `Super` plays the role of ⌘. `Super Space` Spotlight · `Super A` Launchpad ·
  `Super ←/→` tile a window. Copy and paste stay `Ctrl C / Ctrl V`. Change any of them in
  Settings → Keyboard.
- **Safe updates:** Fedora updates leave the Hyprland stack alone. `cupertino-update hyprland` upgrades
  it with a snapshot and rolls back if anything fails.
- **Limits:** the Menu Bar shows standard menus, not each app's own (Wayland apps don't export them).
  Used daily on one Intel laptop; reports from NVIDIA and multi-monitor setups are very welcome.

Full shortcut list and architecture (in Vietnamese): [hyprland/README.md](hyprland/README.md).

## Contributing

Found a bug or have an idea? [Open an issue](https://github.com/bquangthien25-hub/macland/issues).
Please include your Fedora and Hyprland versions and the output of `hyprctl configerrors`.

## License

[GPL-3.0-or-later](LICENSE). Third-party themes, fonts and apps keep their own licenses and are
downloaded from their official sources ([CREDITS.md](CREDITS.md)).
macOS and Apple are trademarks of Apple Inc. MacLand is an independent project, not affiliated with Apple.
