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

# Screens: every connected screen gets its own top bar and dock.
PRIMARY_IDX=0; OTHER_IDX=(); OTHER_NAMES=()
if [ -n "${DISPLAY:-}" ] && command -v xrandr >/dev/null; then
  while read -r idx primary name; do
    if [ "$primary" = 1 ]; then PRIMARY_IDX=$idx; else OTHER_IDX+=("$idx"); OTHER_NAMES+=("$name"); fi
  done < <(xrandr --listmonitors 2>/dev/null | awk 'NR>1 {i=$1; sub(":","",i); print i, ($2 ~ /\*/ ? 1 : 0), $NF}')
fi
# If no screen is marked main, treat the first one as main.
if [ "${#OTHER_IDX[@]}" -gt 0 ] && ! xrandr --listmonitors 2>/dev/null | grep -q '\*'; then
  PRIMARY_IDX=${OTHER_IDX[0]}; OTHER_IDX=("${OTHER_IDX[@]:1}"); OTHER_NAMES=("${OTHER_NAMES[@]:1}")
fi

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
  "let a = imports.ui.appletManager.getRunningInstancesForUuid('Cinnamenu@json'); let m = global.display.get_current_monitor(); (a.find(x => x.panel.monitorIndex == m) || a[0]).on_applet_clicked()" >/dev/null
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

dock_look() { # dock-name monitor-name ('' = main screen)
  local P=net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/$1/
  gsettings set $P theme 'Orchis-Dark'
  gsettings set $P icon-size "$DOCK_ICON_SIZE"
  gsettings set $P zoom-enabled true
  gsettings set $P zoom-percent "$DOCK_ZOOM"
  gsettings set $P hide-mode 'auto'
  gsettings set $P position 'bottom'
  gsettings set $P show-dock-item false
  gsettings set $P monitor "$2"
}
dock_look dock1 ''
DOCKS="'dock1'"

# A dock on each other screen, with the same icons as the main dock: its
# launchers folder is a link to dock1's, so an app pinned or removed on any
# dock is pinned or removed on all of them, and plank-screen-dock keeps their
# order the same.
# Each runs through plank-screen-dock, which keeps it running only while its
# screen is plugged in: Plank moves a dock whose screen has gone (unplugged, or
# a DisplayPort monitor asleep) onto the main screen, stacking two docks there.
cat > "$HOME/.local/bin/plank-screen-dock" <<'EOF'
#!/bin/sh
# Runs one extra Plank dock (e.g. dock2) only while its screen is plugged in,
# and keeps its icons the same as the main dock's.
#
# Plank puts a dock whose screen is missing onto the main screen, which stacks
# two docks there, so this starts the dock when its screen appears and stops it
# when the screen goes away.
#
# The docks share one launchers folder (dockN/launchers is a link to dock1's),
# so an app pinned or removed on either one is the same file for both. The
# order lives in each dock's own dock-items setting, so this copies a change
# in one dock's order to the other.
# Usage: plank-screen-dock dock2
DOCK=${1:?usage: plank-screen-dock dockN}
BASE=/net/launchpad/plank/docks
SCREEN=$(dconf read "$BASE/$DOCK/monitor" | tr -d "'")
[ -n "$SCREEN" ] || exit 0

# Order: whichever of the two docks changes, the other follows.
dconf watch "$BASE/" | while IFS= read -r key; do
  case "$key" in
    "$BASE/dock1/dock-items") other="$BASE/$DOCK/dock-items" ;;
    "$BASE/$DOCK/dock-items") other="$BASE/dock1/dock-items" ;;
    *) continue ;;
  esac
  value=$(dconf read "$key")
  [ -n "$value" ] && [ "$value" != "$(dconf read "$other")" ] && dconf write "$other" "$value"
done &

while :; do
  if xrandr --listmonitors 2>/dev/null | grep -qw "$SCREEN"; then
    pgrep -u "$(id -u)" -fx "(/usr/bin/)?plank -n $DOCK" >/dev/null || (plank -n "$DOCK" >/dev/null 2>&1 &)
  else
    pkill -u "$(id -u)" -fx "(/usr/bin/)?plank -n $DOCK" 2>/dev/null
  fi
  sleep 3
