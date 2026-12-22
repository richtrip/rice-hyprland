# hyprland-rice

> ## ⬇️ Download the latest release
>
> **[`hyprland-rice.tar.gz`](https://github.com/richtrip/rice-hyprland/releases/latest/download/hyprland-rice.tar.gz)**
> — the installer, configs and this README in one tarball, attached to the
> [latest GitHub Release](https://github.com/richtrip/rice-hyprland/releases/latest)
> (with a `SHA256SUMS` file to verify it).
>
> ```sh
> curl -LO https://github.com/richtrip/rice-hyprland/releases/latest/download/hyprland-rice.tar.gz
> tar xzf hyprland-rice.tar.gz && cd hyprland-rice && ./install.sh
> ```
>
> Fedora (dnf) and Arch Linux (pacman). `./install.sh` picks the right installer for you.
> See [Quick start](#quick-start) for prerequisites.

A Hyprland + Waybar + Rofi desktop rice, packaged from a Fedora 44 + NVIDIA desktop
so it can be reproduced on another box, and ported to Arch Linux. It's a
Catppuccin Mocha–themed Wayland desktop: Hyprland as the compositor, a floating Waybar
top panel, Rofi for app/window launching, SwayNotificationCenter for notifications,
a power menu (wlogout on Fedora, a Rofi menu on Arch), and a handful of `Super`-key
dropdown "scratchpad" terminals (Claude CLI, Discord, Spotify, WhatsApp Web) that
hide/show instead of closing.

This repo is both the config files themselves (so you can read or fork them) and two
installers that reproduce the whole setup — packages included — on a new Fedora or Arch
machine. The configs in `payload/` are shared; only the package and system setup differs.

## Quick start

**Prerequisites:** a Fedora (dnf-based) or Arch (pacman-based) machine, a regular user
with `sudo`, and an internet connection. The Fedora installer fetches RPM Fusion, a COPR
and a font over the network; the Arch installer uses the official repos only (no AUR).

Two equivalent ways to install, pick whichever's easier:

```sh
# Option A — clone and run
git clone https://github.com/richtrip/rice-hyprland.git
cd rice-hyprland
./install.sh

# Option B — just grab the latest release tarball, no git needed
curl -LO https://github.com/richtrip/rice-hyprland/releases/latest/download/hyprland-rice.tar.gz
tar xzf hyprland-rice.tar.gz
cd hyprland-rice
./install.sh
```

`install.sh` detects the distro (from `/etc/os-release`) and runs `install-fedora.sh` or
`install-arch.sh`. You can also run either directly, or force one with
`./install.sh arch` / `./install.sh fedora`. Both ask for confirmation before they do
anything, install what they can via `sudo dnf` / `sudo pacman`, and back up (never delete)
any existing config they would overwrite. When it finishes, log out and pick the Hyprland
session at your login manager (rebooting first if the NVIDIA driver was just installed).

## Layout

```
install.sh            entry point — detects the distro and runs one of the two below
install-fedora.sh     Fedora (dnf) installer — run on the TARGET machine
install-arch.sh       Arch (pacman) installer — run on the TARGET machine
payload/              the actual config tree, mirrors a real $HOME layout (shared by both)
  config/             -> ~/.config/{hypr,waybar,rofi,swaync,wlogout,kitty}
                         (wlogout is Fedora only; Arch uses the Rofi power menu)
  local-bin/          -> ~/.local/bin (the scratchpad toggle scripts and power-menu.sh)
  applications/       -> ~/.local/share/applications (Steam/Claude Desktop scaling fixes)
  systemd-user/        -> ~/.config/systemd/user
scripts/
  sync-from-live.sh    DESKTOP-ONLY. Refreshes payload/ from this machine's live configs.
  build-dist.sh        Repo-only, safe anywhere. Tars the installers+README+payload into dist/
                       (git-ignored; CI builds the published copy).
.github/workflows/release.yml   checks PRs; on a v* tag, publishes the tarball as a GitHub Release
```

Two ways to consume this repo on a new machine: `git clone` it and run `./install.sh`
directly, or just download the release tarball, extract it, and run `./install.sh`
from there — same content either way.

## What install-arch.sh does (Arch Linux)

Official repos only — no AUR and no AUR helper. Every step that goes beyond that is behind
its own prompt.

- Optionally runs `sudo pacman -Syu` first (Arch doesn't support partial upgrades)
- Checks the NVIDIA setup (`nvidia-utils` present, `nvidia_drm` modeset on) and warns if it
  isn't right. It never installs or changes the driver: the right package depends on your kernel
- Installs the package list below with `sudo pacman -S --needed`. Names not found in the enabled
  repos are reported and skipped; the rest still install. pacman shows its usual summary and asks
  before it does anything (no `--noconfirm`)
- Copies configs into `~/.config/{hypr,waybar,rofi,swaync,kitty}` (no `wlogout`) and the
  `~/.local/bin` scripts, backing up whatever was there
- Swaps the Waybar launcher button's icon from the Fedora logo (what the shared payload keeps) to
  the Arch logo
- Gets the JetBrainsMono Nerd Font from the `ttf-jetbrains-mono-nerd` package instead of
  downloading it, and checks that fontconfig can see it
- Creates `~/Pictures/Wallpapers` and `~/Pictures/Screenshots`, and warns if the wallpaper folder
  is empty (hyprpaper needs an image)
- Optionally installs the Steam HiDPI `.desktop` override. It's a prompt (default no) because the
  override lives in `~/.local/share/applications`, so it also changes Steam when launched from
  GNOME; `hyprland.lua` already sets `STEAM_FORCE_DESKTOPUI_SCALING` for Hyprland sessions
- Optionally installs whichever of the Discord, Spotify and Google Chrome Flatpaks (user
  installation) aren't already installed — Chrome is what the WhatsApp scratchpad runs in — and
  the Claude CLI (skipped if `~/.local/bin/claude` exists)
- Finishes by checking that `/usr/share/wayland-sessions/hyprland.desktop` exists and running
  `Hyprland --verify-config` on the installed config

Your login manager is left alone: Hyprland appears as an extra session next to whatever you use
now (on GDM, the gear icon on the login screen), so your existing desktop stays as a fallback.

**What differs from Fedora:**
- **No wlogout.** It is AUR-only on Arch, so the power menu (Super+Escape and the Waybar power
  button) is `payload/local-bin/power-menu.sh`, a small Rofi menu in the same theme with the same
  five actions and `l`/`e`/`u`/`r`/`s` shortcuts. The script uses wlogout when it's installed, so
  Fedora behaves exactly as before.
- No RPM Fusion, COPR, Firefox removal or community Claude Desktop repo. The
  `claude-desktop-unofficial.desktop` override is Fedora-specific and isn't installed on Arch.
- The `OneDrive` Waybar module needs the abraunegg client, which is AUR-only on Arch: install it
  however you normally would. The module just shows "stopped" without it.
- The package list, with its Fedora equivalents:

```
hyprland hyprpaper hyprlock hypridle hyprpolkitagent
xdg-desktop-portal-hyprland hyprland-guiutils hyprpicker hyprshot
waybar rofi kitty swaync                       # swaync = SwayNotificationCenter
cliphist wl-clipboard grim slurp swappy playerctl
pavucontrol network-manager-applet nm-connection-editor
qt5-wayland qt6-wayland nwg-look gtk3 xdg-desktop-portal-gtk
papirus-icon-theme adwaita-icon-theme
ttf-jetbrains-mono-nerd otf-font-awesome noto-fonts
unzip flatpak nautilus btop tmux jq xorg-xrandr xdg-utils python wireplumber
```

## What install-fedora.sh does (Fedora)
- Enables RPM Fusion free + nonfree
- Installs the NVIDIA driver, but only if it detects an NVIDIA GPU (`lspci | grep -i nvidia`)
- Enables the `sdegler/hyprland` COPR and installs the full package list
- Copies configs into `~/.config/{hypr,waybar,rofi,swaync,wlogout,kitty}`
- Copies the `~/.local/bin` toggle scripts and the Steam/Claude-Desktop `.desktop`
  HiDPI scaling overrides
- Downloads the JetBrainsMono Nerd Font (pinned release tag, needs internet) — it's
  fetched rather than vendored so this repo and tarball stay well under GitHub's 100M
  per-file push limit (the font alone is ~230M uncompressed)
- Optionally (each behind its own prompt) installs the F9-F12 scratchpad dependencies:
  the Discord, Spotify and Google Chrome Flatpaks (user installation from Flathub, no
  sudo) and the Claude CLI via Anthropic's official installer (`https://claude.ai/install.sh`,
  downloaded then run). Run `claude` once afterwards to log in.
- Optionally (own prompt) adds the unofficial Claude Desktop dnf repo and installs
  `claude-desktop-unofficial`. It downloads the project's signing key, shows you its
  fingerprint for confirmation, imports it with `rpm --import`, and makes sure the repo
  file enforces `gpgcheck=1` with that key
- Optionally (own prompt) removes the Fedora Firefox RPM and, if the Chrome Flatpak is
  installed, makes Chrome the default browser (what Super+B opens). A second, separate
  prompt offers to permanently delete the leftover Firefox profile and cache data
  (`~/.mozilla`, `~/.config/mozilla`, `~/.cache/mozilla` — bookmarks, logins and history
  included); it is skipped if Firefox is still running. Declining the Chrome install in the
  Flatpak step leaves no default browser set, and the installer warns about it
- Backs up anything it would overwrite (`<path>.bak-<timestamp>`) instead of deleting it

Dark GTK theme and the Papirus-Dark icon theme aren't restored by either installer at all —
`hyprland.lua`'s own autostart hook runs `gsettings set ...` for both on every Hyprland
login, so they apply themselves once the configs are in place. (An earlier version of
this repo shipped a full `dconf dump /` for this, but that pulled in unrelated personal
GNOME state — including a geolocation coordinate from night-light — for no benefit, so
it was dropped.)

## What it deliberately does NOT automate

(Applies to both installers unless noted.)

**Monitor layout.** `hyprland.lua`'s `hl.monitor(...)` calls hardcode this machine's
DP-1/DP-2 names, 3840x2160@60 resolution, 150% scale and left/right positions. On
different hardware you must edit that block by hand before Hyprland will look right
(or even start cleanly with a single monitor).

**GNOME fallback session.** The original machine kept GNOME installed as a safety net.
Install it separately (`sudo dnf group install "GNOME Desktop"` or similar on Fedora,
`sudo pacman -S gnome` on Arch) if you want the same fallback. On Arch the installer never
touches your display manager, so an existing desktop and its greeter stay as they are.

**Snapper (btrfs snapshots).** The original setup has snapper tracking two configs,
`root` (on `/`) and `home` (a separate btrfs filesystem mounted at `/home`).
This only makes sense if the new machine's filesystem layout actually matches — don't
blindly run this on a non-btrfs or differently-partitioned system. If it does match:

```sh
sudo dnf install snapper python3-dnf-plugin-snapper   # Fedora (on Arch: sudo pacman -S snapper)
sudo snapper -c root create-config /
sudo snapper -c home create-config /home
sudo sed -i "s/^ALLOW_USERS=.*/ALLOW_USERS=\"$USER\"/" /etc/snapper/configs/root /etc/snapper/configs/home
```

**OneDrive module.** The Waybar OneDrive module needs the abraunegg `onedrive` client
running as a systemd user service; neither installer sets that up (on Arch it's AUR-only).

**Claude Desktop is opt-in, and Fedora only.** It comes from a community repo
(`pkg.claude-desktop-debian.dev`, project: `aaddrick/claude-desktop-debian`) — an
unofficial repackaging, not built or supported by Anthropic — not RPM Fusion or the
Hyprland COPR. `install-fedora.sh` adds that repo and installs `claude-desktop-unofficial` only if
you answer yes to its own prompt. The project publishes no key fingerprint, so the installer
shows the one it downloaded (`https://pkg.claude-desktop-debian.dev/KEY.gpg`) and asks you to
confirm before importing it — trust on first use. The `.desktop` scaling override is installed either way;
it's inert without the app.

## Full package list `install-fedora.sh` installs

(The Arch list is under [What install-arch.sh does](#what-install-archsh-does-arch-linux).)

```
hyprland hyprpaper hyprlock hypridle hyprpolkitagent
xdg-desktop-portal-hyprland hyprland-guiutils hyprpicker hyprshot
waybar rofi kitty SwayNotificationCenter wlogout
cliphist wl-clipboard grim slurp swappy playerctl
pavucontrol network-manager-applet
qt5-qtwayland qt6-qtwayland nwg-look
papirus-icon-theme jetbrains-mono-fonts fontawesome-fonts google-noto-sans-fonts
unzip
flatpak nautilus btop tmux jq xrandr xdg-utils gtk3 python3 wireplumber nm-connection-editor
```

Fedora package names drift between releases — `install-fedora.sh` reports (but doesn't abort
on) any package it fails to install, so check that list if something's missing.

## Updating this repo after further rice tweaks

On the live desktop machine:
```sh
./scripts/sync-from-live.sh   # pulls fresh configs from ~/.config etc. into payload/
git diff                      # review what actually changed
git add -A && git commit
git push
```

## Publishing a release

The tarball is built by CI, not committed. Once your changes are merged to `main`:

1. Open the repo's **Actions** tab → **Build and release** → **Run workflow** (branch: `main`).
2. Pick how to bump the version — `patch` (default, v1.0.1 → v1.0.2), `minor` or `major`.
   The workflow finds the highest existing `vX.Y.Z` tag and works out the next one itself.
3. Optionally type an old release tag (e.g. `v1.0.0`) into **delete_release** to remove
   that release and its tag once the new one is published.

One run does everything: builds `hyprland-rice.tar.gz` plus a `SHA256SUMS` file, creates the
tag and the GitHub Release, and attaches both files. The download link at the top of this
page always points to the newest release. (Pushing a `vX.Y.Z` tag yourself works too and
triggers the same build.)

To test the archive locally, run `./scripts/build-dist.sh` — output lands in the
git-ignored `dist/`.

`sync-from-live.sh` is desktop-only — it reads this machine's real `~/.config`, so it's
meaningless (and potentially destructive to `payload/`) run anywhere else, including a
cloud sandbox. `build-dist.sh` only reads files already inside the repo, so it's safe
to run anywhere, including CI or an agentic cloud session — see CLAUDE.md.
