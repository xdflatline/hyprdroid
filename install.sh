#!/usr/bin/env bash
# hyprdroid installer: Hyprland (Nix) + companion apps (apt) + rice (symlinks).
#   ./install.sh            latest Hyprland, compiled from source
#   ./install.sh --cached   prebuilt previous point release, no compiling
# Safe to re-run. Existing configs are moved to <name>.bak-<timestamp>.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
NIX=(nix --extra-experimental-features "nix-command flakes")

VARIANT=default
CORES="${HYPRDROID_CORES:-3}"   # parallel compile jobs; more needs more RAM
for arg in "$@"; do
    case "$arg" in
        --cached) VARIANT=cached ;;
        -h|--help) echo "usage: install.sh [--cached]"; exit 0 ;;
        *) echo "unknown option: $arg" >&2; exit 2 ;;
    esac
done

say() { printf '\n\033[1;35m==>\033[0m %s\n' "$*"; }

command -v nix >/dev/null || { echo "Nix is required: https://nixos.org/download" >&2; exit 1; }
command -v apt-get >/dev/null || { echo "This installer targets Debian/Ubuntu (apt)." >&2; exit 1; }

say "Installing companion apps with apt"
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    waybar foot fuzzel mako-notifier swaybg grim slurp cliphist wl-clipboard \
    libnotify-bin fonts-jetbrains-mono fonts-noto-color-emoji papirus-icon-theme \
    fastfetch btop unzip curl

say "Installing JetBrainsMono Nerd Font"
FONT_DIR="$HOME/.local/share/fonts/JetBrainsMonoNF"
if ! fc-list | grep -q "JetBrainsMono Nerd Font"; then
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/font.zip" \
        https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
    mkdir -p "$FONT_DIR"
    unzip -qo "$tmp/font.zip" 'JetBrainsMonoNerdFont-*.ttf' -d "$FONT_DIR"
    rm -rf "$tmp"
    fc-cache -f
fi

if [ "$VARIANT" = cached ]; then
    say "Installing prebuilt Hyprland from the Nix cache (no compiling)"
else
    say "Building the latest Hyprland with Nix (compiles from source: 15-30 min, keep the VM awake)"
fi
# Replace any previously installed variant, then install the requested one.
for old in hyprdroid cached default; do
    "${NIX[@]}" profile remove "$old" >/dev/null 2>&1 || true
done
"${NIX[@]}" profile add --cores "$CORES" "$REPO#$VARIANT"

say "Linking configs into $CONFIG"
mkdir -p "$CONFIG"
for name in hypr waybar foot fuzzel mako; do
    src="$REPO/config/$name"
    dst="$CONFIG/$name"
    if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
        continue
    fi
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        mv "$dst" "$dst.bak-$(date +%Y%m%d-%H%M%S)"
    fi
    ln -s "$src" "$dst"
    echo "  $dst -> $src"
done

say "Done."
echo "Start Hyprland:   hyprdroid-session start"
echo "Back to Weston:   hyprdroid-session stop"
echo "Nothing runs at boot; see README.md for details."
