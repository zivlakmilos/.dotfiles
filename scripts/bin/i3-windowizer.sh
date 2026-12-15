#!/usr/bin/env bash
#
# i3-windowizer: tmux-sessionizer, but for i3 windows/monitors.
#
#   i3-windowizer.sh start <layout>             e.g. start coding
#   i3-windowizer.sh switch <left|right|center> bring Personal/Work/Main to the
#                                               central monitor, others go home
#   i3-windowizer.sh workspace <n>              reset (switch center), then show
#                                               workspace <n> on the central monitor

CENTER_OUTPUT="HDMI-4"
LEFT_OUTPUT="DP-2"  # personal
RIGHT_OUTPUT="DP-1" # work

# Window instance names; each terminal has a fixed home monitor.
MAIN="windowizer-main"
PERSONAL="windowizer-personal"
WORK="windowizer-work"

# Alacritty base font size (alacritty.toml) + number of Ctrl+Plus zoom steps.
# Each IncreaseFontSize step is 1pt, so starting at base+steps is the same as
# pressing Ctrl+Plus that many times, without racing the window with fake keys.
FONT_SIZE_BASE=11
ZOOM_STEPS=8

CENTER_WORKSPACE=5

SWAP_MARK="_windowizer_swap"

usage() {
  echo "usage: $(basename "$0") start <coding>" >&2
  echo "       $(basename "$0") switch <left|right|center>" >&2
  echo "       $(basename "$0") workspace <n>" >&2
  exit 1
}

# Wait until a window with the given instance shows up, then move it to output.
wait_and_move() {
  local instance=$1 output=$2
  for _ in $(seq 50); do
    if i3-msg -q "[instance=\"^${instance}\$\"] move container to output ${output}" 2>/dev/null; then
      return 0
    fi
    sleep 0.1
  done
  echo "timed out waiting for window '${instance}'" >&2
  return 1
}

# terminal <instance> <output> <title> [alacritty args...]
# Instance name is used to find the window; if it already exists, reuse it.
terminal() {
  local instance=$1 output=$2 title=$3
  shift 3

  if ! i3-msg -q "[instance=\"^${instance}\$\"] move container to output ${output}" 2>/dev/null; then
    alacritty --class "terminal,${instance}" --title "$title" \
      -o "window.dynamic_title=false" \
      -o "font.size=$((FONT_SIZE_BASE + ZOOM_STEPS))" "$@" >/dev/null 2>&1 &
    disown
    wait_and_move "$instance" "$output"
  fi
}

select_center_workspace() {
  i3-msg -q "focus output ${CENTER_OUTPUT}; workspace number ${CENTER_WORKSPACE}"
}

start_coding() {
  select_center_workspace
  terminal "$PERSONAL" "$LEFT_OUTPUT" Personal
  terminal "$WORK" "$RIGHT_OUTPUT" Work
  terminal "$MAIN" "$CENTER_OUTPUT" Main
  i3-msg -q "[instance=\"^${MAIN}\$\"] focus"
}

require_windows() {
  local tree instance
  tree=$(i3-msg -t get_tree)
  for instance in "$MAIN" "$PERSONAL" "$WORK"; do
    if [[ $tree != *"\"instance\":\"${instance}\""* ]]; then
      echo "window '${instance}' not found, run '$(basename "$0") start coding' first" >&2
      exit 1
    fi
  done
}

# Send every terminal back to its home monitor.
go_home() {
  i3-msg -q "[instance=\"^${PERSONAL}\$\"] move container to output ${LEFT_OUTPUT}; \
    [instance=\"^${WORK}\$\"] move container to output ${RIGHT_OUTPUT}; \
    [instance=\"^${MAIN}\$\"] move container to output ${CENTER_OUTPUT}"
}

# Put <instance> on the central monitor and Main in its place; everything
# else goes home.
bring_to_center() {
  local instance=$1
  require_windows
  select_center_workspace
  go_home

  if [[ $instance != "$MAIN" ]]; then
    i3-msg -q "[instance=\"^${MAIN}\$\"] mark --replace ${SWAP_MARK}; \
      [instance=\"^${instance}\$\"] swap container with mark ${SWAP_MARK}; \
      unmark ${SWAP_MARK}"
  fi
  i3-msg -q "[instance=\"^${instance}\$\"] focus"
}

# Reset like "switch center", then show workspace <n> on the central monitor.
goto_workspace() {
  local ws=$1
  bring_to_center "$MAIN"
  i3-msg -q "focus output ${CENTER_OUTPUT}; workspace number ${ws}; \
    move workspace to output ${CENTER_OUTPUT}"
}

[[ $# -eq 2 ]] || usage

case "$1" in
start)
  case "$2" in
  coding) start_coding ;;
  *)
    echo "unknown layout: $2" >&2
    exit 1
    ;;
  esac
  ;;
switch)
  case "$2" in
  left) bring_to_center "$PERSONAL" ;;
  right) bring_to_center "$WORK" ;;
  center) bring_to_center "$MAIN" ;;
  *) usage ;;
  esac
  ;;
workspace) goto_workspace "$2" ;;
*) usage ;;
esac
