#!/usr/bin/env bash
# Installs the Hyprland/Waybar/Rofi rice onto an Arch Linux machine (pacman).
# Run this from inside the repo or the extracted archive directory:
#   ./install-arch.sh          (or ./install.sh, which detects the distro)
#
# This script:
#  - installs the rice's packages from the official repos only (no AUR, no AUR helper)
#  - checks the NVIDIA driver setup, but never installs or changes the driver
#  - copies configs into ~/.config, scripts into ~/.local/bin
#  - optionally (each behind its own prompt): the Steam scaling override, and the F9-F12
#    scratchpad apps (Discord / Spotify / Chrome Flatpaks, Claude CLI)
#
# It does NOT touch your display manager: Hyprland shows up as an extra session in
# whatever greeter you already use (GDM, SDDM, ...).
#
# It backs up anything it would overwrite rather than deleting it.
#
# Differences from install-fedora.sh:
#  - no wlogout (it is AUR-only on Arch): the power menu is a Rofi menu instead,
#    see payload/local-bin/power-menu.sh
#  - the Nerd Font comes from the ttf-jetbrains-mono-nerd package, not a download
#  - no Firefox removal and no unofficial Claude Desktop repo

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PAYLOAD="$HERE/payload"
TS="$(date +%Y%m%d-%H%M%S)"

log()  { printf '\n\033[1;36m==>\033[0m %s\n' "$1"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$1"; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$1"; exit 1; }

STEP_FAILURES=()   # non-fatal steps that failed, reported at the end
BACKUPS=()         # every path moved aside, listed if the script dies midway
TMP_FILES=()       # temp files removed on exit

