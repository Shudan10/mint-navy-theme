# Mint Navy

A dark navy look for **Linux Mint Cinnamon**, installed with one command.

Open a terminal and paste:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Shudan10/mint-navy-theme/main/install.sh)
```

Run it as your normal user. It asks for your password only if it needs to install packages.

## What you get

- **Theme:** [Orchis-Dark](https://github.com/vinceliuice/Orchis-theme) for windows, apps and the desktop.
- **Icons:** Papirus-Dark.
- **Cursor:** [Fluent](https://github.com/vinceliuice/Fluent-icon-theme), in the Windows 11 style.
- **Wallpaper:** navy layered waves.
- **Top bar:** a slim solid navy bar that always shows.
  - Left: the [Cinnamenu](https://cinnamon-spices.linuxmint.com/applets/view/322) Start menu. It opens with the Super (Windows) key and shows a grid of all applications.
  - Middle: weather and the clock.
  - Right: caffeine (stops the screen sleeping), tray icons, notifications, network, sound and battery.
- **More than one screen:** each screen gets its own top bar and dock. The main screen's bar has everything. The others have the Start menu, weather, clock and app tray icons.
- **Hot corners:** move the mouse to the top-left corner to see all workspaces, or the bottom-left corner to see the desktop.
- **Screenshots:** Windows + Shift + S lets you drag a box to take a screenshot of part of the screen.
- **Dock:** Plank at the bottom, with an *All Applications* button that opens the Start menu. On the first run it also gets Files, Firefox, Terminal and Trash. After that, the dock is yours and re-running the script won't change its icons.

Running it again is safe. It updates everything it installed.

## Changing things

The top of `install.sh` has the settings, including the bar colour and height, auto-hide, dock size and clock format. To change one, download the file, edit it, and run `bash install.sh`.
