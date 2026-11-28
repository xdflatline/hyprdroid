#!/usr/bin/env bash
# hyprdroid installer: Hyprland (Nix) + companion apps (apt) + rice (symlinks).
#   ./install.sh            latest Hyprland, prebuilt by this repo's GitHub Actions
#   ./install.sh --build    latest Hyprland, compiled locally (slow, RAM hungry)
#   ./install.sh --cached   previous point release from cache.nixos.org
# Safe to re-run. Existing configs are moved to <name>.bak-<timestamp>.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
NIX=(nix --extra-experimental-features "nix-command flakes")

VARIANT=default
SOURCE=ci      # ci | build
CORES="${HYPRDROID_CORES:-3}"   # parallel compile jobs; more needs more RAM
for arg in "$@"; do
    case "$arg" in
        --cached) VARIANT=cached ;;
        --build) SOURCE=build ;;
        -h|--help) echo "usage: install.sh [--build | --cached]"; exit 0 ;;
        *) echo "unknown option: $arg" >&2; exit 2 ;;
    esac
done

say() { printf '\n\033[1;35m==>\033[0m %s\n' "$*"; }

command -v nix >/dev/null || { echo "Nix is required: https://nixos.org/download" >&2; exit 1; }
command -v apt-get >/dev/null || { echo "This installer targets Debian/Ubuntu (apt)." >&2; exit 1; }

say "Installing companion apps with apt"
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    waybar foot mako-notifier swaybg grim slurp cliphist wl-clipboard \
    libnotify-bin fonts-jetbrains-mono fonts-noto-color-emoji papirus-icon-theme \
    fastfetch btop unzip curl zstd python3-evdev

say "Allowing touchscreen gestures"
# hyprdroid-gestures reads the touchscreen; uaccess grants the logged-in user
# access to it without joining the input group (no re-login needed).
sudo install -m644 "$REPO/config/udev/70-hyprdroid-touch.rules" /etc/udev/rules.d/
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=input --action=change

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

# Download the Hyprland store path built by .github/workflows/build.yml and
# import it, so the profile install below finds it and compiles nothing.
fetch_ci_build() {
    command -v gh >/dev/null || { echo "gh (GitHub CLI) is required; or use --build / --cached" >&2; return 1; }
    local want run tmp ref
    want="$("${NIX[@]}" eval --raw "$REPO#hyprland.outPath")"
    if [ -e "$want" ]; then
        echo "  already in the store: $want"; return 0
    fi
    run="$(cd "$REPO" && gh run list --workflow build.yml --status success --limit 1 \
            --json databaseId --jq '.[0].databaseId')"
    [ -n "$run" ] || { echo "No successful 'build' workflow run yet. Check: gh run list --workflow build.yml" >&2; return 1; }
    tmp="$(mktemp -d)"
    (cd "$REPO" && gh run download "$run" --name "hyprland-$(uname -m)-linux" --dir "$tmp")
    if [ "$(cat "$tmp/store-path")" != "$want" ]; then
        echo "CI artifact is for $(cat "$tmp/store-path")" >&2
        echo "but this checkout needs   $want" >&2
        echo "Push your flake changes and wait for the 'build' workflow, or use --build." >&2
        rm -rf "$tmp"; return 1
    fi
    echo "  fetching dependencies from cache.nixos.org"
    while read -r ref; do
        "${NIX[@]}" build --no-link "$ref"
    done < "$tmp/references"
    echo "  importing $want"
    zstd -dc "$tmp/hyprland.nar.zst" | nix-store --import >/dev/null
    rm -rf "$tmp"
}

if [ "$VARIANT" = cached ]; then
    say "Installing Hyprland from the Nix cache (previous point release)"
elif [ "$SOURCE" = ci ]; then
    say "Installing the latest Hyprland, prebuilt by GitHub Actions"
    fetch_ci_build
else
    say "Building the latest Hyprland locally (15-30 min, keep the VM awake)"
fi
# Replace any previously installed variant, then install the requested one.
for old in hyprdroid cached default; do
    "${NIX[@]}" profile remove "$old" >/dev/null 2>&1 || true
done
"${NIX[@]}" profile add --cores "$CORES" "$REPO#$VARIANT"

say "Linking configs into $CONFIG"
mkdir -p "$CONFIG"
for name in hypr waybar foot fuzzel mako yazi; do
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
