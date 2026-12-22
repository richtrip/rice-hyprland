#!/bin/bash
# Power menu: Lock / Log out / Suspend / Restart / Shut down.
#
# Uses wlogout when it is installed (the Fedora setup, with its full-screen button grid and
# ~/.config/wlogout theme). Otherwise shows a Rofi menu styled by ~/.config/rofi, which needs
# nothing outside the official repos — wlogout is AUR-only on Arch.
#
# Rofi menu keys: Enter / click to pick, or press l / e / u / r / s (same keys as wlogout's
# layout). Escape closes it. Running the script again while the menu is open closes it.

if command -v wlogout >/dev/null 2>&1; then
    pidof wlogout >/dev/null || exec wlogout -b 5 -T 600 -B 600
    exit 0
fi

# Toggle: a second press closes the menu that is already open.
if pkill -f 'rofi -dmenu -p Power' 2>/dev/null; then
    exit 0
fi

lock()     { loginctl lock-session; }
logout()   { hyprctl dispatch 'hl.dsp.exit()'; }
suspend()  { systemctl suspend; }
reboot()   { systemctl reboot; }
shutdown() { systemctl poweroff; }

entries=$'󰌾  Lock\n󰍃  Log out\n󰤄  Suspend\n󰜉  Restart\n󰐥  Shut down'

# -kb-custom-N make the bare letters exit rofi with status 9+N (10..14), matching the entry order.
# No input bar: there is nothing to type or filter, only five choices.
choice=$(printf '%s\n' "$entries" | rofi -dmenu -p Power -i -no-custom -format i \
    -kb-custom-1 l -kb-custom-2 e -kb-custom-3 u -kb-custom-4 r -kb-custom-5 s \
    -mesg 'l lock · e log out · u suspend · r restart · s shut down' \
    -theme-str 'window { width: 420px; } inputbar { enabled: false; } mainbox { children: [ message, listview ]; } listview { lines: 5; }')
rc=$?

case $rc in
    0)  idx=$choice ;;     # -format i prints the selected entry's index
    10) idx=0 ;;
    11) idx=1 ;;
    12) idx=2 ;;
    13) idx=3 ;;
    14) idx=4 ;;
    *)  exit 0 ;;          # Escape, or rofi failed to start
esac

case $idx in
    0) lock ;;
    1) logout ;;
    2) suspend ;;
    3) reboot ;;
    4) shutdown ;;
esac
