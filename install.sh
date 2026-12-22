#!/usr/bin/env bash
# Entry point. Picks the installer that matches this machine's distro and hands over to it:
#   Arch Linux and derivatives  -> install-arch.sh   (pacman)
#   Fedora and derivatives      -> install-fedora.sh (dnf)
#
# Run from inside the repo or the extracted release tarball:
#   ./install.sh            auto-detect the distro
#   ./install.sh arch       force the Arch installer
#   ./install.sh fedora     force the Fedora installer
# Any further arguments are passed through to the chosen installer.
# You can also run install-arch.sh / install-fedora.sh directly.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

target=""
case "${1:-}" in
    arch|fedora) target="$1"; shift ;;
esac

if [[ -z "$target" ]]; then
    # ID and ID_LIKE from os-release, e.g. "arch", "cachyos arch", "fedora", "nobara fedora".
    ids=" $(. /etc/os-release 2>/dev/null; echo "${ID:-} ${ID_LIKE:-}") "
    case "$ids" in
        *" arch "*)   target="arch" ;;
        *" fedora "*) target="fedora" ;;
        *)
            printf 'ERROR: unsupported distro (os-release says:%s).\n' "$ids" >&2
            echo "Only Arch (pacman) and Fedora (dnf) installers exist. Force one with: ./install.sh arch|fedora" >&2
            exit 1
            ;;
    esac
fi

script="$HERE/install-$target.sh"
[[ -f "$script" ]] || { echo "ERROR: $script not found — run this from inside the repo or extracted archive." >&2; exit 1; }

echo "Using the $target installer ($(basename "$script"))."
exec bash "$script" "$@"
