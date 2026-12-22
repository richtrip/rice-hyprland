#!/bin/bash
# Toggle a persistent Discord dropdown window on the "discord" special workspace.
#
# See toggle-claude-term.sh for why this pins focus to DP-2 before toggling
# (named special workspaces are scoped per-monitor) and grabs window focus
# explicitly afterward (showing a workspace doesn't hand it keyboard focus).
#
# The Discord Flatpak reports its app id, "com.discordapp.Discord", as the window class
# (seen on Arch); other builds report plain "discord". With an exact match on "discord" this
# script never found the window, so it fell through to relaunching Discord on every press
# instead of hiding it. CLASS is a regex accepting both. It uses [.] rather than \. because
# it is also pasted into a Lua string below, where a backslash escape is a syntax error.
CLASS="discord|com[.]discordapp[.]Discord"

focus_it() {
    hyprctl dispatch 'hl.dsp.focus({monitor = "DP-2"})'
    hyprctl dispatch "hl.dsp.focus({window = \"class:^($CLASS)\$\"})"
}

if hyprctl clients -j | jq -e --arg c "^($CLASS)\$" '.[] | select(.class | test($c))' >/dev/null; then
    WAS_VISIBLE=$(hyprctl monitors -j | jq -e '[.[] | select(.specialWorkspace.name == "special:discord")] | length > 0')
    hyprctl dispatch 'hl.dsp.focus({monitor = "DP-2"})'
    hyprctl dispatch "hl.dsp.workspace.toggle_special(\"discord\")"
    [ "$WAS_VISIBLE" = "false" ] && focus_it
else
    hyprctl dispatch "hl.dsp.exec_cmd(\"flatpak run com.discordapp.Discord\")"
    hyprctl dispatch 'hl.dsp.focus({monitor = "DP-2"})'
    hyprctl dispatch "hl.dsp.workspace.toggle_special(\"discord\")"
    sleep 1
    focus_it
fi