on_exit() {
    local rc=$?
    ((${#TMP_FILES[@]})) && rm -f "${TMP_FILES[@]}"
    if ((rc != 0)); then
        printf '\033[1;31mInstall aborted (exit %d).\033[0m\n' "$rc" >&2
        if ((${#BACKUPS[@]})); then
            echo "Anything this run moved aside is still intact at:" >&2
            printf '    %s\n' "${BACKUPS[@]}" >&2
        fi
    fi
}
trap on_exit EXIT

# try "<description>" cmd...  — run a non-essential step; record failure instead of aborting.
try() {
    local desc="$1"; shift
    if ! "$@"; then
        warn "$desc failed — continuing."
        STEP_FAILURES+=("$desc")
        return 1
    fi
}

confirm() {
    read -r -p "$1 [y/N] " reply
    [[ "$reply" =~ ^[Yy]$ ]]
}

backup_if_exists() {
    local path="$1"
    if [[ -e "$path" ]]; then
        warn "Backing up existing $path -> ${path}.bak-$TS"
        mv "$path" "${path}.bak-$TS"
        BACKUPS+=("${path}.bak-$TS")
    fi
}

[[ -d "$PAYLOAD" ]] || die "payload/ not found next to this script — run it from inside the repo or extracted archive."
command -v pacman >/dev/null 2>&1 || die "This installer is Arch/pacman-specific. Use install-fedora.sh on Fedora."
((EUID != 0)) || die "Run this as your regular user, not root — it calls sudo where it needs to."
command -v sudo >/dev/null 2>&1 || die "sudo is required."

log "Target: Arch Linux, user $USER"
echo "This will install system packages from the official repos (needs sudo) and write into"
echo "~/.config, ~/.local/bin, ~/.local/share/applications and ~/Pictures."
echo "Your display manager is left alone. Nothing from the AUR is installed."
confirm "Continue?" || { echo "Aborted."; exit 0; }

### 1. System upgrade ##########################################################
# Arch doesn't support partial upgrades: installing packages against a stale sync
# database can fail with 404s or leave libraries mismatched.
log "System upgrade"
if confirm "Run a full system upgrade first (sudo pacman -Syu)? Recommended."; then
    sudo pacman -Syu || die "System upgrade failed or was declined — fix that, then re-run."
else
    echo "Skipping. If a package install below fails with 404s, run 'sudo pacman -Syu' and re-run this script."
fi

### 2. NVIDIA check (the driver itself is never installed or changed here) ####
NEEDS_REBOOT_NOTE=0
pci_devices="$(lspci 2>/dev/null || true)"   # captured first for the same pipefail/SIGPIPE reason as below
if grep -qi nvidia <<<"$pci_devices"; then
    log "NVIDIA GPU detected — checking driver setup"
    if ! pacman -Q nvidia-utils >/dev/null 2>&1; then
        warn "nvidia-utils is not installed, so no NVIDIA driver is set up."
        warn "Install the driver that matches your kernel first (see https://wiki.archlinux.org/title/NVIDIA),"
        warn "then reboot before trying Hyprland."
        STEP_FAILURES+=("NVIDIA driver not installed (do this manually, see wiki)")
    else
        echo "nvidia-utils is installed."
        modeset_file="/sys/module/nvidia_drm/parameters/modeset"
        if [[ -r "$modeset_file" && "$(cat "$modeset_file")" != "Y" ]]; then
            warn "nvidia_drm modeset is off. Add 'nvidia_drm.modeset=1' to your kernel command line"
            warn "(newer drivers enable it by default, so this is only needed if Hyprland won't start)."
            STEP_FAILURES+=("nvidia_drm.modeset is off")
        else
            echo "nvidia_drm modeset is on (or the module isn't loaded yet)."
        fi
    fi
else
    echo "No NVIDIA GPU detected (or lspci missing) — skipping the driver check."
fi

### 3. Packages ################################################################
log "Installing packages (official repos only)"
PACKAGES=(
    # Hyprland and its ecosystem
    hyprland hyprpaper hyprlock hypridle hyprpolkitagent
    xdg-desktop-portal-hyprland hyprland-guiutils hyprpicker hyprshot
    # Panel, launcher, notifications, terminal, clipboard, screenshots
    waybar rofi kitty swaync
    cliphist wl-clipboard grim slurp swappy playerctl
    pavucontrol network-manager-applet nm-connection-editor
    # Toolkit/theme support
    qt5-wayland qt6-wayland nwg-look gtk3 xdg-desktop-portal-gtk
    papirus-icon-theme adwaita-icon-theme
    # Fonts (ttf-jetbrains-mono-nerd replaces the Fedora font package + Nerd Font download)
    ttf-jetbrains-mono-nerd otf-font-awesome noto-fonts
    # Used by keybinds / waybar / the toggle scripts
    unzip flatpak nautilus btop tmux jq xorg-xrandr xdg-utils python wireplumber
)
TO_INSTALL=()
NOT_FOUND=()
for pkg in "${PACKAGES[@]}"; do
    if pacman -Si "$pkg" >/dev/null 2>&1; then
        TO_INSTALL+=("$pkg")
    else
        NOT_FOUND+=("$pkg")
    fi
done
if ((${#NOT_FOUND[@]})); then
    warn "Not found in the enabled repos (renamed, or the sync database is stale) — skipping:"
    printf '    %s\n' "${NOT_FOUND[@]}"
    STEP_FAILURES+=("Packages not found: ${NOT_FOUND[*]}")
fi
# --needed skips anything already up to date. No --noconfirm: pacman shows what it will do.
try "Package install" sudo pacman -S --needed "${TO_INSTALL[@]}" || true

### 4. Configs ##################################################################
# wlogout is intentionally absent: it's AUR-only, and power-menu.sh uses Rofi instead.
log "Installing configs into ~/.config"
mkdir -p "$HOME/.config"
for dir in hypr waybar rofi swaync kitty; do
    backup_if_exists "$HOME/.config/$dir"
    cp -r "$PAYLOAD/config/$dir" "$HOME/.config/$dir"
done

# The Waybar launcher button (the icon at the left of the panel that opens Rofi) is the Fedora logo
# glyph, U+F30A, in the shared payload. Swap in the Arch logo, U+F303. Both are in the Nerd Font.
# Byte escapes rather than \u so this works in any locale: U+F30A = EF 8C 8A, U+F303 = EF 8C 83.
swap_launcher_icon() {
    local cfg="$HOME/.config/waybar/config.jsonc"
    sed -i $'s/\xef\x8c\x8a/\xef\x8c\x83/g' "$cfg" || return 1
    grep -q $'\xef\x8c\x83' "$cfg" || { echo "Arch logo glyph not found in $cfg after the swap." >&2; return 1; }
}
try "Waybar launcher icon (Arch logo)" swap_launcher_icon || true

# This user unit overrides the hyprland-session.target the package ships in /usr/lib/systemd/user.
mkdir -p "$HOME/.config/systemd/user"
backup_if_exists "$HOME/.config/systemd/user/hyprland-session.target"
cp "$PAYLOAD/systemd-user/hyprland-session.target" "$HOME/.config/systemd/user/hyprland-session.target"
systemctl --user daemon-reload || true

### 5. Scripts ##################################################################
log "Installing ~/.local/bin scripts"
mkdir -p "$HOME/.local/bin"
cp "$PAYLOAD/local-bin/"*.sh "$HOME/.local/bin/"
chmod +x "$HOME/.local/bin/"*.sh

### 6. Font check ################################################################
log "Checking the JetBrainsMono Nerd Font"
fc-cache -f >/dev/null 2>&1 || true
# Capture first: with `set -o pipefail`, `fc-list | grep -q` reports failure whenever grep exits
# on its first match and fc-list dies of SIGPIPE, which falsely said the font was missing.
font_families="$(fc-list : family 2>/dev/null || true)"
if grep -qi 'JetBrainsMono Nerd Font' <<<"$font_families"; then
    echo "JetBrainsMono Nerd Font is available."
else
    warn "JetBrainsMono Nerd Font not found by fontconfig — Waybar/Rofi icons will show as boxes."
    STEP_FAILURES+=("JetBrainsMono Nerd Font not detected")
fi

### 7. Steam scaling override (optional) ##########################################
# The override sets GDK_SCALE=2 GDK_DPI_SCALE=0.75 for Steam. It lives in ~/.local/share/applications,
# so it applies to Steam launched from ANY session, including GNOME. hyprland.lua already sets
# STEAM_FORCE_DESKTOPUI_SCALING=1.5 for Hyprland, so try Steam without this first.
# (payload/applications/claude-desktop-unofficial.desktop is Fedora-community-package specific
# and is not installed on Arch.)
log "Steam HiDPI override"
if [[ -f "$PAYLOAD/applications/steam.desktop" ]]; then
    echo "Sets GDK_SCALE=2 GDK_DPI_SCALE=0.75 for Steam. Applies in GNOME too, not just Hyprland."
    if confirm "Install the Steam scaling override?"; then
        mkdir -p "$HOME/.local/share/applications"
        dest="$HOME/.local/share/applications/steam.desktop"
        if [[ -e "$dest" ]]; then
            warn "steam.desktop already exists, backing up"
            cp "$dest" "${dest}.bak-$TS"
        fi
        cp "$PAYLOAD/applications/steam.desktop" "$dest"
        update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
    fi
fi

### 8. Folders the configs expect ##################################################
log "Creating ~/Pictures/Wallpapers and ~/Pictures/Screenshots"
mkdir -p "$HOME/Pictures/Wallpapers" "$HOME/Pictures/Screenshots"
if ! compgen -G "$HOME/Pictures/Wallpapers/*" >/dev/null; then
    warn "~/Pictures/Wallpapers is empty — hyprpaper needs at least one image there for a wallpaper."
fi

### 9. F9-F12 scratchpad apps (optional) ############################################
# F9/F10/F11 launch Flatpaks (see ~/.local/bin/toggle-*.sh); F12 runs ~/.local/bin/claude.
# F9 (WhatsApp Web) is Chrome in --app mode, so it needs the Chrome Flatpak.
# Flatpaks go in the per-user installation, so no sudo is needed. Anything already installed
# (in either the user or system installation) is skipped. These are third-party downloads
# (Flathub, claude.ai), so each is confirmed separately.
FLATPAK_APPS=(com.discordapp.Discord com.spotify.Client com.google.Chrome)

install_flatpaks() {
    command -v flatpak >/dev/null 2>&1 || { echo "flatpak is not installed." >&2; return 1; }
    local missing=() app
    for app in "${FLATPAK_APPS[@]}"; do
        flatpak info "$app" >/dev/null 2>&1 || missing+=("$app")
    done
    if ((${#missing[@]} == 0)); then
        echo "Discord, Spotify and Chrome Flatpaks are already installed."
        return 0
    fi
    echo "Missing: ${missing[*]}"
    flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || return 1
    flatpak install --user -y flathub "${missing[@]}"
}

install_claude_cli() {
    if [[ -x "$HOME/.local/bin/claude" ]]; then
        echo "Claude CLI already present at ~/.local/bin/claude, skipping."
        return 0
    fi
    local script
    script="$(mktemp --suffix=.sh)"
    TMP_FILES+=("$script")
    # Download first, then run, rather than piping curl straight into bash.
    curl -fsSL https://claude.ai/install.sh -o "$script" || return 1
    bash "$script" || return 1
    [[ -x "$HOME/.local/bin/claude" ]] \
        || { echo "Installer finished but ~/.local/bin/claude was not created." >&2; return 1; }
}

log "Scratchpad apps (F9-F12)"
if confirm "Install any missing Discord / Spotify / Google Chrome (WhatsApp Web) user Flatpaks from Flathub?"; then
    try "Flatpak apps (Discord, Spotify, Chrome)" install_flatpaks || true
fi
if confirm "Install the Claude CLI via Anthropic's official installer (https://claude.ai/install.sh), if not already present?"; then
    try "Claude CLI install" install_claude_cli || true
fi

# Super+B opens the default browser; warn if there isn't one.
if [[ -z "$(xdg-settings get default-web-browser 2>/dev/null || true)" ]]; then
    warn "No default web browser is set — Super+B needs one. Set it with:"
    warn "    xdg-settings set default-web-browser <app>.desktop"
fi

### 10. Checks #######################################################################
log "Checking the install"
if [[ -f /usr/share/wayland-sessions/hyprland.desktop ]]; then
    echo "Hyprland session file present: /usr/share/wayland-sessions/hyprland.desktop"
else
    warn "/usr/share/wayland-sessions/hyprland.desktop is missing — the greeter won't list a Hyprland session."
    STEP_FAILURES+=("hyprland.desktop session file missing")
fi
if command -v Hyprland >/dev/null 2>&1; then
    try "Hyprland config verification" Hyprland --verify-config -c "$HOME/.config/hypr/hyprland.lua" || true
else
    warn "Hyprland binary not found — the package install must have failed."
fi

### Done ##########################################################################
log "Done."
if ((${#STEP_FAILURES[@]})); then
    warn "These steps failed or need attention:"
    printf '    %s\n' "${STEP_FAILURES[@]}"
fi
if systemctl is-enabled gdm >/dev/null 2>&1; then
    DM_NOTE="GDM is your login manager: pick 'Hyprland' from the gear icon on the login screen."
else
    DM_NOTE="Log out and choose the Hyprland session at your login manager."
fi
cat <<EOF

Manual steps still needed:
  1. $DM_NOTE
     Keep your existing desktop (e.g. GNOME) installed as a fallback session.
  2. Put at least one image in ~/Pictures/Wallpapers (hyprpaper shows it / rotates through them).
  3. If the NVIDIA driver needed installing or changing: reboot before starting Hyprland.
  4. The Waybar OneDrive module needs the abraunegg 'onedrive' client running as a systemd user
     service (not automated). On Arch that client is an AUR package, so it isn't installed here.
  5. The power menu (Super+Escape, Waybar power button) is the Rofi menu in
     ~/.local/bin/power-menu.sh — wlogout is AUR-only, so it isn't installed.
  6. Snapper (btrfs snapshots) and Claude Desktop are not handled by this installer.

hyprland.lua's monitor block hardcodes DP-1/DP-2 at 3840x2160@60 and 150% scale. Re-check it
(hl.monitor outputs/positions/scale) if your outputs or displays differ.
EOF
