#!/usr/bin/env bash
# Gives a headless Linux machine (an OrbStack machine, a CI box) a desktop to look at: Xfce on a VNC display, served
# to a browser by noVNC. Run inside the machine, as a user with sudo.
#   scripts/linux/setup-desktop.sh          # install, then start
#   scripts/linux/setup-desktop.sh start    # start again after a reboot
# Then open http://<machine>.orb.local:6080/vnc.html from the Mac. The display has no password: an OrbStack
# machine's address is reachable from its own Mac only. Don't run this on a machine other people can reach.
set -euo pipefail

display=:1
geometry=${CRA_DESKTOP_SIZE:-1440x900}

install() {
  if command -v apt-get >/dev/null; then
    sudo apt-get update -qq
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
      xfce4 xfce4-terminal dbus-x11 tigervnc-standalone-server tigervnc-common novnc websockify \
      fonts-dejavu fonts-noto-core fonts-noto-color-emoji xdg-utils x11-xserver-utils
  elif command -v pacman >/dev/null; then
    sudo pacman -Syu --noconfirm --needed \
      xfce4 xfce4-terminal dbus tigervnc novnc python-websockify \
      ttf-dejavu noto-fonts noto-fonts-emoji xdg-utils xorg-xrandr
  else
    echo "setup-desktop.sh: neither apt-get nor pacman found" >&2
    exit 1
  fi
}

start() {
  vncserver -kill "$display" >/dev/null 2>&1 || true
  mkdir -p "$HOME/.vnc"
  printf '#!/bin/sh\nunset SESSION_MANAGER DBUS_SESSION_BUS_ADDRESS\nexec dbus-launch --exit-with-session startxfce4\n' \
    > "$HOME/.vnc/xstartup"
  chmod +x "$HOME/.vnc/xstartup"
  vncserver "$display" -geometry "$geometry" -depth 24 -localhost yes -SecurityTypes None \
    --I-KNOW-THIS-IS-INSECURE -xstartup "$HOME/.vnc/xstartup"
  web=/usr/share/novnc
  [ -d "$web" ] || web=/usr/share/webapps/novnc
  pkill -f 'websockify.*6080' >/dev/null 2>&1 || true
  nohup websockify --web "$web" 6080 localhost:5901 >"$HOME/.vnc/novnc.log" 2>&1 &
  echo "Desktop on display $display. Open http://$(hostname).orb.local:6080/vnc.html"
}

[ "${1:-}" = start ] || install
start
