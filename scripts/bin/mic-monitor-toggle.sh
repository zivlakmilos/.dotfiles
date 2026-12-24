#!/usr/bin/env bash
# Toggle mic monitoring (processed mic -> headphones).
# Requires the `mic-monitor` systemd user service from configuration.nix.
# Notifications need `notify-send` (pkgs.libnotify); skipped if missing.

notify() {
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -t 1500 "Mic monitor" "$1"
  else
    echo "Mic monitor: $1"
  fi
}

if systemctl --user is-active --quiet mic-monitor; then
  systemctl --user stop mic-monitor
  notify "OFF"
else
  systemctl --user start mic-monitor
  notify "ON"
fi
