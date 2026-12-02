#!/usr/bin/env bash
# Mint Navy — a dark navy look for Linux Mint Cinnamon.
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/Shudan10/mint-navy-theme/main/install.sh)
#
# Run it as your normal user (not with sudo). It asks for your password once,
# only if some packages are missing. Safe to run again: it updates what it
# installed and leaves your own dock icons alone.
set -euo pipefail

# ---- Settings you can change ------------------------------------------------
PANEL_COLOR="#1b2540"     # top bar colour
PANEL_HEIGHT=20           # top bar height in pixels (20 is the smallest Cinnamon allows)
PANEL_AUTOHIDE=false      # true = hide the top bar until the mouse touches the top edge
DOCK_ICON_SIZE=62
DOCK_ZOOM=130             # percent
CLOCK_FORMAT="%b %-d %a  %-I:%M %p"
UI_FONT="Ubuntu Bold 10"
CURSOR_SIZE=40
RAW="${MINT_NAVY_RAW:-https://raw.githubusercontent.com/Shudan10/mint-navy-theme/main}"
# ----------------------------------------------------------------------------

say()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
die()  { printf '\n\033[1;31mError:\033[0m %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" -ne 0 ] || die "Run this as your normal user, not with sudo."
command -v cinnamon >/dev/null || die "This is made for Linux Mint with the Cinnamon desktop."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

APPLETS="$HOME/.local/share/cinnamon/applets"
SPICES="$HOME/.config/cinnamon/spices"
mkdir -p "$HOME/.themes" "$HOME/.local/share/icons" "$APPLETS" "$SPICES" \
         "$HOME/.local/bin" "$HOME/.local/share/applications" \
         "$HOME/.local/share/plank/themes" "$HOME/.local/share/backgrounds" \
         "$HOME/.config/autostart" "$HOME/.config/plank/dock1/launchers"

# ---- 1. Packages ------------------------------------------------------------
PKGS=(papirus-icon-theme plank git curl unzip python3 sassc gtk2-engines-murrine fonts-ubuntu)
MISSING=()
for p in "${PKGS[@]}"; do
  dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q "install ok installed" || MISSING+=("$p")
done
if [ "${#MISSING[@]}" -gt 0 ]; then
  say "Installing: ${MISSING[*]} (asks for your password)"
  sudo apt-get update
  sudo apt-get install -y "${MISSING[@]}"
fi

# ---- 2. Orchis-Dark theme (windows, apps, top bar) --------------------------
say "Installing the Orchis-Dark theme"
git clone -q --depth 1 https://github.com/vinceliuice/Orchis-theme.git "$WORK/orchis"
(cd "$WORK/orchis" && ./install.sh -d "$HOME/.themes" -c dark -s standard >/dev/null)
[ -d "$HOME/.themes/Orchis-Dark" ] || die "Orchis-Dark did not install."

# Solid top bar colour. Everything after the marker is ours, so re-runs replace it.
CSS="$HOME/.themes/Orchis-Dark/cinnamon/cinnamon.css"
sed -i '/\/\* SOLID-PANEL \*\//,$d' "$CSS"
printf '/* SOLID-PANEL */\n.panel-top, .panel-bottom, .panel-left, .panel-right { background-color: %s; }\n' \
  "$PANEL_COLOR" >> "$CSS"

# Dock theme ships inside Orchis.
rm -rf "$HOME/.local/share/plank/themes/Orchis-Dark"
cp -r "$HOME/.themes/Orchis-Dark/plank" "$HOME/.local/share/plank/themes/Orchis-Dark"

# ---- 3. Fluent cursors (Windows 11 style) -----------------------------------
say "Installing Fluent cursors"
git clone -q --depth 1 https://github.com/vinceliuice/Fluent-icon-theme.git "$WORK/fluent"
(cd "$WORK/fluent/cursors" && ./install.sh >/dev/null)
[ -d "$HOME/.local/share/icons/Fluent-cursors" ] || die "Fluent cursors did not install."

# ---- 4. Wallpaper -----------------------------------------------------------
say "Setting the wallpaper"
WALL="$HOME/.local/share/backgrounds/navy-layers.png"
curl -fsSL "$RAW/navy-layers.png" -o "$WALL"

# ---- 5. Panel applets: Cinnamenu (Start menu) and weather -------------------
say "Installing the Start menu and weather applets"
for uuid in Cinnamenu@json weather@mockturtl; do
  curl -fsSL "https://cinnamon-spices.linuxmint.com/files/applets/$uuid.zip" -o "$WORK/$uuid.zip"
  rm -rf "$APPLETS/$uuid"
  unzip -q -o "$WORK/$uuid.zip" -d "$APPLETS"
  [ -f "$APPLETS/$uuid/metadata.json" ] || die "$uuid did not install."
done

# Applet settings. Cinnamon fills in every other option from the applet's own
# defaults the first time it loads, keeping the values set here.
set_applet() { # uuid id key=json-value ...
  local uuid=$1 id=$2; shift 2
  mkdir -p "$SPICES/$uuid"
  python3 - "$SPICES/$uuid/$id.json" "$@" <<'PY'
import json, os, sys
path, pairs = sys.argv[1], sys.argv[2:]
data = {}
if os.path.exists(path):
    try: data = json.load(open(path))
    except ValueError: data = {}
for pair in pairs:
    key, value = pair.split("=", 1)
    data.setdefault(key, {})["value"] = json.loads(value)
json.dump(data, open(path, "w"), indent=4)
PY
}
#                 uuid                  id   settings
set_applet Cinnamenu@json         100  'menu-label=""' 'menu-icon-custom=true' \
                                       'open-on-category=4' 'applications-view-mode=1' \
                                       'overlay-key="Super_L::Super_R"'
set_applet calendar@cinnamon.org  102  'use-custom-format=true' \
                                       "custom-format=\"$CLOCK_FORMAT\""

# ---- 6. Dock (Plank) with an "All Applications" button ----------------------
say "Setting up the dock"
cat > "$HOME/.local/bin/open-cinnamenu" <<'EOF'
#!/bin/sh
# Opens the Cinnamenu Start menu (used by the dock's All Applications button).
sleep 0.2
gdbus call --session --dest org.Cinnamon --object-path /org/Cinnamon \
  --method org.Cinnamon.Eval \
  "imports.ui.appletManager.getRunningInstancesForUuid('Cinnamenu@json')[0].on_applet_clicked()" >/dev/null
EOF
chmod +x "$HOME/.local/bin/open-cinnamenu"

cat > "$HOME/.local/share/applications/appgrid.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=All Applications
Icon=view-app-grid-symbolic
Exec=$HOME/.local/bin/open-cinnamenu
EOF

cat > "$HOME/.config/autostart/plank.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Plank
Comment=Dock
Exec=plank
Icon=plank
Terminal=false
EOF

DOCK="$HOME/.config/plank/dock1/launchers"
dockitem() { # name launcher-uri
  printf '[PlankDockItemPreferences]\nLauncher=%s\n' "$2" > "$DOCK/$1.dockitem"
}
dockitem appgrid "file://$HOME/.local/share/applications/appgrid.desktop"

# Starter icons only on the first run; after that the dock is yours.
if [ ! -f "$HOME/.config/plank/dock1/.mint-navy" ]; then
  ITEMS="'appgrid.dockitem'"
  for app in nemo firefox org.gnome.Terminal; do
    if [ -f "/usr/share/applications/$app.desktop" ]; then
      dockitem "$app" "file:///usr/share/applications/$app.desktop"
      ITEMS="$ITEMS, '$app.dockitem'"
    fi
  done
  dockitem trash "docklet://trash"
  ITEMS="$ITEMS, 'trash.dockitem'"
  touch "$HOME/.config/plank/dock1/.mint-navy"
  gsettings set net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/ dock-items "[$ITEMS]"
fi

PLANK=net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/
gsettings set $PLANK theme 'Orchis-Dark'
gsettings set $PLANK icon-size "$DOCK_ICON_SIZE"
gsettings set $PLANK zoom-enabled true
gsettings set $PLANK zoom-percent "$DOCK_ZOOM"
gsettings set $PLANK hide-mode 'auto'
gsettings set $PLANK position 'bottom'
gsettings set $PLANK show-dock-item false

# ---- 7. Apply the look ------------------------------------------------------
say "Applying the look"
IF=org.cinnamon.desktop.interface
gsettings set $IF gtk-theme 'Orchis-Dark'
gsettings set $IF icon-theme 'Papirus-Dark'
gsettings set $IF cursor-theme 'Fluent-cursors'
gsettings set $IF cursor-size "$CURSOR_SIZE"
gsettings set $IF font-name "$UI_FONT"
gsettings set org.cinnamon.desktop.wm.preferences theme 'Orchis-Dark'
gsettings set org.cinnamon.desktop.wm.preferences titlebar-font "$UI_FONT"
gsettings set org.cinnamon.desktop.wm.preferences button-layout ':minimize,maximize,close'
gsettings set org.gnome.desktop.interface gtk-theme 'Orchis-Dark'
gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark'
gsettings set org.gnome.desktop.interface cursor-theme 'Fluent-cursors'
gsettings set org.x.apps.portal color-scheme 'prefer-dark' 2>/dev/null || true
gsettings set org.cinnamon.desktop.background picture-uri "file://$WALL"
gsettings set org.cinnamon.desktop.background picture-options 'zoom'

# Hot corners (order: top-left, top-right, bottom-left, bottom-right):
# top-left shows all workspaces, bottom-left shows the desktop.
gsettings set org.cinnamon hotcorner-layout "['expo:true:0', 'scale:false:0', 'desktop:true:0', 'desktop:false:0']"

# Windows + Shift + S: drag to screenshot part of the screen (Shift + Print Screen still works too).
gsettings set org.cinnamon.desktop.keybindings.media-keys area-screenshot "['<Shift>Print', '<Shift><Super>s']"

# One bar at the top: Start | weather + clock | caffeine, tray, network, sound, battery
gsettings set org.cinnamon panels-enabled "['1:0:top']"
gsettings set org.cinnamon panels-height "['1:$PANEL_HEIGHT']"
gsettings set org.cinnamon panels-autohide "['1:$PANEL_AUTOHIDE']"
gsettings set org.cinnamon enabled-applets "[
  'panel1:left:0:Cinnamenu@json:100',
  'panel1:center:0:weather@mockturtl:101',
  'panel1:center:1:calendar@cinnamon.org:102',
  'panel1:right:0:inhibit@cinnamon.org:103',
  'panel1:right:1:systray@cinnamon.org:104',
  'panel1:right:2:xapp-status@cinnamon.org:105',
  'panel1:right:3:notifications@cinnamon.org:106',
  'panel1:right:4:network@cinnamon.org:107',
  'panel1:right:5:sound@cinnamon.org:108',
  'panel1:right:6:power@cinnamon.org:109']"
NEXT=$(gsettings get org.cinnamon next-applet-id)
[ "$NEXT" -ge 110 ] 2>/dev/null || gsettings set org.cinnamon next-applet-id 110

# Re-load the desktop theme so the new top bar colour shows right away.
gsettings set org.cinnamon.theme name 'cinnamon'
sleep 1
gsettings set org.cinnamon.theme name 'Orchis-Dark'

# Start the dock now (it also starts on every login).
if [ -n "${DISPLAY:-}" ] && ! pgrep -u "$(id -u)" -x plank >/dev/null; then
  nohup plank >/dev/null 2>&1 &
fi

say "Done! If anything looks half-applied, log out and back in."