done
EOF
chmod +x "$HOME/.local/bin/plank-screen-dock"
d=1
for name in "${OTHER_NAMES[@]}"; do
  d=$((d + 1)); D=dock$d
  mkdir -p "$HOME/.config/plank/$D"
  if [ ! -L "$HOME/.config/plank/$D/launchers" ]; then
    # A folder of its own from before is kept beside it rather than deleted.
    [ -e "$HOME/.config/plank/$D/launchers" ] && mv "$HOME/.config/plank/$D/launchers" "$HOME/.config/plank/$D/launchers.before-mint-navy-$(date +%s)"
    ln -s ../dock1/launchers "$HOME/.config/plank/$D/launchers"
  fi
  if [ ! -f "$HOME/.config/plank/$D/.mint-navy" ]; then
    gsettings set net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/$D/ dock-items \
      "$(gsettings get net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/ dock-items)"
    touch "$HOME/.config/plank/$D/.mint-navy"
  fi
  dock_look "$D" "$name"
  sed -e "s|^Exec=plank$|Exec=$HOME/.local/bin/plank-screen-dock $D|" -e "s/^Name=Plank$/Name=Plank ($D)/" \
    "$HOME/.config/autostart/plank.desktop" > "$HOME/.config/autostart/plank-$D.desktop"
  DOCKS="$DOCKS, '$D'"
done
gsettings set net.launchpad.plank enabled-docks "[$DOCKS]"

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

# Main bar: Start | weather + clock | caffeine, tray, network, sound, battery
# Bars on other screens: Start | weather + clock | app tray icons
# (Cinnamon allows only one caffeine, network, sound and battery icon.)
PANELS="'1:$PRIMARY_IDX:top'"; HEIGHTS="'1:$PANEL_HEIGHT'"; HIDES="'1:$PANEL_AUTOHIDE'"; EXTRA=""
n=1
for idx in "${OTHER_IDX[@]}"; do
  n=$((n + 1)); id=$((100 + (n - 1) * 10))
  # Only the main bar answers the Super and Super+C keys.
  set_applet Cinnamenu@json        $id         'menu-label=""' 'menu-icon-custom=true' \
                                               'open-on-category=4' 'applications-view-mode=1' 'overlay-key=""'
  set_applet calendar@cinnamon.org $((id + 2)) 'use-custom-format=true' \
                                               "custom-format=\"$CLOCK_FORMAT\"" 'keyOpen=""'
  PANELS="$PANELS, '$n:$idx:top'"; HEIGHTS="$HEIGHTS, '$n:$PANEL_HEIGHT'"; HIDES="$HIDES, '$n:$PANEL_AUTOHIDE'"
  EXTRA="$EXTRA,
  'panel$n:left:0:Cinnamenu@json:$id',
  'panel$n:center:0:weather@mockturtl:$((id + 1))',
  'panel$n:center:1:calendar@cinnamon.org:$((id + 2))',
  'panel$n:right:0:xapp-status@cinnamon.org:$((id + 3))'"
done
gsettings set org.cinnamon panels-enabled "[$PANELS]"
gsettings set org.cinnamon panels-height "[$HEIGHTS]"
gsettings set org.cinnamon panels-autohide "[$HIDES]"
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
  'panel1:right:6:power@cinnamon.org:109'$EXTRA]"
NEXT=$(gsettings get org.cinnamon next-applet-id)
[ "$NEXT" -ge $((100 + n * 10)) ] 2>/dev/null || gsettings set org.cinnamon next-applet-id $((100 + n * 10))

# Re-load the desktop theme so the new top bar colour shows right away.
gsettings set org.cinnamon.theme name 'cinnamon'
sleep 1
gsettings set org.cinnamon.theme name 'Orchis-Dark'

# Start the docks now (they also start on every login).
if [ -n "${DISPLAY:-}" ]; then
  pgrep -u "$(id -u)" -fx '(/usr/bin/)?plank' >/dev/null || nohup plank >/dev/null 2>&1 &
  for ((i = 2; i <= d; i++)); do
    pgrep -u "$(id -u)" -fx "/bin/sh $HOME/.local/bin/plank-screen-dock dock$i" >/dev/null \
      || setsid "$HOME/.local/bin/plank-screen-dock" "dock$i" >/dev/null 2>&1 < /dev/null &
  done
fi

say "Done! If anything looks half-applied, log out and back in."
